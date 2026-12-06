#Requires -Version 7.0

<#
.SYNOPSIS
    Tests for Core/Audit/Audit-Log.psm1 and Core/Settings/Settings.psm1.

.DESCRIPTION
    Uses a fresh temporary data folder (PSA_DATA_ROOT) so the operator's real settings and
    audit log are never read or changed. The folder is removed at the end.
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

$tempRoot = Join-Path ([System.IO.Path]::GetTempPath()) ("PSA-AuditSettingsTest-" + [guid]::NewGuid().ToString('N'))
$previousDataRoot = $env:PSA_DATA_ROOT
$env:PSA_DATA_ROOT = $tempRoot

try {
    Import-Module (Join-Path $repoRoot 'Core/Settings/Settings.psm1') -Force
    Import-Module (Join-Path $repoRoot 'Core/Audit/Audit-Log.psm1') -Force

    # ------------------------------------------------------------ settings
    Assert-Test 'Data root follows PSA_DATA_ROOT' {
        (Get-PSADataRoot) -eq [System.IO.Path]::GetFullPath($tempRoot)
    }

    Assert-Test 'Defaults are returned when no settings file exists' {
        $s = Get-PSASettings
        $s.Language -in (Get-PSASupportedLanguage) -and $s.ADDomain -eq '' -and $s.DomainController -eq ''
    }

    Assert-Test 'Settings are saved and read back' {
        $s = Get-PSASettings
        $s.Language = 'en-US'; $s.ADDomain = 'CONTOSO'; $s.DomainController = 'dc01.contoso.local'; $s.UPNDomain = 'contoso.com'
        Save-PSASettings -Settings $s
        $r = Get-PSASettings
        $r.Language -eq 'en-US' -and $r.ADDomain -eq 'CONTOSO' -and $r.DomainController -eq 'dc01.contoso.local' -and $r.UPNDomain -eq 'contoso.com'
    }

    Assert-Test 'Unsupported language is rejected on save' {
        $s = Get-PSASettings; $s.Language = 'fr-FR'
        try { Save-PSASettings -Settings $s; $false } catch { $_.Exception.Message -match 'Unsupported language' }
    }

    Assert-Test 'Invalid DomainController is rejected on save' {
        $s = Get-PSASettings; $s.DomainController = 'dc01;rm -rf'
        try { Save-PSASettings -Settings $s; $false } catch { $_.Exception.Message -match 'DomainController' }
    }

    Assert-Test 'A corrupted settings file falls back to defaults with a warning' {
        Set-Content -LiteralPath (Join-Path $tempRoot 'settings.json') -Value '{ not json' -Encoding utf8
        $s = Get-PSASettings -WarningAction SilentlyContinue
        $s.ADDomain -eq ''
    }

    Assert-Test 'Unknown keys in settings.json are not loaded' {
        Set-Content -LiteralPath (Join-Path $tempRoot 'settings.json') -Value '{"Language":"pt-BR","Password":"x"}' -Encoding utf8
        $s = Get-PSASettings
        $s.PSObject.Properties.Name -notcontains 'Password'
    }

    Assert-Test 'Product version is 1.0.0' { (Get-PSAProductVersion) -eq '1.0.0' }

    # ------------------------------------------------------------ audit log
    Assert-Test 'An audit event is appended as one JSON line' {
        $ok = Write-PSAAuditEvent -Module 'Groups' -Action 'AddMember' -Target 'GG-TI/maria' -Mode Simulation -Result Success -Details 'Changed=False'
        $files = @(Get-ChildItem -LiteralPath (Get-PSAAuditLogDirectory) -Filter 'audit-*.jsonl')
        $lines = @(Get-Content -LiteralPath $files[0].FullName)
        $ok -and $files.Count -eq 1 -and $lines.Count -eq 1
    }

    Assert-Test 'Audit record has operator, computer, mode, result and UTC timestamp' {
        $e = @(Get-PSAAuditEvent -Last 1)[0]
        $e.Operator -and $e.Computer -eq [Environment]::MachineName -and $e.Mode -eq 'Simulation' -and
            $e.Result -eq 'Success' -and $e.Target -eq 'GG-TI/maria' -and ($e.Timestamp -is [datetime]) -and $e.Timestamp.Kind -eq [DateTimeKind]::Utc
    }

    Assert-Test 'Text that looks like a secret is refused and not written' {
        $before = @(Get-PSAAuditEvent -Last 100).Count
        $ok = Write-PSAAuditEvent -Module 'Accounts' -Action 'Test' -Result Info -Details 'password: Abc123!' -WarningAction SilentlyContinue
        $after = @(Get-PSAAuditEvent -Last 100).Count
        (-not $ok) -and $before -eq $after
    }

    Assert-Test 'Invalid mode or result is rejected' {
        $badMode = try { Write-PSAAuditEvent -Module 'X' -Action 'Y' -Mode 'Whatever' -Result Success; $false } catch { $true }
        $badResult = try { Write-PSAAuditEvent -Module 'X' -Action 'Y' -Result 'Maybe'; $false } catch { $true }
        $badMode -and $badResult
    }

    Assert-Test 'Control characters cannot forge extra log lines' {
        $null = Write-PSAAuditEvent -Module 'Groups' -Action "Add`n{`"fake`":1}" -Result Info
        $file = @(Get-ChildItem -LiteralPath (Get-PSAAuditLogDirectory) -Filter 'audit-*.jsonl')[0]
        @(Get-Content -LiteralPath $file.FullName | ForEach-Object { $_ | ConvertFrom-Json }).Count -eq 2
    }

    Assert-Test 'Get-PSAAuditEvent returns newest records last and honors -Last' {
        1..5 | ForEach-Object { $null = Write-PSAAuditEvent -Module 'Loop' -Action "A$_" -Result Info }
        $last = @(Get-PSAAuditEvent -Last 3)
        $last.Count -eq 3 -and $last[2].Action -eq 'A5' -and $last[0].Action -eq 'A3'
    }

    # ------------------------------------------------------------ V2 integration helpers
    Import-Module (Join-Path $repoRoot '10-Interface-V2/Interface-V2-Functions.psm1') -Force -DisableNameChecking

    Assert-Test 'V2 audit results are mapped to the log vocabulary' {
        (ConvertTo-V2AuditResult 'Success') -eq 'Success' -and (ConvertTo-V2AuditResult 'Simulated') -eq 'Success' -and
            (ConvertTo-V2AuditResult 'Cancelled') -eq 'Cancelled' -and (ConvertTo-V2AuditResult 'Failed') -eq 'Failure' -and
            (ConvertTo-V2AuditResult $null) -eq 'Info'
    }

    Assert-Test 'V2 reads AD defaults from settings (no hard-coded customer domain)' {
        $s = Get-PSASettings; $s.ADDomain = 'FABRIKAM'; $s.DomainController = 'dc02.fabrikam.local'; $s.UPNDomain = 'fabrikam.com'
        Save-PSASettings -Settings $s
        $v = Get-V2ProductSettings
        $g = Get-V2GroupConfiguration
        $v.ADDomain -eq 'FABRIKAM' -and $g.ActiveDirectory.DomainController -eq 'dc02.fabrikam.local'
    }

    Assert-Test 'V2 Write-V2Audit writes through to the product log' {
        Write-V2Audit -Module 'Policies' -Action 'ListGPOs' -Mode Simulation -Result Success
        (@(Get-PSAAuditEvent -Last 1)[0]).Action -eq 'ListGPOs'
    }

    Assert-Test 'No customer-specific domain is hard-coded in the product' {
        $hits = @(Get-ChildItem -LiteralPath $repoRoot -Recurse -File -Include *.ps1, *.psm1 |
            Where-Object { $_.FullName -notmatch '[\\/](Tests|Validation|\.git)[\\/]' -and $_.Name -notlike 'Test-*' } |
            Select-String -Pattern 'BRSPO' -SimpleMatch)
        if ($hits.Count) { throw ($hits | Select-Object -First 3 | ForEach-Object { "$($_.Filename):$($_.LineNumber)" }) -join ', ' }
        $true
    }
}
finally {
    $env:PSA_DATA_ROOT = $previousDataRoot
    if ($tempRoot.StartsWith([System.IO.Path]::GetTempPath()) -and (Test-Path -LiteralPath $tempRoot)) {
        Remove-Item -LiteralPath $tempRoot -Recurse -Force
    }
}

Write-Output ''
Write-Output "Audit log and settings tests: $script:Passed passed; $script:Failed failed."
if ($script:Failed -gt 0) { exit 1 }
exit 0
