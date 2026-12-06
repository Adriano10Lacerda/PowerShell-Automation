#Requires -Version 7.0

<#
.SYNOPSIS
    Per-user product settings (language and AD defaults) for PowerShell Automation.

.DESCRIPTION
    Settings live in <DataRoot>\settings.json. DataRoot is %LOCALAPPDATA%\PowerShellAutomation,
    or the folder in the PSA_DATA_ROOT environment variable (used by tests and portable installs).
    No password, token or credential is ever stored here.
#>

Set-StrictMode -Version Latest

$script:SupportedLanguages = @('pt-BR', 'en-US')
$script:ProductVersion = '1.0.0'

function Get-PSAProductVersion {
    [CmdletBinding()]
    param()
    return $script:ProductVersion
}

function ConvertTo-PSADisplayText {
    [CmdletBinding()]
    param([AllowNull()][object]$Value, [int]$MaxLength = 80)

    $text = ([string]$Value) -replace '[\p{Cc}\p{Cf}]', ''
    $text = $text.Trim()
    if ($text.Length -gt $MaxLength) { $text = $text.Substring(0, $MaxLength) }
    return $text
}

function Get-PSAProductInfo {
    <#
    .SYNOPSIS
        Product identity shown on screen: version, licensed customer and vendor support contact.
    .DESCRIPTION
        LicensedTo comes from install-info.json (written by Install.ps1 -LicensedTo).
        SupportContact comes from Core/Settings/Product.psd1 (filled by the vendor before Build-Release).
        Missing or invalid files give empty values; this function never throws.
    #>
    [CmdletBinding()]
    param()

    $productRoot = [System.IO.Path]::GetFullPath((Join-Path $PSScriptRoot '..\..'))
    $licensedTo = ''
    $supportContact = ''

    $installInfo = Join-Path $productRoot 'install-info.json'
    if (Test-Path -LiteralPath $installInfo -PathType Leaf) {
        try {
            $info = Get-Content -LiteralPath $installInfo -Raw -Encoding utf8 | ConvertFrom-Json -ErrorAction Stop
            if ($info.PSObject.Properties.Name -contains 'LicensedTo') {
                $licensedTo = ConvertTo-PSADisplayText -Value $info.LicensedTo
            }
        }
        catch { $null = $_ }
    }

    $productFile = Join-Path $PSScriptRoot 'Product.psd1'
    if (Test-Path -LiteralPath $productFile -PathType Leaf) {
        try {
            $product = Import-PowerShellDataFile -LiteralPath $productFile -ErrorAction Stop
            if ($product.ContainsKey('SupportContact')) {
                $supportContact = ConvertTo-PSADisplayText -Value $product.SupportContact
            }
        }
        catch { $null = $_ }
    }

    return [PSCustomObject]@{
        Version        = $script:ProductVersion
        LicensedTo     = $licensedTo
        SupportContact = $supportContact
    }
}

function Get-PSASupportedLanguage {
    [CmdletBinding()]
    param()
    return $script:SupportedLanguages
}

function Get-PSADataRoot {
    [CmdletBinding()]
    param()

    $root = $env:PSA_DATA_ROOT
    if ([string]::IsNullOrWhiteSpace($root)) {
        $base = [Environment]::GetFolderPath([Environment+SpecialFolder]::LocalApplicationData)
        if ([string]::IsNullOrWhiteSpace($base)) {
            throw 'Could not resolve the LocalApplicationData folder.'
        }
        $root = Join-Path $base 'PowerShellAutomation'
    }
    return [System.IO.Path]::GetFullPath($root)
}

function Get-PSADefaultLanguage {
    [CmdletBinding()]
    param()

    if ([System.Globalization.CultureInfo]::CurrentUICulture.TwoLetterISOLanguageName -eq 'pt') {
        return 'pt-BR'
    }
    return 'en-US'
}

function New-PSADefaultSettings {
    [CmdletBinding()]
    param()

    return [PSCustomObject]@{
        Language         = Get-PSADefaultLanguage
        ADDomain         = ''
        DomainController = ''
        UPNDomain        = ''
    }
}

function Test-PSAHostName {
    [CmdletBinding()]
    param([AllowEmptyString()][string]$Name)

    if ([string]::IsNullOrEmpty($Name)) { return $true }
    if ($Name.Length -gt 253) { return $false }
    foreach ($label in $Name.TrimEnd('.').Split('.')) {
        if ($label.Length -lt 1 -or $label.Length -gt 63 -or
            $label -notmatch '^[A-Za-z0-9](?:[A-Za-z0-9-]*[A-Za-z0-9])?$') {
            return $false
        }
    }
    return $true
}

function Assert-PSASettings {
    [CmdletBinding()]
    param([Parameter(Mandatory)][PSCustomObject]$Settings)

    if ($Settings.Language -notin $script:SupportedLanguages) {
        throw "Unsupported language '$($Settings.Language)'. Use: $($script:SupportedLanguages -join ', ')."
    }
    if ($Settings.ADDomain -and $Settings.ADDomain -notmatch '^[A-Za-z0-9][A-Za-z0-9.-]{0,254}$') {
        throw 'ADDomain is invalid.'
    }
    foreach ($name in 'DomainController', 'UPNDomain') {
        if (-not (Test-PSAHostName -Name $Settings.$name)) {
            throw "$name is not a valid DNS name."
        }
    }
}

function Get-PSASettings {
    [CmdletBinding()]
    param()

    $settings = New-PSADefaultSettings
    $path = Join-Path (Get-PSADataRoot) 'settings.json'
    if (-not (Test-Path -LiteralPath $path -PathType Leaf)) {
        return $settings
    }

    try {
        $stored = Get-Content -LiteralPath $path -Raw -Encoding utf8 | ConvertFrom-Json -ErrorAction Stop
    }
    catch {
        Write-Warning "settings.json is invalid and was ignored: $($_.Exception.Message)"
        return $settings
    }

    foreach ($property in $settings.PSObject.Properties.Name) {
        if ($stored.PSObject.Properties.Name -contains $property -and $null -ne $stored.$property) {
            $settings.$property = [string]$stored.$property
        }
    }

    try {
        Assert-PSASettings -Settings $settings
    }
    catch {
        Write-Warning "settings.json was ignored: $($_.Exception.Message)"
        return New-PSADefaultSettings
    }
    return $settings
}

function Save-PSASettings {
    [CmdletBinding(SupportsShouldProcess)]
    param([Parameter(Mandatory)][PSCustomObject]$Settings)

    Assert-PSASettings -Settings $Settings

    $root = Get-PSADataRoot
    $path = Join-Path $root 'settings.json'
    if ($PSCmdlet.ShouldProcess($path, 'Save settings')) {
        $null = New-Item -ItemType Directory -Path $root -Force
        $clean = [ordered]@{}
        foreach ($property in (New-PSADefaultSettings).PSObject.Properties.Name) {
            $clean[$property] = [string]$Settings.$property
        }
        $temp = "$path.tmp"
        [System.IO.File]::WriteAllText($temp, ($clean | ConvertTo-Json), [System.Text.UTF8Encoding]::new($false))
        Move-Item -LiteralPath $temp -Destination $path -Force
    }
}

Export-ModuleMember -Function @(
    'Get-PSAProductVersion',
    'Get-PSAProductInfo',
    'ConvertTo-PSADisplayText',
    'Get-PSASupportedLanguage',
    'Get-PSADataRoot',
    'Get-PSASettings',
    'Save-PSASettings',
    'Test-PSAHostName'
)
