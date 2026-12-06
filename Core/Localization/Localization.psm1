#Requires -Version 7.0

<#
.SYNOPSIS
    Display-time translation (pt-BR <-> en-US) for PowerShell Automation.

.DESCRIPTION
    The product's scripts write their messages in one language. When localization is enabled,
    Write-Host and Read-Host are wrapped for the session so every message is shown in the chosen
    language using the catalog in Strings.psd1. Values inside messages ({0}, {1}...) are kept.

    Yes/No answers are normalized too: a prompt written as [S/N] accepts Y in English, and a
    prompt written as [Y/N] accepts S in Portuguese.

    Text that is not in the catalog is shown unchanged.
#>

Set-StrictMode -Version Latest

$script:Language = $null
$script:Exact = $null
$script:Patterns = $null
$script:CatalogPath = Join-Path $PSScriptRoot 'Strings.psd1'

function Get-PSALocalizationCatalog {
    [CmdletBinding()]
    param()

    $data = Import-PowerShellDataFile -LiteralPath $script:CatalogPath
    foreach ($entry in $data.Entries) {
        if ($entry.Count -ne 2) {
            throw 'Every catalog entry must be a (pt-BR, en-US) pair.'
        }
    }
    return $data.Entries
}

function New-PSALocalizationPattern {
    param([string]$Template)

    $escaped = [regex]::Escape($Template)
    $placeholders = [regex]::Matches($Template, '\{(\d+)\}')
    foreach ($placeholder in $placeholders) {
        $index = $placeholder.Groups[1].Value
        $escaped = $escaped.Replace('\{' + $index + '}', "(?<p$index>.*?)")
    }
    return [regex]::new("^$escaped`$", [System.Text.RegularExpressions.RegexOptions]::Singleline)
}

function Initialize-PSALocalization {
    [CmdletBinding()]
    param([Parameter(Mandatory)][ValidateSet('pt-BR', 'en-US')][string]$Language)

    $exact = [System.Collections.Generic.Dictionary[string, string]]::new([StringComparer]::Ordinal)
    $patterns = [System.Collections.Generic.List[object]]::new()

    foreach ($entry in Get-PSALocalizationCatalog) {
        $pt = $entry[0].Trim()
        $en = $entry[1].Trim()
        $target = if ($Language -eq 'en-US') { $en } else { $pt }

        foreach ($source in @($pt, $en)) {
            if ($source -ceq $target) { continue }
            if ($source -match '\{\d+\}') {
                $patterns.Add([PSCustomObject]@{
                    Regex      = New-PSALocalizationPattern -Template $source
                    Template   = $target
                    LiteralLen = ($source -replace '\{\d+\}', '').Length
                })
            }
            elseif (-not $exact.ContainsKey($source)) {
                $exact[$source] = $target
            }
        }
    }

    $script:Exact = $exact
    $script:Patterns = @($patterns | Sort-Object LiteralLen -Descending)
    $script:Language = $Language
}

function Get-PSALanguage {
    [CmdletBinding()]
    param()
    return $script:Language
}

function ConvertTo-PSALocalizedText {
    [CmdletBinding()]
    param([AllowNull()][AllowEmptyString()][string]$Text)

    if ([string]::IsNullOrWhiteSpace($Text) -or $null -eq $script:Exact) {
        return $Text
    }

    $match = [regex]::Match($Text, '^(\s*)(.*?)(\s*)$', [System.Text.RegularExpressions.RegexOptions]::Singleline)
    $leading = $match.Groups[1].Value
    $core = $match.Groups[2].Value
    $trailing = $match.Groups[3].Value

    $translated = $null
    if ($script:Exact.TryGetValue($core, [ref]$translated)) {
        return $leading + $translated + $trailing
    }

    foreach ($pattern in $script:Patterns) {
        $m = $pattern.Regex.Match($core)
        if ($m.Success) {
            $result = $pattern.Template
            foreach ($group in $m.Groups) {
                if ($group.Name -match '^p(\d+)$') {
                    $result = $result.Replace('{' + $Matches[1] + '}', $group.Value)
                }
            }
            return $leading + $result + $trailing
        }
    }

    return $Text
}

