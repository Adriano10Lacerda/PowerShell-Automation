@echo off
rem Starts PowerShell Automation. Requires PowerShell 7 (pwsh).
where pwsh >nul 2>nul
if errorlevel 1 (
    echo PowerShell 7 nao encontrado. Instale em https://aka.ms/powershell
    echo PowerShell 7 not found. Install it from https://aka.ms/powershell
    pause
    exit /b 1
)
pwsh -NoProfile -File "%~dp010-Interface-V2\Interface-V2.ps1" %*
