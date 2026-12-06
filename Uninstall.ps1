#Requires -Version 7.0

<#
.SYNOPSIS
    Removes PowerShell Automation for the current Windows user.

.DESCRIPTION
    Deletes the install folder and the Start Menu shortcut. The folder is deleted only if it
    contains the install-info.json written by Install.ps1, so a wrong path cannot erase other data.

    The audit log and settings (%LOCALAPPDATA%\PowerShellAutomation) are KEPT by default, because
    the audit log may be needed as evidence. Use -RemoveData to delete them as well.

.EXAMPLE
    pwsh -File .\Uninstall.ps1

.EXAMPLE
    pwsh -File .\Uninstall.ps1 -RemoveData
#>

[CmdletBinding(SupportsShouldProcess, ConfirmImpact = 'High')]
param(
    [string]$InstallPath = (Join-Path ([Environment]::GetFolderPath('LocalApplicationData')) 'Programs\PowerShellAutomation'),

    [switch]$RemoveData
)

$ErrorActionPreference = 'Stop'
$targetRoot = [System.IO.Path]::GetFullPath($InstallPath)
$marker = Join-Path $targetRoot 'install-info.json'

if (-not (Test-Path -LiteralPath $marker -PathType Leaf)) {
    throw "No PowerShell Automation installation found at '$targetRoot' (install-info.json missing). Nothing was deleted."
}
$info = Get-Content -LiteralPath $marker -Raw | ConvertFrom-Json
if ($info.Product -ne 'PowerShell Automation') {
    throw "install-info.json at '$targetRoot' does not belong to PowerShell Automation. Nothing was deleted."
}

# Leave the folder before deleting it (this script may be running from inside it).
Set-Location -LiteralPath ([System.IO.Path]::GetTempPath())

$shortcutPath = Join-Path ([Environment]::GetFolderPath('Programs')) 'PowerShell Automation.lnk'
if ((Test-Path -LiteralPath $shortcutPath) -and $PSCmdlet.ShouldProcess($shortcutPath, 'Remove shortcut')) {
    Remove-Item -LiteralPath $shortcutPath -Force
}

if ($PSCmdlet.ShouldProcess($targetRoot, 'Remove PowerShell Automation')) {
    Remove-Item -LiteralPath $targetRoot -Recurse -Force
    Write-Host "Removido / Removed: $targetRoot" -ForegroundColor Green
}

$dataRoot = $env:PSA_DATA_ROOT
if ([string]::IsNullOrWhiteSpace($dataRoot)) {
    $dataRoot = Join-Path ([Environment]::GetFolderPath('LocalApplicationData')) 'PowerShellAutomation'
}

if ($RemoveData) {
    if ((Test-Path -LiteralPath $dataRoot) -and $PSCmdlet.ShouldProcess($dataRoot, 'Remove settings and audit log')) {
        Remove-Item -LiteralPath $dataRoot -Recurse -Force
        Write-Host "Dados removidos / Data removed: $dataRoot" -ForegroundColor Yellow
    }
}
elseif (Test-Path -LiteralPath $dataRoot) {
    Write-Host "Registros de auditoria e configurações mantidos / Audit log and settings kept: $dataRoot" -ForegroundColor Gray
}