function ConvertTo-PSAYesNoAnswer {
    [CmdletBinding()]
    param([AllowNull()][string]$SourcePrompt, [AllowNull()][string]$Answer)

    if ($null -eq $Answer -or [string]::IsNullOrWhiteSpace($SourcePrompt)) { return $Answer }
    $value = $Answer.Trim()

    if ($SourcePrompt -match '[\[(]S/N[\])]') {
        if ($value -match '^(?i)y(es)?$') { return 'S' }
        if ($value -match '^(?i)no?$') { return 'N' }
    }
    elseif ($SourcePrompt -match '[\[(]Y/N[\])]') {
        if ($value -match '^(?i)s(im)?$') { return 'Y' }
        if ($value -match '^(?i)n(ão|ao)?$') { return 'N' }
    }
    return $Answer
}

function Enable-PSALocalization {
    <#
    .SYNOPSIS
        Wraps Write-Host and Read-Host for this session so all product text uses $Language.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory)][ValidateSet('pt-BR', 'en-US')][string]$Language)

    Initialize-PSALocalization -Language $Language

    $writeHost = {
        [CmdletBinding()]
        param(
            [Parameter(Position = 0, ValueFromRemainingArguments)]
            [object[]]$Object,
            [switch]$NoNewline,
            [object]$Separator,
            [System.ConsoleColor]$ForegroundColor,
            [System.ConsoleColor]$BackgroundColor
        )

        if ($PSBoundParameters.ContainsKey('Object')) {
            $PSBoundParameters['Object'] = @($Object | ForEach-Object {
                if ($_ -is [string]) { ConvertTo-PSALocalizedText -Text $_ } else { $_ }
            })
            if ($PSBoundParameters['Object'].Count -eq 1) {
                $PSBoundParameters['Object'] = $PSBoundParameters['Object'][0]
            }
        }
        Microsoft.PowerShell.Utility\Write-Host @PSBoundParameters
    }

    $readHost = {
        [CmdletBinding()]
        param(
            [Parameter(Position = 0, ValueFromRemainingArguments)]
            [object[]]$Prompt,
            [switch]$AsSecureString,
            [switch]$MaskInput
        )

        $sourcePrompt = if ($PSBoundParameters.ContainsKey('Prompt')) { ($Prompt -join ' ') } else { $null }
        if ($null -ne $sourcePrompt) {
            $PSBoundParameters['Prompt'] = ConvertTo-PSALocalizedText -Text $sourcePrompt
        }
        $answer = Microsoft.PowerShell.Utility\Read-Host @PSBoundParameters
        if ($AsSecureString -or $MaskInput) { return $answer }
        return (ConvertTo-PSAYesNoAnswer -SourcePrompt $sourcePrompt -Answer $answer)
    }

    Set-Item -Path Function:\global:Write-Host -Value $writeHost -Force
    Set-Item -Path Function:\global:Read-Host -Value $readHost -Force
}

function Disable-PSALocalization {
    [CmdletBinding()]
    param()

    foreach ($name in 'Write-Host', 'Read-Host') {
        if (Test-Path -LiteralPath "Function:\$name") {
            $command = Get-Item -LiteralPath "Function:\$name"
            if ($command.ScriptBlock.Module -and $command.ScriptBlock.Module.Name -eq 'Localization') {
                Remove-Item -LiteralPath "Function:\$name" -Force
            }
        }
    }
    $script:Exact = $null
    $script:Patterns = $null
    $script:Language = $null
}

Export-ModuleMember -Function @(
    'Initialize-PSALocalization',
    'ConvertTo-PSALocalizedText',
    'ConvertTo-PSAYesNoAnswer',
    'Enable-PSALocalization',
    'Disable-PSALocalization',
    'Get-PSALanguage',
    'Get-PSALocalizationCatalog'
)
