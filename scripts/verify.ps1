param([Parameter(Mandatory=$true)][string]$Godot)
$ErrorActionPreference = 'Stop'
$enginePath = (Resolve-Path -LiteralPath $Godot).Path
$projectPath = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
$testPath = Join-Path ([IO.Path]::GetTempPath()) ('TheLastHeir_Checks_' + [Guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $testPath | Out-Null
$previousAppData = $env:APPDATA
try {
    $env:APPDATA = $testPath
    foreach ($testName in @('verify_flow', 'verify_interface', 'verify_complete')) {
        $logPath = Join-Path $testPath ($testName + '.log')
        & $enginePath --headless --path $projectPath --script "res://$testName.gd" --quit-after 3000 *> $logPath
        $exitCode = $LASTEXITCODE
        $log = Get-Content -LiteralPath $logPath -Raw
        if ($exitCode -ne 0 -or $log -match '(?m)^FAIL |SCRIPT ERROR|^ERROR:' -or $log -notmatch 'CHECKS.*FAILURES 0') {
            throw "Check failed: $testName. Log: $logPath"
        }
        Get-Content -LiteralPath $logPath -Tail 1
    }
    Write-Output "Logs: $testPath"
} finally {
    $env:APPDATA = $previousAppData
}
