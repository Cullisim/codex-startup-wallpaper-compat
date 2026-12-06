param(
    [string]$StateRoot=$PSScriptRoot,
    [string]$ImportPath='',
    [ValidateSet('image','video')][string]$ImportKind='image',
    [ValidateSet('cover','contain','fill')][string]$Fit='cover',
    [ValidateSet('center center','center top','center bottom','left center','right center')][string]$Position='center center',
    [ValidateRange(0,85)][int]$DimPercent=36,
    [ValidateRange(0,24)][int]$Blur=0,
    [ValidateRange(25,200)][int]$PlaybackPercent=100,
    [switch]$PrepareOnly,
    [switch]$DisableOnly
)
$ErrorActionPreference='Stop'
$env:PSModulePath=Join-Path $env:SystemRoot 'System32/WindowsPowerShell/v1.0/Modules'
trap {
    Add-Type -AssemblyName System.Windows.Forms -ErrorAction SilentlyContinue
    [Windows.Forms.MessageBox]::Show($_.Exception.Message,'Codex 壁纸管理器','OK','Error') | Out-Null
    break
}

function Get-SettingValue($Object,[string]$Name,$Default) {
    if ($null -ne $Object -and $null -ne $Object.PSObject.Properties[$Name]) { return $Object.$Name }
    return $Default
}
function Get-WallpaperType([string]$Path,[string]$RequestedKind) {
    $taskExtension=[IO.Path]::GetExtension($Path).ToLowerInvariant()
    $taskMap=@{
        '.png'=@('image','image/png'); '.jpg'=@('image','image/jpeg'); '.jpeg'=@('image','image/jpeg')
        '.webp'=@('image','image/webp'); '.gif'=@('image','image/gif')
        '.mp4'=@('video','video/mp4'); '.m4v'=@('video','video/mp4'); '.webm'=@('video','video/webm')
    }
    if (-not $taskMap.ContainsKey($taskExtension)) { throw '不支持这个文件格式。图片请选择 PNG/JPG/WebP/GIF；视频请选择 MP4/WebM/M4V。' }
    $taskType=$taskMap[$taskExtension]
    if ($taskType[0] -ne $RequestedKind) { throw '文件类型与所选的静态/动态壁纸不一致。' }
    return [pscustomobject]@{ Extension=$taskExtension; Kind=$taskType[0]; Mime=$taskType[1] }
}
function Read-WallpaperSettings([string]$Root) {
    $taskPath=Join-Path $Root 'wallpaper-settings.json'
    if (-not (Test-Path -LiteralPath $taskPath)) { return $null }
    try { return Get-Content -LiteralPath $taskPath -Raw -Encoding UTF8 | ConvertFrom-Json }
    catch { return $null }
}
function Write-WallpaperSettings([string]$Root,$Settings) {
    $taskPath=Join-Path $Root 'wallpaper-settings.json'
    $taskTemp=Join-Path $Root ('wallpaper-settings.' + [guid]::NewGuid().ToString('N') + '.tmp')
    $taskUtf8=New-Object Text.UTF8Encoding($false)
    [IO.File]::WriteAllText($taskTemp,($Settings | ConvertTo-Json -Depth 5),$taskUtf8)
    Move-Item -LiteralPath $taskTemp -Destination $taskPath -Force
}
function Save-Wallpaper([string]$Root,[string]$Source,[string]$Kind,[string]$FitValue,[string]$PositionValue,[int]$DimValue,[int]$BlurValue,[int]$PlaybackValue) {
    if (-not (Test-Path -LiteralPath $Root)) { New-Item -ItemType Directory -Path $Root -Force | Out-Null }
    $taskMediaRoot=Join-Path $Root 'wallpaper-media'
    if (-not (Test-Path -LiteralPath $taskMediaRoot)) { New-Item -ItemType Directory -Path $taskMediaRoot -Force | Out-Null }
    $taskExisting=Read-WallpaperSettings $Root
    $taskRelative='';$taskMime='';$taskSize=0;$taskHash=''
    if ($Source) {
        $taskSourceItem=Get-Item -LiteralPath $Source -ErrorAction Stop
        if ($taskSourceItem.PSIsContainer) { throw '请选择一个图片或视频文件。' }
        $taskType=Get-WallpaperType $taskSourceItem.FullName $Kind
        $taskLimit=if ($Kind -eq 'video') { 64MB } else { 30MB }
        if ($taskSourceItem.Length -le 0 -or $taskSourceItem.Length -gt $taskLimit) {
            $taskLimitText=if ($Kind -eq 'video') { '64 MB' } else { '30 MB' }
            throw ('文件为空或超过上限（' + $taskLimitText + '）。')
        }
        $taskHash=(Get-FileHash -LiteralPath $taskSourceItem.FullName -Algorithm SHA256).Hash.ToLowerInvariant()
        $taskName='wallpaper-' + $taskHash.Substring(0,16) + $taskType.Extension
        $taskDestination=Join-Path $taskMediaRoot $taskName
        if (-not (Test-Path -LiteralPath $taskDestination)) { Copy-Item -LiteralPath $taskSourceItem.FullName -Destination $taskDestination }
        $taskRelative='wallpaper-media/' + $taskName;$taskMime=$taskType.Mime;$taskSize=$taskSourceItem.Length
    } else {
        $taskRelative=[string](Get-SettingValue $taskExisting 'mediaFile' '')
        $taskMime=[string](Get-SettingValue $taskExisting 'mime' '')
        $taskSize=[int64](Get-SettingValue $taskExisting 'expectedSize' 0)
        $taskHash=[string](Get-SettingValue $taskExisting 'sha256' '')
        $taskExistingKind=[string](Get-SettingValue $taskExisting 'kind' '')
        if (-not $taskRelative -or $taskExistingKind -ne $Kind) { throw '请先选择一张静态图片或一个动态视频。' }
        $taskExistingPath=Join-Path $Root ($taskRelative -replace '/','\')
        if (-not (Test-Path -LiteralPath $taskExistingPath)) { throw '当前壁纸文件不存在，请重新选择。' }
    }
    $taskSettings=[ordered]@{
        schema='codex-startup-wallpaper/1'; enabled=$true; kind=$Kind; mediaFile=$taskRelative; mime=$taskMime
        fit=$FitValue; position=$PositionValue; dim=[Math]::Round($DimValue/100,2); blur=$BlurValue
        playbackRate=[Math]::Round($PlaybackValue/100,2); expectedSize=$taskSize; sha256=$taskHash
    }
    Write-WallpaperSettings $Root $taskSettings
    return $taskSettings
}
function Disable-Wallpaper([string]$Root) {
    if (-not (Test-Path -LiteralPath $Root)) { New-Item -ItemType Directory -Path $Root -Force | Out-Null }
    $taskSettings=[ordered]@{schema='codex-startup-wallpaper/1';enabled=$false;kind='image';mediaFile='';mime='';fit='cover';position='center center';dim=.36;blur=0;playbackRate=1;expectedSize=0;sha256=''}
    Write-WallpaperSettings $Root $taskSettings
}

if ($DisableOnly) { Disable-Wallpaper $StateRoot; Write-Output 'Wallpaper disabled.'; exit 0 }
if ($PrepareOnly) {
    if (-not $ImportPath) { throw 'PrepareOnly requires -ImportPath.' }
    $taskSaved=Save-Wallpaper $StateRoot $ImportPath $ImportKind $Fit $Position $DimPercent $Blur $PlaybackPercent
    Write-Output ($taskSaved | ConvertTo-Json -Compress)
    exit 0
}

Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing
[Windows.Forms.Application]::EnableVisualStyles()
$taskPendingPath='';$taskPendingKind=''
$taskForm=New-Object Windows.Forms.Form
$taskForm.Text='Codex 壁纸管理器'
$taskForm.StartPosition='CenterScreen';$taskForm.ClientSize=New-Object Drawing.Size(650,520)
$taskForm.FormBorderStyle='FixedDialog';$taskForm.MaximizeBox=$false;$taskForm.TopMost=$true
$taskForm.Font=New-Object Drawing.Font('Microsoft YaHei UI',10)

$taskTitle=New-Object Windows.Forms.Label;$taskTitle.Text='Codex 开机动画兼容壁纸';$taskTitle.Font=New-Object Drawing.Font('Microsoft YaHei UI',16,[Drawing.FontStyle]::Bold);$taskTitle.AutoSize=$true;$taskTitle.Location=New-Object Drawing.Point(24,20);$taskForm.Controls.Add($taskTitle)
$taskHelp=New-Object Windows.Forms.Label;$taskHelp.Text='支持 PNG / JPG / WebP / GIF 与 MP4 / WebM。视频始终静音循环。';$taskHelp.AutoSize=$true;$taskHelp.Location=New-Object Drawing.Point(27,60);$taskForm.Controls.Add($taskHelp)
$taskStatus=New-Object Windows.Forms.Label;$taskStatus.BorderStyle='FixedSingle';$taskStatus.Location=New-Object Drawing.Point(28,92);$taskStatus.Size=New-Object Drawing.Size(594,58);$taskStatus.Padding=New-Object Windows.Forms.Padding(8);$taskStatus.Text='正在读取设置……';$taskForm.Controls.Add($taskStatus)

$taskImage=New-Object Windows.Forms.Button;$taskImage.Text='选择静态图片';$taskImage.Location=New-Object Drawing.Point(28,169);$taskImage.Size=New-Object Drawing.Size(138,36);$taskForm.Controls.Add($taskImage)
$taskVideo=New-Object Windows.Forms.Button;$taskVideo.Text='选择动态视频';$taskVideo.Location=New-Object Drawing.Point(180,169);$taskVideo.Size=New-Object Drawing.Size(138,36);$taskForm.Controls.Add($taskVideo)
$taskDisable=New-Object Windows.Forms.Button;$taskDisable.Text='关闭壁纸';$taskDisable.Location=New-Object Drawing.Point(484,169);$taskDisable.Size=New-Object Drawing.Size(138,36);$taskForm.Controls.Add($taskDisable)

$taskFitLabel=New-Object Windows.Forms.Label;$taskFitLabel.Text='显示方式';$taskFitLabel.AutoSize=$true;$taskFitLabel.Location=New-Object Drawing.Point(29,229);$taskForm.Controls.Add($taskFitLabel)
$taskFit=New-Object Windows.Forms.ComboBox;$taskFit.DropDownStyle='DropDownList';[void]$taskFit.Items.AddRange(@('裁剪铺满','完整显示','拉伸铺满'));$taskFit.Location=New-Object Drawing.Point(108,225);$taskFit.Size=New-Object Drawing.Size(150,30);$taskForm.Controls.Add($taskFit)
$taskPositionLabel=New-Object Windows.Forms.Label;$taskPositionLabel.Text='画面位置';$taskPositionLabel.AutoSize=$true;$taskPositionLabel.Location=New-Object Drawing.Point(330,229);$taskForm.Controls.Add($taskPositionLabel)
$taskPosition=New-Object Windows.Forms.ComboBox;$taskPosition.DropDownStyle='DropDownList';[void]$taskPosition.Items.AddRange(@('居中','顶部','底部','左侧','右侧'));$taskPosition.Location=New-Object Drawing.Point(409,225);$taskPosition.Size=New-Object Drawing.Size(213,30);$taskForm.Controls.Add($taskPosition)

$taskDimLabel=New-Object Windows.Forms.Label;$taskDimLabel.AutoSize=$true;$taskDimLabel.Location=New-Object Drawing.Point(28,284);$taskForm.Controls.Add($taskDimLabel)
$taskDim=New-Object Windows.Forms.TrackBar;$taskDim.Minimum=0;$taskDim.Maximum=85;$taskDim.TickFrequency=10;$taskDim.Location=New-Object Drawing.Point(135,273);$taskDim.Size=New-Object Drawing.Size(487,45);$taskForm.Controls.Add($taskDim)
$taskBlurLabel=New-Object Windows.Forms.Label;$taskBlurLabel.AutoSize=$true;$taskBlurLabel.Location=New-Object Drawing.Point(28,338);$taskForm.Controls.Add($taskBlurLabel)
$taskBlur=New-Object Windows.Forms.TrackBar;$taskBlur.Minimum=0;$taskBlur.Maximum=24;$taskBlur.TickFrequency=4;$taskBlur.Location=New-Object Drawing.Point(135,327);$taskBlur.Size=New-Object Drawing.Size(487,45);$taskForm.Controls.Add($taskBlur)
$taskRateLabel=New-Object Windows.Forms.Label;$taskRateLabel.AutoSize=$true;$taskRateLabel.Location=New-Object Drawing.Point(28,392);$taskForm.Controls.Add($taskRateLabel)
$taskRate=New-Object Windows.Forms.TrackBar;$taskRate.Minimum=25;$taskRate.Maximum=200;$taskRate.TickFrequency=25;$taskRate.Location=New-Object Drawing.Point(135,381);$taskRate.Size=New-Object Drawing.Size(487,45);$taskForm.Controls.Add($taskRate)

$taskSave=New-Object Windows.Forms.Button;$taskSave.Text='保存（下次启动生效）';$taskSave.Location=New-Object Drawing.Point(28,451);$taskSave.Size=New-Object Drawing.Size(210,42);$taskForm.Controls.Add($taskSave)
$taskRestart=New-Object Windows.Forms.Button;$taskRestart.Text='保存并重启 Codex';$taskRestart.Location=New-Object Drawing.Point(252,451);$taskRestart.Size=New-Object Drawing.Size(184,42);$taskForm.Controls.Add($taskRestart)
$taskClose=New-Object Windows.Forms.Button;$taskClose.Text='关闭';$taskClose.Location=New-Object Drawing.Point(450,451);$taskClose.Size=New-Object Drawing.Size(172,42);$taskForm.Controls.Add($taskClose)

$taskFitValues=@('cover','contain','fill');$taskPositionValues=@('center center','center top','center bottom','left center','right center')
$taskCurrent=Read-WallpaperSettings $StateRoot
$taskFit.SelectedIndex=[Math]::Max(0,[Array]::IndexOf($taskFitValues,[string](Get-SettingValue $taskCurrent 'fit' 'cover')))
$taskPosition.SelectedIndex=[Math]::Max(0,[Array]::IndexOf($taskPositionValues,[string](Get-SettingValue $taskCurrent 'position' 'center center')))
$taskDim.Value=[Math]::Max(0,[Math]::Min(85,[int]([double](Get-SettingValue $taskCurrent 'dim' .36)*100)))
$taskBlur.Value=[Math]::Max(0,[Math]::Min(24,[int](Get-SettingValue $taskCurrent 'blur' 0)))
$taskRate.Value=[Math]::Max(25,[Math]::Min(200,[int]([double](Get-SettingValue $taskCurrent 'playbackRate' 1)*100)))
$taskCurrentEnabled=[bool](Get-SettingValue $taskCurrent 'enabled' $false)
$taskCurrentKind=[string](Get-SettingValue $taskCurrent 'kind' 'image')
$taskStatus.Text=if ($taskCurrentEnabled) { '当前：' + $(if($taskCurrentKind -eq 'video'){'动态视频'}else{'静态图片 / GIF'}) + '。更改后请从桌面 Codex 入口重新启动。' } else { '当前未启用壁纸。' }

$taskDim.add_ValueChanged({$taskDimLabel.Text='暗色遮罩 ' + $taskDim.Value + '%'})
$taskBlur.add_ValueChanged({$taskBlurLabel.Text='模糊 ' + $taskBlur.Value + ' px'})
$taskRate.add_ValueChanged({$taskRateLabel.Text='视频速度 ' + $taskRate.Value + '%'})
$taskDimLabel.Text='暗色遮罩 ' + $taskDim.Value + '%';$taskBlurLabel.Text='模糊 ' + $taskBlur.Value + ' px';$taskRateLabel.Text='视频速度 ' + $taskRate.Value + '%'

$taskImage.add_Click({$taskDialog=New-Object Windows.Forms.OpenFileDialog;$taskDialog.Filter='图片|*.png;*.jpg;*.jpeg;*.webp;*.gif';if($taskDialog.ShowDialog() -eq 'OK'){$script:taskPendingPath=$taskDialog.FileName;$script:taskPendingKind='image';$taskStatus.Text='待保存静态壁纸：' + [IO.Path]::GetFileName($taskDialog.FileName)}})
$taskVideo.add_Click({$taskDialog=New-Object Windows.Forms.OpenFileDialog;$taskDialog.Filter='视频|*.mp4;*.webm;*.m4v';if($taskDialog.ShowDialog() -eq 'OK'){$script:taskPendingPath=$taskDialog.FileName;$script:taskPendingKind='video';$taskStatus.Text='待保存动态壁纸：' + [IO.Path]::GetFileName($taskDialog.FileName)}})
$taskSaveAction={
    try{
        $taskKind=if($script:taskPendingKind){$script:taskPendingKind}else{[string](Get-SettingValue (Read-WallpaperSettings $StateRoot) 'kind' 'image')}
        Save-Wallpaper $StateRoot $script:taskPendingPath $taskKind $taskFitValues[$taskFit.SelectedIndex] $taskPositionValues[$taskPosition.SelectedIndex] $taskDim.Value $taskBlur.Value $taskRate.Value | Out-Null
        $script:taskPendingPath='';$script:taskPendingKind='';$taskStatus.Text='已保存。请完全退出 Codex，再从桌面 Codex 入口打开。';return $true
    }catch{[Windows.Forms.MessageBox]::Show($_.Exception.Message,'Codex 壁纸管理器','OK','Error')|Out-Null;return $false}
}
$taskSave.add_Click({& $taskSaveAction|Out-Null})
$taskRestart.add_Click({
    if(-not (& $taskSaveAction)){return}
    $taskAnswer=[Windows.Forms.MessageBox]::Show('这会关闭当前 Codex 窗口并重新打开。请先确认工作已经保存。','重启 Codex','YesNo','Warning')
    if($taskAnswer -eq 'Yes'){Start-Process -FilePath (Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe') -ArgumentList ('-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File "' + (Join-Path $StateRoot 'launch.ps1') + '"') -WindowStyle Hidden;$taskForm.Close()}
})
$taskDisable.add_Click({try{Disable-Wallpaper $StateRoot;$taskStatus.Text='壁纸已关闭；下次启动 Codex 生效。'}catch{[Windows.Forms.MessageBox]::Show($_.Exception.Message,'Codex 壁纸管理器','OK','Error')|Out-Null}})
$taskClose.add_Click({$taskForm.Close()})
$taskForm.add_Shown({$taskForm.Activate();$taskForm.TopMost=$false;$taskForm.BringToFront()})
[void]$taskForm.ShowDialog()
