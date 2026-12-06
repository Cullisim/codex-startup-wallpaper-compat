param(
    [string]$InstallRoot='',
    [string]$DesktopRoot=[Environment]::GetFolderPath('Desktop')
)
$ErrorActionPreference='Stop'
$env:PSModulePath=Join-Path $env:SystemRoot 'System32/WindowsPowerShell/v1.0/Modules'
$taskSourceRoot=[IO.Path]::GetFullPath($PSScriptRoot).TrimEnd('\')
$taskLegacyRoot=[IO.Path]::GetFullPath((Join-Path $env:LOCALAPPDATA 'CodexStartupWallpaper')).TrimEnd('\')
if ([string]::IsNullOrWhiteSpace($InstallRoot)) {
    $taskLocalItem=Get-Item -LiteralPath $env:LOCALAPPDATA
    $taskLocalEncrypted=(($taskLocalItem.Attributes -band [IO.FileAttributes]::Encrypted) -ne 0)
    if ($taskLocalEncrypted) { $InstallRoot=Join-Path $env:USERPROFILE 'CodexStartupWallpaper' }
    else { $InstallRoot=$taskLegacyRoot }
}
$taskInstallRoot=[IO.Path]::GetFullPath($InstallRoot).TrimEnd('\')
$taskPackage=Get-AppxPackage OpenAI.Codex | Select-Object -First 1
if (-not $taskPackage) { throw '没有找到 Microsoft Store 版官方 Codex。' }

if ($taskSourceRoot -ne $taskInstallRoot) {
    New-Item -ItemType Directory -Path $taskInstallRoot -Force | Out-Null
    $taskFiles=@('animation.js','cinematic.css','contour-renderer.js','effects.js','image-settings.js','index.html','launch.ps1','movie-player.js','native-info.ps1','run-windows.mjs','style.css','wallpaper.css','wallpaper-manager.ps1','wallpaper-settings.example.json','安装.ps1','卸载.ps1','Install.cmd','Uninstall.cmd','NOTICE.md','README.md','package.json')
    foreach ($taskName in $taskFiles) { Copy-Item -LiteralPath (Join-Path $taskSourceRoot $taskName) -Destination (Join-Path $taskInstallRoot $taskName) -Force }
    foreach ($taskDirectory in @('assets','extension','tools')) {
        $taskDestination=Join-Path $taskInstallRoot $taskDirectory
        New-Item -ItemType Directory -Path $taskDestination -Force | Out-Null
        Get-ChildItem -LiteralPath (Join-Path $taskSourceRoot $taskDirectory) -Force | ForEach-Object { Copy-Item -LiteralPath $_.FullName -Destination $taskDestination -Recurse -Force }
    }
    $taskIntroSource=Join-Path $taskSourceRoot 'startup-intro.mp4'
    $taskIntroDestination=Join-Path $taskInstallRoot 'startup-intro.mp4'
    if ((Test-Path -LiteralPath $taskIntroSource -PathType Leaf) -and -not (Test-Path -LiteralPath $taskIntroDestination)) {
        Copy-Item -LiteralPath $taskIntroSource -Destination $taskIntroDestination
    }
    $taskSettingsDestination=Join-Path $taskInstallRoot 'wallpaper-settings.json'
    if (-not (Test-Path -LiteralPath $taskSettingsDestination)) {
        $taskLegacySettings=Join-Path $taskLegacyRoot 'wallpaper-settings.json'
        if (($taskLegacyRoot -ne $taskInstallRoot) -and (Test-Path -LiteralPath $taskLegacySettings)) {
            [IO.File]::WriteAllBytes($taskSettingsDestination,[IO.File]::ReadAllBytes($taskLegacySettings))
            $taskLegacyMedia=Join-Path $taskLegacyRoot 'wallpaper-media'
            if (Test-Path -LiteralPath $taskLegacyMedia) {
                $taskMediaDestination=Join-Path $taskInstallRoot 'wallpaper-media'
                New-Item -ItemType Directory -Path $taskMediaDestination -Force | Out-Null
                Get-ChildItem -LiteralPath $taskLegacyMedia -File | ForEach-Object {
                    [IO.File]::WriteAllBytes((Join-Path $taskMediaDestination $_.Name),[IO.File]::ReadAllBytes($_.FullName))
                }
            }
        } else {
            $taskDefaultSettings=Join-Path $taskSourceRoot 'wallpaper-settings.example.json'
            Copy-Item -LiteralPath $taskDefaultSettings -Destination $taskSettingsDestination
        }
    }
}

$taskDesktop=[IO.Path]::GetFullPath($DesktopRoot).TrimEnd('\')
if (-not (Test-Path -LiteralPath $taskDesktop)) { New-Item -ItemType Directory -Path $taskDesktop -Force | Out-Null }
$taskDesktopCodex=Join-Path $taskDesktop 'Codex.lnk'
$taskDesktopWallpaper=Join-Path $taskDesktop 'Codex 动画壁纸版.lnk'
$taskBackupRoot=Join-Path $taskInstallRoot 'backup'
New-Item -ItemType Directory -Path $taskBackupRoot -Force | Out-Null
if ((Test-Path -LiteralPath $taskDesktopCodex) -and -not (Test-Path -LiteralPath (Join-Path $taskBackupRoot 'Desktop-Codex-before-install.lnk'))) {
    Copy-Item -LiteralPath $taskDesktopCodex -Destination (Join-Path $taskBackupRoot 'Desktop-Codex-before-install.lnk')
}
if (Test-Path -LiteralPath $taskDesktopCodex) { Remove-Item -LiteralPath $taskDesktopCodex -Force }
$taskPowerShell=Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe'
$taskShell=New-Object -ComObject WScript.Shell
$taskIconPath=Join-Path $taskPackage.InstallLocation 'app/resources/chatgpt-app-dark.ico'
if (-not (Test-Path -LiteralPath $taskIconPath)) { $taskIconPath=Join-Path $taskPackage.InstallLocation 'app/ChatGPT.exe' }
function New-TaskShortcut([string]$Path,[string]$Script,[string]$Description,[string]$Icon) {
    if (Test-Path -LiteralPath $Path) { Remove-Item -LiteralPath $Path -Force }
    $taskShortcut=$taskShell.CreateShortcut($Path)
    $taskShortcut.TargetPath=$taskPowerShell
    $taskShortcut.Arguments='-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File "' + (Join-Path $taskInstallRoot $Script) + '"'
    $taskShortcut.WorkingDirectory=$taskInstallRoot;$taskShortcut.WindowStyle=7;$taskShortcut.Description=$Description;$taskShortcut.IconLocation=$Icon + ',0';$taskShortcut.Save()
}
New-TaskShortcut $taskDesktopWallpaper 'launch.ps1' 'Codex（开机动画与静态/动态壁纸）' $taskIconPath
New-TaskShortcut (Join-Path $taskDesktop 'Codex 壁纸管理器.lnk') 'wallpaper-manager.ps1' '更换 Codex 静态或动态壁纸' $taskIconPath
New-TaskShortcut (Join-Path $taskDesktop '卸载 Codex 动画与壁纸.lnk') '卸载.ps1' '恢复官方 Codex 启动入口' $taskIconPath
foreach ($taskOldLink in @('Codex Background Manager.lnk','Restore Codex Appearance.lnk')) {
    $taskOldPath=Join-Path $taskDesktop $taskOldLink
    if (Test-Path -LiteralPath $taskOldPath) { Remove-Item -LiteralPath $taskOldPath -Force }
}
$taskMetadata=[ordered]@{schema='codex-startup-wallpaper-install/2';installedAt=(Get-Date).ToString('o');source=$taskSourceRoot;installRoot=$taskInstallRoot;legacyRoot=$taskLegacyRoot;packageFullName=$taskPackage.PackageFullName}
$taskMetadata | ConvertTo-Json | Set-Content -LiteralPath (Join-Path $taskInstallRoot 'install-state.json') -Encoding UTF8
Write-Output ('安装完成：' + $taskInstallRoot)
Write-Output '请使用桌面“Codex 动画壁纸版”打开；使用“Codex 壁纸管理器”更换壁纸。'
