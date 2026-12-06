#Requires -Version 7.0

<#
.SYNOPSIS
    Accounts, Reports and Settings menus of PowerShell Automation.

.DESCRIPTION
    Kept apart from Interface-V2-Functions.psm1 on purpose: these menus launch modules 01-08,
    whose public API uses -AllowRealOperation, while the User/Group menus must only use
    -AllowRealRead / -AllowRealWrite (enforced by Test-Interface-V2.ps1).
    Requires Interface-V2-Functions.psm1 to be imported first (shared header, pause,
    authorization and audit helpers).
#>

# ============================================================
# ACCOUNTS / REPORTS / SETTINGS
# ============================================================
# These menus launch the standalone modules 01-08 through the launcher functions in
# 09-Interface/Interface-Functions.psm1, which is imported only when one of them is used.

function Import-V2ModuleLauncher {
    [CmdletBinding()]
    param()

    $launcherPath = Join-Path $PSScriptRoot "..\09-Interface\Interface-Functions.psm1"
    if (-not (Test-Path -LiteralPath $launcherPath)) {
        throw "Interface-Functions.psm1 não encontrado: $launcherPath"
    }
    Import-Module $launcherPath -Force -ErrorAction Stop -Global
}

function Invoke-V2ModuleStep {
    <#
    .SYNOPSIS
        Runs one module launcher, writes its audit records and waits for ENTER.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)][string]$Module,
        [Parameter(Mandatory)][string]$Action,
        [Parameter(Mandatory)][ValidateSet('Simulation', 'Real', 'NotApplicable')][string]$Mode,
        [Parameter(Mandatory)][scriptblock]$Step
    )

    Write-V2Audit -Module $Module -Action $Action -Mode $Mode -Result Started
    try {
        & $Step
        Write-V2Audit -Module $Module -Action $Action -Mode $Mode -Result Success
    }
    catch {
        Write-Host ""
        Write-Host "Falha na operação: $($_.Exception.Message)" -ForegroundColor Red
        Write-V2Audit -Module $Module -Action $Action -Mode $Mode -Result Failure -Details $_.Exception.Message
    }
    Pause-V2
}

function Start-V2AccountsMenu {
    [CmdletBinding()]
    param()

    do {
        Write-V2Header `
            -Title "CONTAS" `
            -Subtitle "Criação de contas e senhas iniciais"

        Write-Host "  1. Gerar senha inicial segura" -ForegroundColor White
        Write-Host "  2. Criar usuário no Active Directory" -ForegroundColor White
        Write-Host "  3. Criar usuário no Microsoft Entra ID" -ForegroundColor White
        Write-Host ""
        Write-Host "  0. Voltar" -ForegroundColor Red
        Write-Host ""

        $option = Read-Host "  Selecione uma opção"

        switch ($option) {
            "1" {
                Import-V2ModuleLauncher
                # The password is shown on screen only; it is never written to the audit log.
                Invoke-V2ModuleStep -Module 'Accounts' -Action 'GeneratePassword' -Mode NotApplicable -Step {
                    Start-PasswordGenerator
                }
            }
            "2" {
                Import-V2ModuleLauncher
                $allowReal = Request-V2OneTimeAuthorization -Kind Write -Target 'Active Directory'
                if (-not $allowReal) {
                    Write-Host "Sem autorização: o provisionamento roda somente em simulação." -ForegroundColor Yellow
                }
                $mode = if ($allowReal) { 'Real' } else { 'Simulation' }
                Invoke-V2ModuleStep -Module 'Accounts' -Action 'ProvisionADUser' -Mode $mode -Step {
                    Start-ADUserProvisioning -AllowRealOperation:$allowReal
                }.GetNewClosure()
            }
            "3" {
                Import-V2ModuleLauncher
                $allowRead = Request-V2OneTimeAuthorization -Kind Read -Target 'Microsoft Graph'
                if (-not $allowRead) {
                    Write-Host "Sem autorização: o provisionamento roda somente em simulação." -ForegroundColor Yellow
                }
                $mode = if ($allowRead) { 'Real' } else { 'Simulation' }
                Invoke-V2ModuleStep -Module 'Accounts' -Action 'ProvisionEntraUser' -Mode $mode -Step {
                    Start-EntraUserProvisioning -AllowRealRead:$allowRead
                }.GetNewClosure()
            }
            "0" { }
            default {
                Write-Host ""
                Write-Host "  Opção inválida." -ForegroundColor Red
                Start-Sleep -Seconds 1
            }
        }
    } while ($option -ne "0")
}

