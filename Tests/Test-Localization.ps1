#Requires -Version 7.0

<#
.SYNOPSIS
    Tests for Core/Localization: catalog shape, full coverage of UI text, and translation behavior.

.DESCRIPTION
    Coverage: every literal passed to Write-Host / Read-Host / Write-V2Header in the product
    must have a catalog entry, so the product never shows untranslated text in either language.
    Runs without touching AD, Entra ID, GPO or the user's settings.
#>

$ErrorActionPreference = 'Stop'
$repoRoot = Split-Path -Parent $PSScriptRoot
$script:Passed = 0
$script:Failed = 0

function Assert-Test {
    param([string]$Name, [scriptblock]$Test)
    try {
        $ok = & $Test
        if ($ok -eq $false) { throw 'assertion returned false' }
        Write-Output "[PASS] $Name"
        $script:Passed++
    }
    catch {
        Write-Output "[FAIL] $Name :: $($_.Exception.Message)"
        $script:Failed++
    }
}

Import-Module (Join-Path $repoRoot 'Core/Localization/Localization.psm1') -Force

# ---------------------------------------------------------------- catalog shape
$catalog = Get-PSALocalizationCatalog

Assert-Test 'Catalog loads and has entries' { $catalog.Count -gt 300 }

Assert-Test 'Every entry is a (pt-BR, en-US) pair of non-empty text' {
    @($catalog | Where-Object { $_.Count -ne 2 -or [string]::IsNullOrWhiteSpace($_[0]) -or [string]::IsNullOrWhiteSpace($_[1]) }).Count -eq 0
}

Assert-Test 'Placeholders match between languages' {
    $bad = @($catalog | Where-Object {
        $pt = @([regex]::Matches($_[0], '\{\d+\}') | ForEach-Object Value | Sort-Object)
        $en = @([regex]::Matches($_[1], '\{\d+\}') | ForEach-Object Value | Sort-Object)
        ($pt -join ',') -ne ($en -join ',')
    })
    if ($bad.Count) { throw "Mismatched: $($bad | ForEach-Object { $_[0] } | Select-Object -First 3)" }
    $true
}

Assert-Test 'No pt-BR text maps to two different en-US texts' {
    $dupes = @($catalog | Group-Object { $_[0].Trim() } | Where-Object {
        @($_.Group | ForEach-Object { $_[1].Trim() } | Sort-Object -Unique).Count -gt 1
    })
    if ($dupes.Count) { throw "Duplicated keys: $($dupes.Name -join ' | ')" }
    $true
}

# ---------------------------------------------------------------- coverage
function Get-ProductUiText {
    param([string]$Root)

    $commands = 'Write-Host', 'Read-Host', 'Write-V2Header', 'Show-V2DevelopmentMessage', 'Write-V2MenuItem', 'Get-V2Text'
    $files = Get-ChildItem $Root -Recurse -File -Include *.ps1, *.psm1 | Where-Object {
        $_.Name -notlike 'Test-*' -and
        # Installer and uninstaller run before the catalog is loaded and print both languages side by side.
        $_.Name -notin 'Install.ps1', 'Uninstall.ps1' -and
        $_.FullName -notmatch '[\\/](Validation|Tests|11-Interface-GUI|09-Interface|\.git|dist)[\\/]'
    }
    foreach ($file in $files) {
        $ast = [System.Management.Automation.Language.Parser]::ParseFile($file.FullName, [ref]$null, [ref]$null)
        $calls = $ast.FindAll({
            param($n)
            $n -is [System.Management.Automation.Language.CommandAst] -and $n.GetCommandName() -in $commands
        }, $true)
        foreach ($call in $calls) {
            foreach ($element in ($call.CommandElements | Select-Object -Skip 1)) {
                $text = $null
                if ($element -is [System.Management.Automation.Language.StringConstantExpressionAst] -and
                    $element.StringConstantType -ne 'BareWord') {
                    $text = $element.Value
                }
                elseif ($element -is [System.Management.Automation.Language.ExpandableStringExpressionAst]) {
                    $raw = $element.Extent.Text.Substring(1, $element.Extent.Text.Length - 2)
                    $offset = $element.Extent.StartOffset + 1
                    $builder = [System.Text.StringBuilder]::new()
                    $position = $offset
                    $index = 0
                    foreach ($nested in $element.NestedExpressions) {
                        [void]$builder.Append($raw.Substring($position - $offset, $nested.Extent.StartOffset - $position))
                        [void]$builder.Append("{$index}")
                        $index++
                        $position = $nested.Extent.EndOffset
                    }
                    [void]$builder.Append($raw.Substring($position - $offset))
                    $text = $builder.ToString().Replace('`"', '"').Replace('`$', '$')
                }
                if ($text -and $text -match '[A-Za-zÀ-ú]{2}' -and $text.Trim() -notmatch '^\{\d+\}$') {
                    [PSCustomObject]@{ Text = $text.Trim(); File = $file.Name; Line = $element.Extent.StartLineNumber }
                }
            }
        }
    }
}

