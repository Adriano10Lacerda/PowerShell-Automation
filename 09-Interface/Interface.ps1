#Requires -Version 7.0

param([switch]$Demo)

if ($Demo) {
    # Script-local preference: an input/output error must stop before normal startup.
    $ErrorActionPreference = 'Stop'
    $demoPages = @{
        '1' = 'Password Generator | Senha: [MASCARADA; NAO GERADA]'
        '2' = 'AD User Provisioning | Usuario ficticio: usuario.demo'
        '3' = 'Entra ID User Provisioning | UPN ficticio: usuario.demo@example.invalid'
        '4' = 'Computer Inventory | Host ficticio: DEMO-PC-001 | RAM: 8 GB | BitLocker: FICTICIO'
        '5' = 'AD Group Management | Grupo ficticio: DEMO-GROUP | Membro: usuario.demo'
        '6' = 'GPO Management | Politica ficticia: DEMO-POLICY | Vinculos: 0'
        '7' = 'Reporting | Resumo ficticio: 3 registros | Exportacao desabilitada'
        '8' = 'Configuration | Exemplo embutido: SimulationMode=true | Nenhum JSON carregado'
    }

    do {
        Write-Host ''
        Write-Host 'POWERSHELL AUTOMATION TOOLKIT | DEMO / SOMENTE VISUALIZACAO'
        Write-Host 'Dados ficticios. Operacoes reais e exportacoes desabilitadas.'
        Write-Host '1 - Password Generator'
        Write-Host '2 - AD User Provisioning'
        Write-Host '3 - Entra ID User Provisioning'
        Write-Host '4 - Computer Inventory'
        Write-Host '5 - AD Group Management'
        Write-Host '6 - GPO Management'
        Write-Host '7 - Reporting'
        Write-Host '8 - Configuration'
        Write-Host '0 - Exit'
        $demoOption = Read-Host 'Selecione uma opcao Demo'

        if ($demoOption -eq '0') {
            Write-Host 'Demo encerrado. Nenhuma operacao real foi executada.'
        }
        elseif ($null -ne $demoOption -and $demoPages.ContainsKey($demoOption)) {
            Write-Host $demoPages[$demoOption]
            Write-Host 'SOMENTE VISUALIZACAO: nenhuma acao ou exportacao disponivel.'
            $null = Read-Host 'ENTER para voltar ao menu Demo'
        }
        else {
            Write-Host 'Opcao invalida. Escolha 1-8 ou 0.'
        }
    } while ($demoOption -ne '0')

    return
}

$InterfaceFunctionsPath = Join-Path $PSScriptRoot "Interface-Functions.psm1"

if (-not (Test-Path $InterfaceFunctionsPath)) {
    Write-Host ""
    Write-Host "Erro: Interface-Functions.psm1 não encontrado." -ForegroundColor Red
    exit 1
}

Import-Module $InterfaceFunctionsPath -Force


function Request-LauncherAuthorization {
    param([string]$Operation)

    return ((Read-Host "$Operation. Digite AUTORIZAR para esta execução ou pressione ENTER para continuar sem essa permissão") -ceq 'AUTORIZAR')
}


function Show-MainMenu {

    Clear-Host

    Write-Host "==================================================" -ForegroundColor Cyan
    Write-Host "          POWERSHELL AUTOMATION TOOLKIT           " -ForegroundColor Cyan
    Write-Host "             Enterprise IT Automation             " -ForegroundColor DarkCyan
    Write-Host "==================================================" -ForegroundColor Cyan
    Write-Host ""

    Write-Host "  1 - Password Generator"
    Write-Host "  2 - AD User Provisioning"
    Write-Host "  3 - Entra ID User Provisioning"
    Write-Host "  4 - Computer Inventory"
    Write-Host "  5 - AD Group Management"
    Write-Host "  6 - GPO Management"
    Write-Host "  7 - Reporting"
    Write-Host "  8 - Configuration"
    Write-Host ""
    Write-Host "  0 - Exit"
    Write-Host ""

    return Read-Host "Select an option"
}


