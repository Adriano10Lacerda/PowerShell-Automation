#Requires -Version 7.0

<#
.SYNOPSIS
    Installs or updates PowerShell Automation for the current Windows user.

.DESCRIPTION
    - Copies the product to the install folder (default: %LOCALAPPDATA%\Programs\PowerShellAutomation).
    - Never overwrites your configuration files (*.json) on update.
    - Creates each missing configuration file from its *.example.json model.
    - Removes the "downloaded from the Internet" mark from the product scripts so PowerShell runs them.
    - Creates a Start Menu shortcut "PowerShell Automation".
    No administrator rights are needed. Nothing is sent over the network.

.PARAMETER InstallPath
    Destination folder.

.PARAMETER AcceptEula
    Accepts EULA.md without the interactive question (silent installs).

.PARAMETER NoShortcut
    Does not create the Start Menu shortcut.

.PARAMETER LicensedTo
    Name of the licensed customer, shown at the bottom of the main menu.
    On update, the name of the previous installation is kept when this is not given.

.EXAMPLE
    pwsh -ExecutionPolicy Bypass -File .\Install.ps1
#>

[CmdletBinding()]
param(
    [string]$InstallPath = (Join-Path ([Environment]::GetFolderPath('LocalApplicationData')) 'Programs\PowerShellAutomation'),

    [switch]$AcceptEula,

    [switch]$NoShortcut,

    [ValidateLength(0, 80)]
    [string]$LicensedTo
)

$ErrorActionPreference = 'Stop'

if (-not $IsWindows) {
    throw 'PowerShell Automation requires Windows.'
}

$sourceRoot = [System.IO.Path]::GetFullPath($PSScriptRoot)
$targetRoot = [System.IO.Path]::GetFullPath($InstallPath)
$manifest = Import-PowerShellDataFile -LiteralPath (Join-Path $sourceRoot 'PowerShellAutomation.psd1')
$version = $manifest.ModuleVersion