$uiText = @(Get-ProductUiText -Root $repoRoot)
$known = [System.Collections.Generic.HashSet[string]]::new([StringComparer]::Ordinal)
foreach ($entry in $catalog) { [void]$known.Add($entry[0].Trim()); [void]$known.Add($entry[1].Trim()) }

# Texts that are identical in both languages and carry no words to translate.
$languageNeutral = @('v{0}', 'English (en-US)')

Assert-Test "Every UI text in the product is in the catalog ($($uiText.Count) found)" {
    $missing = @($uiText | Where-Object { -not $known.Contains($_.Text) -and $_.Text -notin $languageNeutral } |
        Sort-Object Text -Unique)
    if ($missing.Count) {
        $list = ($missing | Select-Object -First 15 | ForEach-Object { "$($_.File):$($_.Line) '$($_.Text)'" }) -join "`n  "
        throw "$($missing.Count) text(s) without translation:`n  $list"
    }
    $true
}

# ---------------------------------------------------------------- behavior
Assert-Test 'en-US translates Portuguese text, keeping indentation' {
    Initialize-PSALocalization -Language en-US
    (ConvertTo-PSALocalizedText -Text '  Selecione uma opção') -ceq '  Select an option'
}

Assert-Test 'en-US translates text with values in the middle' {
    Initialize-PSALocalization -Language en-US
    (ConvertTo-PSALocalizedText -Text "Membros do grupo 'GG-TI':") -ceq "Members of group 'GG-TI':"
}

Assert-Test 'pt-BR translates text written in English in the source' {
    Initialize-PSALocalization -Language pt-BR
    (ConvertTo-PSALocalizedText -Text 'Confirm provisioning? [Y/N]') -ceq 'Confirmar provisionamento? [S/N]'
}

Assert-Test 'Unknown text is shown unchanged' {
    Initialize-PSALocalization -Language en-US
    (ConvertTo-PSALocalizedText -Text 'GG-TI-Financeiro') -ceq 'GG-TI-Financeiro'
}

Assert-Test 'Y answers an [S/N] prompt in English; S answers a [Y/N] prompt in Portuguese' {
    ((ConvertTo-PSAYesNoAnswer -SourcePrompt 'Confirma a execução? [S/N]' -Answer 'y') -ceq 'S') -and
    ((ConvertTo-PSAYesNoAnswer -SourcePrompt 'Confirm provisioning? [Y/N]' -Answer 'S') -ceq 'Y') -and
    ((ConvertTo-PSAYesNoAnswer -SourcePrompt 'Confirma a execução? [S/N]' -Answer 'talvez') -ceq 'talvez')
}

Assert-Test 'Authorization phrases are never translated (operators type them exactly)' {
    Initialize-PSALocalization -Language en-US
    $text = ConvertTo-PSALocalizedText -Text 'Para autorizar esta leitura AD, digite CONSULTAR REAL'
    $text -clike '*CONSULTAR REAL*'
}

Assert-Test 'Enable/Disable wraps and restores Write-Host and Read-Host' {
    Enable-PSALocalization -Language en-US
    $wrapped = (Get-Command Write-Host).CommandType -eq 'Function' -and (Get-Command Read-Host).CommandType -eq 'Function'
    Disable-PSALocalization
    $restored = (Get-Command Write-Host).CommandType -eq 'Cmdlet' -and (Get-Command Read-Host).CommandType -eq 'Cmdlet'
    $wrapped -and $restored
}

Write-Output ''
Write-Output "Localization tests: $script:Passed passed; $script:Failed failed."
if ($script:Failed -gt 0) { exit 1 }
exit 0