function Show-V2AuditLog {
    [CmdletBinding()]
    param()

    Write-V2Header `
        -Title "REGISTRO DE AUDITORIA" `
        -Subtitle "Últimas 20 operações registradas"

    $readCommand = Microsoft.PowerShell.Core\Get-Command -Name 'Get-PSAAuditEvent' -CommandType Function -ErrorAction Ignore
    $directoryCommand = Microsoft.PowerShell.Core\Get-Command -Name 'Get-PSAAuditLogDirectory' -CommandType Function -ErrorAction Ignore
    if ($null -eq $readCommand) {
        Write-Host "  O registro de auditoria não está disponível nesta sessão." -ForegroundColor Yellow
        Pause-V2
        return
    }

    $events = @(& $readCommand -Last 20)
    if ($events.Count -eq 0) {
        Write-Host "  Nenhum registro encontrado." -ForegroundColor Yellow
    }
    else {
        $events |
            Select-Object @{ n = 'Timestamp'; e = { ([datetime]$_.Timestamp).ToLocalTime().ToString('yyyy-MM-dd HH:mm:ss') } },
                Operator, Module, Action, Target, Mode, Result |
            Format-Table -AutoSize | Out-Host
    }

    if ($null -ne $directoryCommand) {
        Write-Host "  Pasta dos registros: $(& $directoryCommand)" -ForegroundColor Gray
    }
    Pause-V2
}

function Start-V2ReportsMenu {
    [CmdletBinding()]
    param()

    do {
        Write-V2Header `
            -Title "RELATÓRIOS" `
            -Subtitle "Relatórios, inventário e auditoria"

        Write-Host "  1. Gerar relatório consolidado (Reporting)" -ForegroundColor White
        Write-Host "  2. Inventário deste computador" -ForegroundColor White
        Write-Host "  3. Ver registro de auditoria" -ForegroundColor White
        Write-Host ""
        Write-Host "  0. Voltar" -ForegroundColor Red
        Write-Host ""

        $option = Read-Host "  Selecione uma opção"

        switch ($option) {
            "1" {
                Import-V2ModuleLauncher
                $reportingParameters = @{
                    AllowRealRead = (Request-V2OneTimeAuthorization -Kind Read -Target 'Reporting')
                }
                if ($reportingParameters.AllowRealRead -and
                    (Request-V2OneTimeAuthorization -Kind Write -Target 'Reporting')) {
                    $root = (Read-Host "Informe a pasta local para salvar os relatórios").Trim()
                    if (-not [string]::IsNullOrWhiteSpace($root)) {
                        $reportingParameters.AllowRealOperation = $true
                        $reportingParameters.AllowedRoot = $root
                    }
                    else {
                        Write-Host "Exportação bloqueada: nenhuma pasta foi informada." -ForegroundColor Yellow
                    }
                }
                $mode = if ($reportingParameters.AllowRealRead) { 'Real' } else { 'Simulation' }
                Invoke-V2ModuleStep -Module 'Reports' -Action 'Reporting' -Mode $mode -Step {
                    Start-Reporting @reportingParameters
                }.GetNewClosure()
            }
            "2" {
                Import-V2ModuleLauncher
                $allowCollection = Request-V2OneTimeAuthorization -Kind Read -Target $env:COMPUTERNAME
                $allowExport = $false
                if ($allowCollection) {
                    $allowExport = Request-V2OneTimeAuthorization -Kind Write -Target 'Inventory export'
                }
                $mode = if ($allowCollection) { 'Real' } else { 'Simulation' }
                Invoke-V2ModuleStep -Module 'Reports' -Action 'ComputerInventory' -Mode $mode -Step {
                    Start-ComputerInventory -AllowRealCollection:$allowCollection -AllowRealOperation:$allowExport
                }.GetNewClosure()
            }
            "3" {
                Show-V2AuditLog
            }
            "0" { }
            default {
                Write-Host ""
                Write-Host "  Opção inválida." -ForegroundColor Red
                Start-Sleep -Seconds 1
            }
        }
    } while ($option -ne "0")
}

