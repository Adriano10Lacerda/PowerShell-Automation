#Requires -Version 7.0

<#
.SYNOPSIS
    Runs every test suite of PowerShell Automation and writes one consolidated result.

.DESCRIPTION
    Each Test-*.ps1 suite runs in its own pwsh process (no shared state), with a timeout.
    A summary table is printed and a JSON result is written to TestResults/.

    Test-Configuration.ps1 needs a private, empty workspace whose parent folders cannot be
    changed by other users (normally only true on the homologation VM). It is skipped unless
    -ConfigurationWorkspaceRoot is given.

.EXAMPLE
    pwsh -File .\Tests\Run-AllTests.ps1

.EXAMPLE
    pwsh -File .\Tests\Run-AllTests.ps1 -ConfigurationWorkspaceRoot D:\PSA-Workspace
#>

[CmdletBinding()]
param(
    [int]$TimeoutSeconds = 300,

    [string]$ConfigurationWorkspaceRoot,

    [string]$ResultsDirectory
)

$ErrorActionPreference = 'Stop'

$repoRoot = Split-Path -Parent $PSScriptRoot
if ([string]::IsNullOrWhiteSpace($ResultsDirectory)) {
    $ResultsDirectory = Join-Path $repoRoot 'TestResults'
}
$null = New-Item -ItemType Directory -Path $ResultsDirectory -Force
$logDirectory = Join-Path $ResultsDirectory 'logs'
$null = New-Item -ItemType Directory -Path $logDirectory -Force

$pwshPath = (Get-Process -Id $PID).Path

$suites = Get-ChildItem -Path $repoRoot -Recurse -File -Filter 'Test-*.ps1' |
    Where-Object { $_.FullName -notmatch '[\\/](\.git|TestResults|dist)[\\/]' } |
    Sort-Object FullName

$results = foreach ($suite in $suites) {
    $relative = [System.IO.Path]::GetRelativePath($repoRoot, $suite.FullName)
    $arguments = @('-NoProfile', '-NonInteractive', '-File', $suite.FullName)

    if ($suite.Name -eq 'Test-Configuration.ps1') {
        if ([string]::IsNullOrWhiteSpace($ConfigurationWorkspaceRoot)) {
            [PSCustomObject]@{
                Suite = $relative; Status = 'SKIPPED'; ExitCode = $null; Seconds = 0
                Note = 'Requires -ConfigurationWorkspaceRoot (homologation VM)'
            }
            continue
        }
        $arguments += @('-WorkspaceRoot', $ConfigurationWorkspaceRoot)
    }

    $safeName = ($relative -replace '[\\/:]', '_') -replace '\.ps1$', ''
    $stdout = Join-Path $logDirectory "$safeName.out.log"
    $stderr = Join-Path $logDirectory "$safeName.err.log"

    $watch = [System.Diagnostics.Stopwatch]::StartNew()
    $process = Start-Process -FilePath $pwshPath -ArgumentList $arguments `
        -WorkingDirectory $suite.DirectoryName `
        -RedirectStandardOutput $stdout -RedirectStandardError $stderr `
        -NoNewWindow -PassThru

    $finished = $process.WaitForExit($TimeoutSeconds * 1000)
    if (-not $finished) {
        $process.Kill($true)
        $status = 'TIMEOUT'
        $exitCode = $null
    }
    else {
        $process.WaitForExit()
        $exitCode = $process.ExitCode
        $status = if ($exitCode -eq 0) { 'PASS' } else { 'FAIL' }
    }
    $watch.Stop()

    $lastLine = Get-Content -LiteralPath $stdout -ErrorAction SilentlyContinue |
        Where-Object { -not [string]::IsNullOrWhiteSpace($_) } |
        Select-Object -Last 1

    [PSCustomObject]@{
        Suite    = $relative
        Status   = $status
        ExitCode = $exitCode
        Seconds  = [Math]::Round($watch.Elapsed.TotalSeconds, 1)
        Note     = if ($lastLine) { ($lastLine -replace '\e\[[0-9;]*m', '').Trim() } else { '' }
    }
}

$results | Format-Table Suite, Status, Seconds, Note -AutoSize -Wrap | Out-String -Width 220 | Write-Output

$passed = @($results | Where-Object Status -eq 'PASS').Count
$failed = @($results | Where-Object { $_.Status -in 'FAIL', 'TIMEOUT' }).Count
$skipped = @($results | Where-Object Status -eq 'SKIPPED').Count

$summary = [PSCustomObject]@{
    Timestamp         = (Get-Date).ToString('o')
    PowerShellVersion = $PSVersionTable.PSVersion.ToString()
    OS                = [System.Runtime.InteropServices.RuntimeInformation]::OSDescription
    Commit            = (& git -C $repoRoot rev-parse --short HEAD 2>$null)
    Total             = @($results).Count
    Passed            = $passed
    Failed            = $failed
    Skipped           = $skipped
    Suites            = @($results)
}

$jsonPath = Join-Path $ResultsDirectory 'test-summary.json'
$summary | ConvertTo-Json -Depth 5 | Set-Content -LiteralPath $jsonPath -Encoding utf8

Write-Output ("Suites: {0} | PASS: {1} | FAIL: {2} | SKIPPED: {3}" -f $summary.Total, $passed, $failed, $skipped)
Write-Output "Result file: $jsonPath"

if ($failed -gt 0) { exit 1 }
exit 0
