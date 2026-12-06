param([switch]$DelayRestart,[switch]$DiagnoseOnly)
$ErrorActionPreference='Stop'
$taskLaunchMutex=$null
$taskLaunchAcquired=$false
$taskOutcome='started'
$taskLogPath=Join-Path $PSScriptRoot 'launcher-events.jsonl'
function Write-TaskLaunchEvent([string]$Event,[string]$Message='') {
    try {
        $taskRecord=[ordered]@{time=(Get-Date).ToUniversalTime().ToString('o');event=$Event;pid=$PID;message=$Message}
        Add-Content -LiteralPath $taskLogPath -Value ($taskRecord | ConvertTo-Json -Compress) -Encoding UTF8
    } catch {}
}
function Show-TaskLaunchError([string]$Message,[string]$Title='Codex 启动失败') {
    Add-Type -AssemblyName System.Windows.Forms
    Add-Type -AssemblyName System.Drawing
    $taskOwner=New-Object Windows.Forms.Form
    $taskOwner.TopMost=$true;$taskOwner.ShowInTaskbar=$false;$taskOwner.StartPosition='CenterScreen'
    $taskOwner.Size=New-Object Drawing.Size(1,1);$taskOwner.Opacity=.01
    try {
        $taskOwner.Show();$taskOwner.Activate();$taskOwner.BringToFront()
        [Windows.Forms.MessageBox]::Show($taskOwner,$Message,$Title,[Windows.Forms.MessageBoxButtons]::OK,[Windows.Forms.MessageBoxIcon]::Error) | Out-Null
    } finally { $taskOwner.Close();$taskOwner.Dispose() }
}
Write-TaskLaunchEvent 'launcher-entered' ('delay=' + [bool]$DelayRestart + '; diagnose=' + [bool]$DiagnoseOnly + '; cwd=' + (Get-Location).Path)
try {
    # A second click must never restart the app while the first launch is attaching.
    $taskUserSid=[Security.Principal.WindowsIdentity]::GetCurrent().User.Value
    $taskLaunchMutex=[Threading.Mutex]::new($false,('Local\CodexStartup_' + $taskUserSid))
    try { $taskLaunchAcquired=$taskLaunchMutex.WaitOne(0) }
    catch [Threading.AbandonedMutexException] { $taskLaunchAcquired=$true }
    if (-not $taskLaunchAcquired) {
        $taskOutcome='mutex-busy';Write-TaskLaunchEvent 'launcher-skipped' 'Another launcher owns the startup mutex.'
        Show-TaskLaunchError '另一个 Codex 启动过程仍在运行。请等待 20 秒后重试。' 'Codex 正在启动'
        exit 2
    }
    Write-TaskLaunchEvent 'mutex-acquired'
    $env:PSModulePath=Join-Path $env:SystemRoot 'System32/WindowsPowerShell/v1.0/Modules'
    $taskPackage=Get-AppxPackage OpenAI.Codex | Select-Object -First 1
    if (-not $taskPackage) { throw 'Official Codex is not installed.' }
    $taskNode=Join-Path $taskPackage.InstallLocation 'app/resources/cua_node/bin/node.exe'
    if (-not (Test-Path -LiteralPath $taskNode)) {
        $taskNodeCommand=Get-Command node.exe -ErrorAction SilentlyContinue
        if (-not $taskNodeCommand) { throw 'Install Node.js 22 or newer if Codex does not include a Node runtime.' }
        $taskNode=$taskNodeCommand.Source
    }
    Write-TaskLaunchEvent 'runtime-resolved' ('package=' + $taskPackage.PackageFullName + '; node=' + $taskNode)
    $taskStamp=Get-Date -Format 'yyyyMMdd-HHmmss-fff'
    $taskNodeOut=Join-Path $PSScriptRoot ('launcher-node-' + $taskStamp + '-' + $PID + '.stdout.log')
    $taskNodeErr=Join-Path $PSScriptRoot ('launcher-node-' + $taskStamp + '-' + $PID + '.stderr.log')
    if ($DiagnoseOnly) {
        $taskPreviousErrorAction=$ErrorActionPreference
        try {
            $ErrorActionPreference='Continue'
            & $taskNode '--check' (Join-Path $PSScriptRoot 'run-windows.mjs') 1> $taskNodeOut 2> $taskNodeErr
            $taskCheckExitCode=$LASTEXITCODE
        } finally { $ErrorActionPreference=$taskPreviousErrorAction }
        if ($taskCheckExitCode -ne 0) { throw ('Node 语法检查失败，退出码 ' + $taskCheckExitCode + '。') }
        $taskOutcome='diagnostics-passed';Write-TaskLaunchEvent 'diagnostics-passed' ('node=' + $taskNode)
        Write-Output 'Codex launcher diagnostics passed.'
        exit 0
    }
    $taskArguments=@((Join-Path $PSScriptRoot 'run-windows.mjs'))
    if ($DelayRestart) { $taskArguments+='--delay';$taskArguments+='10000' }
    Write-TaskLaunchEvent 'helper-starting' (($taskArguments -join ' ') + '; stdout=' + $taskNodeOut + '; stderr=' + $taskNodeErr)
    $taskPreviousErrorAction=$ErrorActionPreference
    try {
        $ErrorActionPreference='Continue'
        & $taskNode @taskArguments 1> $taskNodeOut 2> $taskNodeErr
        $taskHelperExitCode=$LASTEXITCODE
    } finally { $ErrorActionPreference=$taskPreviousErrorAction }
    Write-TaskLaunchEvent 'helper-exited' ('exitCode=' + $taskHelperExitCode)
    if ($taskHelperExitCode -ne 0) {
        $taskDetail=''
        if (Test-Path -LiteralPath $taskNodeErr) {
            $taskDetail=(Get-Content -LiteralPath $taskNodeErr -Raw -ErrorAction SilentlyContinue).Trim()
            if ($taskDetail.Length -gt 1800) { $taskDetail=$taskDetail.Substring($taskDetail.Length-1800) }
        }
        throw ('启动动画接入失败，退出码 ' + $taskHelperExitCode + '。' + $(if($taskDetail){"`r`n`r`n"+$taskDetail}else{''}) + "`r`n`r`n日志：" + $taskLogPath)
    }
    $taskOutcome='success';Write-TaskLaunchEvent 'launcher-success'
} catch {
    $taskOutcome='failed';Write-TaskLaunchEvent 'launcher-error' $_.Exception.ToString()
    Show-TaskLaunchError ($_.Exception.Message + "`r`n`r`n详细日志：" + $taskLogPath)
    exit 1
} finally {
    Write-TaskLaunchEvent 'launcher-leaving' $taskOutcome
    if ($taskLaunchAcquired) { $taskLaunchMutex.ReleaseMutex() }
    if ($taskLaunchMutex) { $taskLaunchMutex.Dispose() }
}