function Start-V2SettingsMenu {
    [CmdletBinding()]
    param()

    $saveCommand = Microsoft.PowerShell.Core\Get-Command -Name 'Save-PSASettings' -CommandType Function -ErrorAction Ignore

    do {
        $settings = Get-V2ProductSettings

        Write-V2Header `
            -Title "CONFIGURAÇÕES" `
            -Subtitle "Idioma, padrões do Active Directory e validação"

        Write-Host "  Idioma atual           : $($settings.Language)" -ForegroundColor Gray
        Write-Host "  Domínio AD (NetBIOS)   : $($settings.ADDomain)" -ForegroundColor Gray
        Write-Host "  DomainController padrão: $($settings.DomainController)" -ForegroundColor Gray
        Write-Host "  Domínio do UPN         : $($settings.UPNDomain)" -ForegroundColor Gray
        Write-Host ""
        Write-Host "  1. Idioma / Language" -ForegroundColor White
        Write-Host "  2. Padrões do Active Directory" -ForegroundColor White
        Write-Host "  3. Validar arquivo de configuração" -ForegroundColor White
        Write-Host "  4. Mostrar pastas do produto" -ForegroundColor White
        Write-Host ""
        Write-Host "  0. Voltar" -ForegroundColor Red
        Write-Host ""

        $option = Read-Host "  Selecione uma opção"

        switch ($option) {
            "1" {
                if ($null -eq $saveCommand) {
                    Write-Host "  As configurações não estão disponíveis nesta sessão." -ForegroundColor Yellow
                    Pause-V2
                    break
                }
                Write-Host ""
                Write-Host "  1. Português (pt-BR)" -ForegroundColor White
                Write-Host "  2. English (en-US)" -ForegroundColor White
                $choice = Read-Host "  Selecione uma opção"
                $language = switch ($choice) { "1" { 'pt-BR' } "2" { 'en-US' } default { $null } }
                if ($null -eq $language) {
                    Write-Host "  Opção inválida." -ForegroundColor Red
                    Pause-V2
                    break
                }
                $settings.Language = $language
                & $saveCommand -Settings $settings
                $enableCommand = Microsoft.PowerShell.Core\Get-Command -Name 'Enable-PSALocalization' -CommandType Function -ErrorAction Ignore
                if ($null -ne $enableCommand) {
                    & $enableCommand -Language $language
                }
                Write-V2Audit -Module 'Settings' -Action 'SetLanguage' -Target $language -Result Success
                Write-Host "  Configuração salva." -ForegroundColor Green
                Pause-V2
            }
            "2" {
                if ($null -eq $saveCommand) {
                    Write-Host "  As configurações não estão disponíveis nesta sessão." -ForegroundColor Yellow
                    Pause-V2
                    break
                }
                Write-Host ""
                Write-Host "  ENTER mantém o valor atual." -ForegroundColor Gray
                $adDomain = (Read-Host "  Domínio AD (NetBIOS, ex.: EMPRESA)").Trim()
                $domainController = (Read-Host "  DomainController padrão (ex.: dc01.empresa.local)").Trim()
                $upnDomain = (Read-Host "  Domínio do UPN (ex.: empresa.com.br)").Trim()
                if ($adDomain) { $settings.ADDomain = $adDomain.ToUpperInvariant() }
                if ($domainController) { $settings.DomainController = $domainController }
                if ($upnDomain) { $settings.UPNDomain = $upnDomain }
                try {
                    & $saveCommand -Settings $settings
                    Write-V2Audit -Module 'Settings' -Action 'SetADDefaults' -Target $settings.ADDomain -Result Success
                    Write-Host "  Configuração salva." -ForegroundColor Green
                }
                catch {
                    Write-Host "Falha na operação: $($_.Exception.Message)" -ForegroundColor Red
                }
                Pause-V2
            }
            "3" {
                Import-V2ModuleLauncher
                Invoke-V2ModuleStep -Module 'Settings' -Action 'ValidateConfiguration' -Mode NotApplicable -Step {
                    Start-Configuration
                }
            }
            "4" {
                $rootCommand = Microsoft.PowerShell.Core\Get-Command -Name 'Get-PSADataRoot' -CommandType Function -ErrorAction Ignore
                $installRoot = [System.IO.Path]::GetFullPath((Join-Path $PSScriptRoot '..'))
                Write-Host ""
                Write-Host "  Pasta de instalação : $installRoot" -ForegroundColor Gray
                if ($null -ne $rootCommand) {
                    $dataRoot = & $rootCommand
                    Write-Host "  Pasta de dados      : $dataRoot" -ForegroundColor Gray
                    Write-Host "  Registros (logs)    : $(Join-Path $dataRoot 'Logs')" -ForegroundColor Gray
                }
                Write-Host "  Arquivos de configuração (*.json) ficam na pasta de cada módulo." -ForegroundColor Gray
                Pause-V2
            }
            "0" { }
            default {
                Write-Host ""
                Write-Host "  Opção inválida." -ForegroundColor Red
                Start-Sleep -Seconds 1
            }
        }
    } while ($option -ne "0")
}

Export-ModuleMember -Function @(
    'Start-V2AccountsMenu',
    'Start-V2ReportsMenu',
    'Start-V2SettingsMenu',
    'Show-V2AuditLog'
)
