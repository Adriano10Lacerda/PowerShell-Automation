#Requires -Version 7.0

[CmdletBinding(SupportsShouldProcess = $true, ConfirmImpact = "Medium")]
param (
    [switch]$AllowRealOperation,

    [switch]$AllowRealRead,

    [string]$AllowedRoot
)

$script:AllowRealRead = $AllowRealRead
$script:AllowedRootWasBound = $PSBoundParameters.ContainsKey('AllowedRoot')

$ErrorActionPreference = "Stop"

# ============================================================
# CAMINHOS
# ============================================================

$ScriptPath = $PSScriptRoot
$ModulePath = Join-Path $ScriptPath "Reporting-Functions.psm1"
$ConfigPath = Join-Path $ScriptPath "Reporting-Configuration.json"


# ============================================================
# VALIDAR ARQUIVOS
# ============================================================

if (-not (Test-Path $ModulePath)) {

    throw "O módulo 'Reporting-Functions.psm1' não foi encontrado."
}

if (-not (Test-Path $ConfigPath)) {

    throw "O arquivo 'Reporting-Configuration.json' não foi encontrado."
}


# ============================================================
# IMPORTAR MÓDULO
# ============================================================

Import-Module $ModulePath -Force


# ============================================================
# CARREGAR CONFIGURAÇÃO
# ============================================================

$Configuration = Get-Content `
    $ConfigPath `
    -Raw |
    ConvertFrom-Json


# ============================================================
# VALIDAR CONFIGURAÇÃO
# ============================================================

