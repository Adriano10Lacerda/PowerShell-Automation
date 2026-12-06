#Requires -Version 7.0

<#
.SYNOPSIS
    Tests the product structure, the release package and the installer life cycle.

.DESCRIPTION
    Everything runs in fresh temporary folders (package output, install folder and data folder)
    that are removed at the end. No shortcut is created and the user's real data is not touched.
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

$pwshPath = (Get-Process -Id $PID).Path
$work = Join-Path ([System.IO.Path]::GetTempPath()) ("PSA-PackagingTest-" + [guid]::NewGuid().ToString('N'))
$distDir = Join-Path $work 'dist'
$installDir = Join-Path $work 'install'
$dataDir = Join-Path $work 'data'
$previousDataRoot = $env:PSA_DATA_ROOT
$env:PSA_DATA_ROOT = $dataDir

try {
    $null = New-Item -ItemType Directory -Path $work -Force

    # ------------------------------------------------------------ structure
    $productFiles = @(Get-ChildItem -LiteralPath $repoRoot -Recurse -File -Include *.ps1, *.psm1, *.psd1 |
        Where-Object { $_.FullName -notmatch '[\\/](\.git|dist|TestResults)[\\/]' })

    Assert-Test "All $($productFiles.Count) PowerShell files parse without errors" {
        $bad = foreach ($file in $productFiles) {
            $errors = $null
            $null = [System.Management.Automation.Language.Parser]::ParseFile($file.FullName, [ref]$null, [ref]$errors)
            if ($errors) { "$($file.Name): $($errors[0].Message)" }
        }
        if ($bad) { throw ($bad | Select-Object -First 3) -join '; ' }
        $true
    }

    Assert-Test 'No function is defined twice in the same product file' {
        # Test scripts redefine functions on purpose (stubs), so only product code is checked.
        $shipped = $productFiles | Where-Object {
            $_.Name -notlike 'Test-*' -and $_.FullName -notmatch '[\\/](Tests|Validation)[\\/]'
        }
        $bad = foreach ($file in $shipped) {
            $ast = [System.Management.Automation.Language.Parser]::ParseFile($file.FullName, [ref]$null, [ref]$null)
            $names = $ast.FindAll({ param($n) $n -is [System.Management.Automation.Language.FunctionDefinitionAst] }, $false) |
                ForEach-Object Name
            $names | Group-Object | Where-Object Count -gt 1 | ForEach-Object { "$($file.Name): $($_.Name)" }
        }
        if ($bad) { throw ($bad | Select-Object -First 3) -join '; ' }
        $true
    }

    Assert-Test 'Manifest is valid and its version matches the product version' {
        $manifest = Test-ModuleManifest -Path (Join-Path $repoRoot 'PowerShellAutomation.psd1') -ErrorAction Stop
        Import-Module (Join-Path $repoRoot 'Core/Settings/Settings.psm1') -Force
        $manifest.Version.ToString() -eq (Get-PSAProductVersion)
    }

    Assert-Test 'License is proprietary (EULA present, MIT grant removed)' {
        $license = Get-Content -LiteralPath (Join-Path $repoRoot 'LICENSE') -Raw
        (Test-Path -LiteralPath (Join-Path $repoRoot 'EULA.md')) -and
            $license -match 'All rights reserved' -and $license -notmatch 'Permission is hereby granted'
    }

    # ------------------------------------------------------------ release package
    $buildOutput = & $pwshPath -NoProfile -NonInteractive -File (Join-Path $repoRoot 'Tools/Build-Release.ps1') -OutputDirectory $distDir 2>&1
    $buildExit = $LASTEXITCODE
    $version = (Import-PowerShellDataFile -LiteralPath (Join-Path $repoRoot 'PowerShellAutomation.psd1')).ModuleVersion
    $staging = Join-Path $distDir "PowerShellAutomation-$version"
    $zip = "$staging.zip"

    Assert-Test 'Build-Release creates the zip and its SHA256 file' {
        if ($buildExit -ne 0) { throw ($buildOutput | Out-String) }
        $hashLine = Get-Content -LiteralPath "$zip.sha256" -Raw
        (Test-Path -LiteralPath $zip) -and $hashLine -match (Get-FileHash -LiteralPath $zip -Algorithm SHA256).Hash
    }

    $packaged = @(Get-ChildItem -LiteralPath $staging -Recurse -File | ForEach-Object {
        [System.IO.Path]::GetRelativePath($staging, $_.FullName).Replace('\', '/')
    })

    Assert-Test 'Package has no tests, harnesses, backups, local configs or internal docs' {
        $leaks = @($packaged | Where-Object {
            $_ -match '(^|/)Test-[^/]*\.ps1$' -or $_ -match '^(Tests|Validation|Tools|\.github|11-Interface-GUI)/' -or
            $_ -match '\.bak' -or ($_ -match '\.json$' -and $_ -notmatch '\.example\.json$') -or
            $_ -match '^docs/(?!cliente/)' -or $_ -match '(^|/)Reports/'
        })
        if ($leaks.Count) { throw "Unexpected: $($leaks | Select-Object -First 5)" }
        $true
    }

    Assert-Test 'Package has the product, installer, license and customer docs' {
        $needed = 'Install.ps1', 'Uninstall.ps1', 'Start-PowerShellAutomation.cmd', 'EULA.md', 'LICENSE',
            '10-Interface-V2/Interface-V2.ps1', '10-Interface-V2/Interface-V2-Menus.psm1',
            '09-Interface/Interface-Functions.psm1', 'Core/Audit/Audit-Log.psm1', 'Core/Localization/Strings.psd1'
        $missing = @($needed | Where-Object { $_ -notin $packaged })
        $docs = @($packaged | Where-Object { $_ -like 'docs/cliente/*' })
        if ($missing.Count) { throw "Missing: $($missing -join ', ')" }
        $docs.Count -gt 0
    }

    # ------------------------------------------------------------ install / update / uninstall
    $installScript = Join-Path $staging 'Install.ps1'

    Assert-Test 'Install without accepting the EULA is cancelled' {
        $output = 'NAO' | & $pwshPath -NoProfile -File $installScript -InstallPath $installDir -NoShortcut 2>&1
        $LASTEXITCODE -ne 0 -and -not (Test-Path -LiteralPath (Join-Path $installDir 'install-info.json'))
    }

    Assert-Test 'Install copies the product and creates configs from the examples' {
        $output = & $pwshPath -NoProfile -NonInteractive -File $installScript -InstallPath $installDir -AcceptEula -NoShortcut -LicensedTo "ACME Test Ltda" 2>&1
        if ($LASTEXITCODE -ne 0) { throw ($output | Out-String) }
        (Test-Path -LiteralPath (Join-Path $installDir 'install-info.json')) -and
            (Test-Path -LiteralPath (Join-Path $installDir '02-Configuration/config.json')) -and
            (Test-Path -LiteralPath (Join-Path $installDir '03-AD-User-Provisioning/AD-Configuration.json'))
    }

    Assert-Test 'Installed product starts, shows licensed name and simulation mode, and exits' {
        $output = "0`n" | & $pwshPath -NoProfile -File (Join-Path $installDir '10-Interface-V2/Interface-V2.ps1') -Language en-US 2>&1
        $text = $output | Out-String
        $LASTEXITCODE -eq 0 -and $text -match 'POWERSHELL AUTOMATION closed' -and
            $text -match 'Licensed to: ACME Test Ltda' -and $text -match 'SIMULATION' -and $text -match 'Users\s+Look up'
    }

    Assert-Test 'Update keeps the customer configuration files and the licensed name' {
        $config = Join-Path $installDir '02-Configuration/config.json'
        $custom = '{"Prefixo":"ACME","QuantidadeCaracteres":16,"FormatoData":"ddMM","CaracteresEspeciais":"!@#"}'
        Set-Content -LiteralPath $config -Value $custom -Encoding utf8
        $output = & $pwshPath -NoProfile -NonInteractive -File $installScript -InstallPath $installDir -AcceptEula -NoShortcut 2>&1
        if ($LASTEXITCODE -ne 0) { throw ($output | Out-String) }
        (Get-Content -LiteralPath $config -Raw).Trim() -eq $custom -and
            ((Get-Content -LiteralPath (Join-Path $installDir 'install-info.json') -Raw | ConvertFrom-Json).LicensedTo -eq 'ACME Test Ltda')
    }

    Assert-Test 'Installer writes an audit record' {
        $log = @(Get-ChildItem -LiteralPath (Join-Path $dataDir 'Logs') -Filter 'audit-*.jsonl')
        $log.Count -ge 1 -and ((Get-Content -LiteralPath $log[0].FullName -Raw) -match '"Module":"Installer"')
    }

    Assert-Test 'Uninstall refuses a folder that is not an installation' {
        $other = Join-Path $work 'not-an-install'
        $null = New-Item -ItemType Directory -Path $other -Force
        Set-Content -LiteralPath (Join-Path $other 'keep.txt') -Value 'x'
        $null = & $pwshPath -NoProfile -NonInteractive -File (Join-Path $staging 'Uninstall.ps1') -InstallPath $other -Confirm:$false 2>&1
        Test-Path -LiteralPath (Join-Path $other 'keep.txt')
    }

    Assert-Test 'Uninstall removes the installation and keeps the audit log' {
        $output = & $pwshPath -NoProfile -NonInteractive -File (Join-Path $installDir 'Uninstall.ps1') -InstallPath $installDir -Confirm:$false 2>&1
        if ($LASTEXITCODE -ne 0) { throw ($output | Out-String) }
        (-not (Test-Path -LiteralPath $installDir)) -and (Test-Path -LiteralPath (Join-Path $dataDir 'Logs'))
    }
}
finally {
    $env:PSA_DATA_ROOT = $previousDataRoot
    if ($work.StartsWith([System.IO.Path]::GetTempPath()) -and (Test-Path -LiteralPath $work)) {
        Remove-Item -LiteralPath $work -Recurse -Force
    }
}

Write-Output ''
Write-Output "Packaging tests: $script:Passed passed; $script:Failed failed."
if ($script:Failed -gt 0) { exit 1 }
exit 0