do {

    $Option = Show-MainMenu

    try {

        switch ($Option) {

            "1" {
                Write-Host ""
                Write-Host "Starting Password Generator..." -ForegroundColor Green
                Write-Host ""

                Start-PasswordGenerator

                Pause
            }

            "2" {
                Write-Host ""
                Write-Host "Starting AD User Provisioning..." -ForegroundColor Green
                Write-Host ""

                $allowOperation = Request-LauncherAuthorization 'Permitir consultas e provisionamento real de usuário no AD'
                Start-ADUserProvisioning -AllowRealOperation:$allowOperation

                Pause
            }

            "3" {
                Write-Host ""
                Write-Host "Starting Entra ID User Provisioning..." -ForegroundColor Green
                Write-Host ""

                $allowRead = Request-LauncherAuthorization 'Permitir leitura do Microsoft Graph para provisionamento Entra'
                Start-EntraUserProvisioning -AllowRealRead:$allowRead

                Pause
            }

            "4" {
                Write-Host ""
                Write-Host "Starting Computer Inventory..." -ForegroundColor Green
                Write-Host ""

                $allowCollection = Request-LauncherAuthorization 'Permitir coleta real de inventário neste computador'
                $allowExport = $false
                if ($allowCollection) {
                    $allowExport = Request-LauncherAuthorization 'Permitir exportação do inventário real para o destino configurado'
                }
                Start-ComputerInventory -AllowRealCollection:$allowCollection -AllowRealOperation:$allowExport

                Pause
            }

            "5" {
                Write-Host ""
                Write-Host "Starting AD Group Management..." -ForegroundColor Green
                Write-Host ""

                $allowOperation = Request-LauncherAuthorization 'Permitir uma operação real no menu de Grupos AD'
                Start-ADGroupManagement -AllowRealOperation:$allowOperation

                Pause
            }

            "6" {
                Write-Host ""
                Write-Host "Starting GPO Management..." -ForegroundColor Green
                Write-Host ""

                $allowOperation = Request-LauncherAuthorization 'Permitir uma operação real no menu de GPO'
                Start-GPOManagement -AllowRealOperation:$allowOperation

                Pause
            }

            "7" {
                Write-Host ""
                Write-Host "Starting Reporting..." -ForegroundColor Green
                Write-Host ""

                $reportingParameters = @{
                    AllowRealRead = (Request-LauncherAuthorization 'Permitir leitura das fontes configuradas de Reporting')
                }
                if ($reportingParameters.AllowRealRead -and
                    (Request-LauncherAuthorization 'Permitir exportação real de Reporting')) {
                    $root = Read-Host 'Informe a raiz local para a exportação de Reporting'
                    if (-not [string]::IsNullOrWhiteSpace($root)) {
                        $reportingParameters.AllowRealOperation = $true
                        $reportingParameters.AllowedRoot = $root
                    }
                    else {
                        Write-Host 'Exportação real bloqueada: nenhuma raiz foi informada.'
                    }
                }
                Start-Reporting @reportingParameters

                Pause
            }

            "8" {
                Write-Host ""
                Write-Host "Starting Configuration Validator..." -ForegroundColor Green
                Write-Host ""

                Start-Configuration

                Pause
            }

            "0" {
                Write-Host ""
                Write-Host "Exiting PowerShell Automation Toolkit..." -ForegroundColor Yellow
            }

            default {
                Write-Host ""
                Write-Host "Invalid option. Please try again." -ForegroundColor Red

                Pause
            }
        }

    }
    catch {

        Write-Host ""
        Write-Host "An error occurred while executing the selected module." -ForegroundColor Red
        Write-Host ""
        Write-Host $_.Exception.Message -ForegroundColor Yellow

        Pause
    }

} while ($Option -ne "0")