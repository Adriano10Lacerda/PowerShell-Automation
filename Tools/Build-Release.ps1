#Requires -Version 7.0

<#
.SYNOPSIS
    Builds the customer package (zip + SHA256) of PowerShell Automation.

.DESCRIPTION
    Only files tracked by Git are packaged, so local configuration (*.json without .example),
    backups (*.bak*), generated reports and test results can never leak into a release.
    Developer-only content (tests, validation harnesses, CI, tools, internal docs, the
    experimental GUI and the legacy terminal menu) is excluded.

    With -CertificateThumbprint, every .ps1/.psm1/.psd1 in the package is signed with
    Authenticode (SHA256 + RFC 3161 timestamp) and verified before zipping.

.EXAMPLE
    pwsh -File .\Tools\Build-Release.ps1

.EXAMPLE
    pwsh -File .\Tools\Build-Release.ps1 -CertificateThumbprint 0123ABCD...
#>

[CmdletBinding()]
param(
    [string]$OutputDirectory,

    [string]$CertificateThumbprint,

    [string]$TimestampServer = 'http://timestamp.digicert.com'
)

$ErrorActionPreference = 'Stop'
$repoRoot = Split-Path -Parent $PSScriptRoot
if ([string]::IsNullOrWhiteSpace($OutputDirectory)) {
    $OutputDirectory = Join-Path $repoRoot 'dist'
}

$manifest = Import-PowerShellDataFile -LiteralPath (Join-Path $repoRoot 'PowerShellAutomation.psd1')
$version = $manifest.ModuleVersion
$packageName = "PowerShellAutomation-$version"

# Paths are relative, with forward slashes, as printed by git ls-files.
$excludePatterns = @(
    '^Tests/', '^Validation/', '^Tools/', '^\.github/', '^dist/', '^TestResults/',
    '^11-Interface-GUI/',
    '^09-Interface/Interface\.ps1$',
    '(^|/)Test-[^/]*\.ps1$',
    '(^|/)README\.md$',
    '^docs/(?!cliente/)',
    '^\.gitignore$',
    '\.bak',
    '(^|/)(?!.*\.example\.json$)[^/]*\.json$'
)

$tracked = @(& git -C $repoRoot ls-files)
if ($LASTEXITCODE -ne 0 -or $tracked.Count -eq 0) {
    throw 'git ls-files failed; run this script inside the Git repository.'
}

$files = @($tracked | Where-Object {
    $path = $_
    -not ($excludePatterns | Where-Object { $path -match $_ })
})

$staging = Join-Path $OutputDirectory $packageName
if (Test-Path -LiteralPath $staging) {
    Remove-Item -LiteralPath $staging -Recurse -Force
}
$null = New-Item -ItemType Directory -Path $staging -Force

foreach ($relative in $files) {
    $source = Join-Path $repoRoot $relative
    if (-not (Test-Path -LiteralPath $source -PathType Leaf)) {
        throw "Tracked file missing from the working tree: $relative"
    }
    $target = Join-Path $staging $relative
    $null = New-Item -ItemType Directory -Path (Split-Path -Parent $target) -Force
    Copy-Item -LiteralPath $source -Destination $target
}

$required = @(
    'Install.ps1', 'Uninstall.ps1', 'Start-PowerShellAutomation.cmd', 'EULA.md', 'LICENSE',
    'PowerShellAutomation.psd1', '10-Interface-V2/Interface-V2.ps1', 'Core/Localization/Strings.psd1'
)
foreach ($item in $required) {
    if (-not (Test-Path -LiteralPath (Join-Path $staging $item))) {
        throw "Package is missing required file: $item"
    }
}

if ($CertificateThumbprint) {
    $certificate = Get-Item -LiteralPath "Cert:\CurrentUser\My\$CertificateThumbprint" -ErrorAction Stop
    if (-not $certificate.HasPrivateKey) {
        throw 'The signing certificate has no private key.'
    }
    $scripts = Get-ChildItem -LiteralPath $staging -Recurse -File -Include *.ps1, *.psm1, *.psd1
    foreach ($script in $scripts) {
        $signature = Set-AuthenticodeSignature -FilePath $script.FullName -Certificate $certificate `
            -HashAlgorithm SHA256 -TimestampServer $TimestampServer
        if ($signature.Status -ne 'Valid') {
            throw "Signing failed for $($script.FullName): $($signature.StatusMessage)"
        }
    }
    Write-Output "Signed $($scripts.Count) script files."
}

$zipPath = Join-Path $OutputDirectory "$packageName.zip"
if (Test-Path -LiteralPath $zipPath) {
    Remove-Item -LiteralPath $zipPath -Force
}
Compress-Archive -Path (Join-Path $staging '*') -DestinationPath $zipPath -CompressionLevel Optimal

$hash = (Get-FileHash -LiteralPath $zipPath -Algorithm SHA256).Hash
Set-Content -LiteralPath "$zipPath.sha256" -Value "$hash  $packageName.zip" -Encoding ascii

Write-Output "Package : $zipPath"
Write-Output "Files   : $($files.Count)"
Write-Output "SHA256  : $hash"
Write-Output "Signed  : $([bool]$CertificateThumbprint)"
