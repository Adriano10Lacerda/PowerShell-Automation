#Requires -Version 7.0

<#
.SYNOPSIS
    PowerShell Automation - main entry point.

.DESCRIPTION
    Loads per-user settings, the language layer (pt-BR / en-US) and the audit log,
    then starts the main menu (Start-V2Interface from Interface-V2-Functions.psm1).
    Every session start and end is written to the audit log.

.PARAMETER Language
    Overrides the saved language for this session only (pt-BR or en-US).

.EXAMPLE
    pwsh -File .\10-Interface-V2\Interface-V2.ps1

.EXAMPLE
    pwsh -File .\10-Interface-V2\Interface-V2.ps1 -Language en-US
#>

[CmdletBinding()]
param(
    [ValidateSet('pt-BR', 'en-US')]
    [string]$Language
)

$ErrorActionPreference = "Stop"

if (-not $IsWindows) {
    Write-Host ""
    Write-Host "PowerShell Automation requires Windows." -ForegroundColor Red
    Write-Host ""
    exit 1
}

$coreRoot = Join-Path (Split-Path -Parent $PSScriptRoot) "Core"
$functionsPath = Join-Path $PSScriptRoot "Interface-V2-Functions.psm1"
$requiredModules = @(
    (Join-Path $coreRoot "Settings\Settings.psm1"),
    (Join-Path $coreRoot "Localization\Localization.psm1"),
    (Join-Path $coreRoot "Audit\Audit-Log.psm1"),
    $functionsPath,
    (Join-Path $PSScriptRoot "Interface-V2-Menus.psm1")
)

foreach ($modulePath in $requiredModules) {
    if (-not (Test-Path -LiteralPath $modulePath)) {
        Write-Host ""
        Write-Host "Arquivo do produto não encontrado / Product file not found: $modulePath" -ForegroundColor Red
        Write-Host ""
        exit 1
    }
}

$localizationEnabled = $false

try {
    foreach ($modulePath in $requiredModules) {
        Import-Module $modulePath -Force -ErrorAction Stop -Global -DisableNameChecking
    }

    $settings = Get-PSASettings
    $sessionLanguage = if ($Language) { $Language } else { $settings.Language }

    Enable-PSALocalization -Language $sessionLanguage
    $localizationEnabled = $true

    $null = Write-PSAAuditEvent -Module 'Session' -Action 'Start' -Result Started -Details "Language=$sessionLanguage; Version=$(Get-PSAProductVersion)"

    Start-V2Interface

    $null = Write-PSAAuditEvent -Module 'Session' -Action 'End' -Result Success
}
catch {
    Write-Host ""
    Write-Host "Erro ao iniciar Power Shell Automation V2:" -ForegroundColor Red
    Write-Host $_.Exception.Message -ForegroundColor Red
    Write-Host ""
    if (Get-Command Write-PSAAuditEvent -ErrorAction Ignore) {
        $null = Write-PSAAuditEvent -Module 'Session' -Action 'End' -Result Failure -Details $_.Exception.Message
    }
    exit 1
}
finally {
    if ($localizationEnabled) {
        Disable-PSALocalization
    }
}