Test-ReportingConfiguration `
    -Configuration $Configuration |
    Out-Null


# ============================================================
# FUNÇÃO AUXILIAR
# ============================================================

function Show-Header {

    Clear-Host

    Write-Host ""
    Write-Host "=============================================" -ForegroundColor Cyan
    Write-Host "              Reporting" -ForegroundColor Cyan
    Write-Host "=============================================" -ForegroundColor Cyan
    Write-Host ""

    Write-Host "Modo de simulação: " -NoNewline
    Write-Host $Configuration.SimulationMode -ForegroundColor Yellow

    Write-Host ""
}


function Show-Sources {

    Write-Host ""
    Write-Host "Fontes configuradas:" -ForegroundColor Cyan
    Write-Host ""

    $Sources = $Configuration.Sources.PSObject.Properties

    foreach ($SourceProperty in $Sources) {

        $Source = $SourceProperty.Value

        $Status = if ($Source.Enabled -eq $true) {
            "Habilitada"
        }
        else {
            "Desabilitada"
        }

        Write-Host "$($SourceProperty.Name) : " -NoNewline
        Write-Host $Status -ForegroundColor $(if ($Source.Enabled) { "Green" } else { "DarkGray" })

        Write-Host "  Diretório : $($Source.Directory)"
        Write-Host "  Padrão    : $($Source.FilePattern)"
        Write-Host ""
    }
}


function Show-Summary {

    Write-Host ""
    Write-Host "Gerando resumo..." -ForegroundColor Yellow
    Write-Host ""

    if ($WhatIfPreference) {
        Write-Host "Preview: nenhum arquivo de origem será enumerado ou lido." -ForegroundColor Yellow
        return
    }

    if (-not $AllowRealRead) {
        Write-Host "Leitura real bloqueada. Reinicie com -AllowRealRead após revisar as fontes habilitadas." -ForegroundColor Yellow
        return
    }

    $Dataset = New-ReportingDataset `
        -Configuration $Configuration `
        -AllowRealRead:$AllowRealRead

    Write-Host "Resumo do Reporting:" -ForegroundColor Cyan
    Write-Host ""

    $Dataset.Summary |
        Format-List
}


function Invoke-Report {

    Write-Host ""
    Write-Host "Executando Reporting..." -ForegroundColor Yellow
    Write-Host ""

    $ReportingParameters = @{
        Configuration      = $Configuration
        AllowRealOperation = $AllowRealOperation
        AllowRealRead      = $AllowRealRead
    }

    if ($script:AllowedRootWasBound) {
        $ReportingParameters.AllowedRoot = $AllowedRoot
    }

    if ($WhatIfPreference) {
        $ReportingParameters.WhatIf = $true
    }

    if ($script:ConfirmWasBound) {
        $ReportingParameters.Confirm = $script:ConfirmValue
    }

    $Result = Invoke-Reporting @ReportingParameters

    if ($Result.Mode -eq "Preview") {
        Write-Host $Result.Message -ForegroundColor Yellow
        return
    }

    if ($Result.Cancelled -eq $true) {
        Write-Host $Result.Message -ForegroundColor Yellow
        return
    }

    if ($Result.Success -ne $true) {
        Write-Host $Result.Message -ForegroundColor Red
        return
    }

    Write-Host ""
    $ResultHeader = if ($Result.Mode -eq "Simulation") {
        "       REPORTING SIMULADO"
    }
    else {
        "       REPORTING EXECUTADO COM SUCESSO"
    }
    Write-Host "=============================================" -ForegroundColor Green
    Write-Host $ResultHeader -ForegroundColor Green
    Write-Host "=============================================" -ForegroundColor Green
    Write-Host ""

    Write-Host "Arquivos processados : " -NoNewline
    Write-Host $Result.Summary.TotalFiles -ForegroundColor Cyan

    Write-Host "Processados com sucesso : " -NoNewline
    Write-Host $Result.Summary.SuccessfulFiles -ForegroundColor Green

    Write-Host "Com falha : " -NoNewline
    Write-Host $Result.Summary.FailedFiles -ForegroundColor Red

    Write-Host ""

    Write-Host "Arquivos gerados:" -ForegroundColor Cyan
    Write-Host ""

    foreach ($File in $Result.Files) {

        Write-Host $File
    }

    Write-Host ""

    Write-Host "Diretório de saída:" -ForegroundColor Cyan
    Write-Host $Result.OutputDirectory

    Write-Host ""
}

$script:ConfirmWasBound = $PSBoundParameters.ContainsKey('Confirm')
$script:ConfirmValue = $Confirm


# ============================================================
# MENU
# ============================================================

Show-Header

Write-Host "1 - Executar Reporting" -ForegroundColor White
Write-Host "2 - Ver resumo" -ForegroundColor White
Write-Host "3 - Listar fontes configuradas" -ForegroundColor White
Write-Host "4 - Listar arquivos de origem" -ForegroundColor White
Write-Host "0 - Sair" -ForegroundColor White
Write-Host ""

$Option = Read-Host "Escolha uma opção"


# ============================================================
# PROCESSAMENTO
# ============================================================

switch ($Option) {

    # --------------------------------------------------------
    # 1 - EXECUTAR REPORTING
    # --------------------------------------------------------

    "1" {

        Invoke-Report
    }


    # --------------------------------------------------------
    # 2 - VER RESUMO
    # --------------------------------------------------------

    "2" {

        Show-Summary
    }


    # --------------------------------------------------------
    # 3 - LISTAR FONTES
    # --------------------------------------------------------

    "3" {

        Show-Sources
    }


    # --------------------------------------------------------
    # 4 - LISTAR ARQUIVOS DE ORIGEM
    # --------------------------------------------------------

    "4" {

        if ($WhatIfPreference) {
            Write-Host "Preview: nenhum arquivo de origem será enumerado ou lido." -ForegroundColor Yellow
            return
        }

        Write-Host ""
        Write-Host "Arquivos de origem:" -ForegroundColor Cyan
        Write-Host ""

        foreach ($SourceProperty in $Configuration.Sources.PSObject.Properties) {

            $SourceName = $SourceProperty.Name
            $Source = $SourceProperty.Value

            if ($Source.Enabled -ne $true) {

                continue
            }

            Write-Host "[$SourceName]" -ForegroundColor Yellow

            if (-not $AllowRealRead) {
                Write-Host "Leitura real bloqueada. Reinicie com -AllowRealRead após revisar as fontes habilitadas." -ForegroundColor Yellow
                return
            }

            $Files = @(Get-ReportingSourceFiles `
                -Source $Source `
                -AllowRealRead:$AllowRealRead)

            if ($Files.Count -eq 0) {

                Write-Host "Nenhum arquivo encontrado." -ForegroundColor DarkGray
                Write-Host ""
                continue
            }

            $Files |
                Select-Object Name, Extension, Length |
                Format-Table -AutoSize

            Write-Host ""
        }
    }


    # --------------------------------------------------------
    # 0 - SAIR
    # --------------------------------------------------------

    "0" {

        Write-Host ""
        Write-Host "Operação encerrada." -ForegroundColor Green
    }


    # --------------------------------------------------------
    # OPÇÃO INVÁLIDA
    # --------------------------------------------------------

    default {

        Write-Host ""
        Write-Host "Opção inválida." -ForegroundColor Red
    }
}