$sourcePrefix = $sourceRoot.TrimEnd('\') + '\'
if ($targetRoot.TrimEnd('\') -ieq $sourceRoot.TrimEnd('\') -or $targetRoot.StartsWith($sourcePrefix, [StringComparison]::OrdinalIgnoreCase)) {
    throw "Install folder must be outside the package folder ($sourceRoot)."
}
if ($targetRoot.Length -le 3) {
    throw 'Refusing to install into the root of a drive.'
}

Write-Host ''
Write-Host "PowerShell Automation $version" -ForegroundColor Cyan
Write-Host "Destino / Destination: $targetRoot"
Write-Host ''

if (-not $AcceptEula) {
    Write-Host 'Leia o contrato de licença / Read the license agreement:' -ForegroundColor Yellow
    Write-Host "  $(Join-Path $sourceRoot 'EULA.md')"
    $answer = Read-Host 'Digite ACEITO para aceitar / Type ACCEPT to accept'
    if ($answer -cne 'ACEITO' -and $answer -cne 'ACCEPT') {
        Write-Host 'Instalação cancelada / Installation cancelled.' -ForegroundColor Red
        exit 1
    }
}

# Licensed customer: parameter > previous installation > question (interactive installs only).
$infoPath = Join-Path $targetRoot 'install-info.json'
if (-not $PSBoundParameters.ContainsKey('LicensedTo') -and (Test-Path -LiteralPath $infoPath)) {
    try {
        $previous = Get-Content -LiteralPath $infoPath -Raw -Encoding utf8 | ConvertFrom-Json -ErrorAction Stop
        if ($previous.PSObject.Properties.Name -contains 'LicensedTo') { $LicensedTo = [string]$previous.LicensedTo }
    }
    catch { $null = $_ }
}
if (-not $PSBoundParameters.ContainsKey('LicensedTo') -and [string]::IsNullOrWhiteSpace($LicensedTo) -and -not $AcceptEula) {
    $LicensedTo = Read-Host 'Nome da empresa licenciada / Licensed company name (ENTER = em branco / blank)'
}
$LicensedTo = (([string]$LicensedTo) -replace '[\p{Cc}\p{Cf}]', '').Trim()
if ($LicensedTo.Length -gt 80) { $LicensedTo = $LicensedTo.Substring(0, 80) }

$null = New-Item -ItemType Directory -Path $targetRoot -Force

$copied = 0
$preserved = 0
$sourceFiles = Get-ChildItem -LiteralPath $sourceRoot -Recurse -File
foreach ($file in $sourceFiles) {
    $relative = [System.IO.Path]::GetRelativePath($sourceRoot, $file.FullName)
    $destination = Join-Path $targetRoot $relative

    $isLocalConfig = $file.Extension -ieq '.json' -and $file.Name -notlike '*.example.json'
    if ($isLocalConfig -and (Test-Path -LiteralPath $destination)) {
        $preserved++
        continue
    }

    $null = New-Item -ItemType Directory -Path (Split-Path -Parent $destination) -Force
    Copy-Item -LiteralPath $file.FullName -Destination $destination -Force
    $copied++
}

# Create local configuration files from their models when missing.
$created = 0
foreach ($example in Get-ChildItem -LiteralPath $targetRoot -Recurse -File -Filter '*.example.json') {
    $local = Join-Path $example.DirectoryName ($example.Name -replace '\.example\.json$', '.json')
    if (-not (Test-Path -LiteralPath $local)) {
        Copy-Item -LiteralPath $example.FullName -Destination $local
        $created++
    }
}

# Files extracted from a downloaded zip carry the Internet zone mark; PowerShell's
# RemoteSigned policy blocks them unless they are signed. The operator chose to install them.
Get-ChildItem -LiteralPath $targetRoot -Recurse -File -Include *.ps1, *.psm1, *.psd1, *.cmd |
    Unblock-File

$info = [ordered]@{
    Product     = 'PowerShell Automation'
    Version     = $version
    InstalledAt = (Get-Date).ToString('o')
    InstallPath = $targetRoot
    InstalledBy = [System.Security.Principal.WindowsIdentity]::GetCurrent().Name
    LicensedTo  = $LicensedTo
}
$info | ConvertTo-Json | Set-Content -LiteralPath $infoPath -Encoding utf8

if (-not $NoShortcut) {
    $pwsh = (Get-Command pwsh -ErrorAction Stop).Source
    $programs = [Environment]::GetFolderPath('Programs')
    $shortcutPath = Join-Path $programs 'PowerShell Automation.lnk'
    $shell = New-Object -ComObject WScript.Shell
    $shortcut = $shell.CreateShortcut($shortcutPath)
    $shortcut.TargetPath = $pwsh
    $shortcut.Arguments = '-NoProfile -File "' + (Join-Path $targetRoot '10-Interface-V2\Interface-V2.ps1') + '"'
    $shortcut.WorkingDirectory = $targetRoot
    $shortcut.Description = 'PowerShell Automation'
    $shortcut.Save()
    Write-Host "Atalho criado / Shortcut created: $shortcutPath" -ForegroundColor Green
}

$auditModule = Join-Path $targetRoot 'Core\Audit\Audit-Log.psm1'
if (Test-Path -LiteralPath $auditModule) {
    Import-Module $auditModule -Force
    $null = Write-PSAAuditEvent -Module 'Installer' -Action 'Install' -Target $targetRoot -Result Success -Details "Version=$version"
}

Write-Host ''
Write-Host "Instalado / Installed: $copied arquivos/files; $preserved configurações preservadas/settings kept; $created configurações criadas/settings created." -ForegroundColor Green
Write-Host "Para abrir / To start: menu Iniciar > PowerShell Automation, ou / or:"
Write-Host "  pwsh -File `"$(Join-Path $targetRoot '10-Interface-V2\Interface-V2.ps1')`""
Write-Host ''
