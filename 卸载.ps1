param([switch]$KeepFiles)
$ErrorActionPreference='Stop'
$env:PSModulePath=Join-Path $env:SystemRoot 'System32/WindowsPowerShell/v1.0/Modules'
$taskDesktop=[Environment]::GetFolderPath('Desktop')
$taskDesktopCodex=Join-Path $taskDesktop 'Codex.lnk'
$taskPackage=Get-AppxPackage OpenAI.Codex | Select-Object -First 1
if (-not $taskPackage) { throw '没有找到 Microsoft Store 版官方 Codex。' }
if (Test-Path -LiteralPath $taskDesktopCodex) { Remove-Item -LiteralPath $taskDesktopCodex -Force }
$taskShortcut=(New-Object -ComObject WScript.Shell).CreateShortcut($taskDesktopCodex)
$taskShortcut.TargetPath=Join-Path $env:SystemRoot 'explorer.exe'
$taskShortcut.Arguments='shell:AppsFolder\' + $taskPackage.PackageFamilyName + '!App'
$taskIconPath=Join-Path $taskPackage.InstallLocation 'app/resources/chatgpt-app-dark.ico'
if (-not (Test-Path -LiteralPath $taskIconPath)) { $taskIconPath=Join-Path $taskPackage.InstallLocation 'app/ChatGPT.exe' }
$taskShortcut.IconLocation=$taskIconPath + ',0';$taskShortcut.Description='Codex';$taskShortcut.Save()
foreach ($taskName in @('Codex 动画壁纸版.lnk','Codex 壁纸管理器.lnk','卸载 Codex 动画与壁纸.lnk')) {
    $taskPath=Join-Path $taskDesktop $taskName
    if (Test-Path -LiteralPath $taskPath) { Remove-Item -LiteralPath $taskPath -Force }
}
Write-Output '已恢复官方 Codex 桌面入口。完全退出并重新打开 Codex 后生效。'
if (-not $KeepFiles) {
    $taskActual=[IO.Path]::GetFullPath($PSScriptRoot).TrimEnd('\')
    $taskExpectedLocal=[IO.Path]::GetFullPath((Join-Path $env:LOCALAPPDATA 'CodexStartupWallpaper')).TrimEnd('\')
    $taskExpectedProfile=[IO.Path]::GetFullPath((Join-Path $env:USERPROFILE 'CodexStartupWallpaper')).TrimEnd('\')
    if ($taskActual -notin @($taskExpectedLocal,$taskExpectedProfile)) { throw '为安全起见，只允许自动删除标准安装目录。' }
    $taskPowerShell=Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe'
    $taskEscaped=$taskActual.Replace("'","''")
    $taskCommand="Start-Sleep -Seconds 2; Remove-Item -LiteralPath '$taskEscaped' -Recurse -Force"
    Start-Process -FilePath $taskPowerShell -ArgumentList @('-NoProfile','-Command',$taskCommand) -WindowStyle Hidden
}
