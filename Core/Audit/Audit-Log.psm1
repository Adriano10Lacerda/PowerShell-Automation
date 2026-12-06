#Requires -Version 7.0

<#
.SYNOPSIS
    Persistent audit trail for PowerShell Automation.

.DESCRIPTION
    Every operation started from the product menu is appended as one JSON line to
    <DataRoot>\Logs\audit-YYYY-MM.jsonl (see Core/Settings for DataRoot).

    Rules:
    - Records never contain passwords, secrets, tokens or credentials. Free-text fields are
      rejected if they look like they carry one.
    - Records are append-only; the product never edits or deletes the log.
#>

Set-StrictMode -Version Latest

$script:SessionId = [guid]::NewGuid().ToString('N').Substring(0, 12)
$script:AllowedModes = @('Simulation', 'Preview', 'Real', 'NotApplicable')
$script:AllowedResults = @('Started', 'Success', 'Failure', 'Cancelled', 'Blocked', 'Info')
$script:SecretPattern = '(?i)(password|passwd|senha|secret|segredo|token|credential|credencial|apikey|api[_-]?key)\s*[:=]'

function Get-PSAAuditLogDirectory {
    [CmdletBinding()]
    param()

    $root = $env:PSA_DATA_ROOT
    if ([string]::IsNullOrWhiteSpace($root)) {
        $root = Join-Path ([Environment]::GetFolderPath([Environment+SpecialFolder]::LocalApplicationData)) 'PowerShellAutomation'
    }
    return Join-Path ([System.IO.Path]::GetFullPath($root)) 'Logs'
}

function Get-PSAAuditOperator {
    [CmdletBinding()]
    param()

    try {
        return [System.Security.Principal.WindowsIdentity]::GetCurrent().Name
    }
    catch {
        if ($env:USERNAME) { return $env:USERNAME }
        return 'Unknown'
    }
}

function ConvertTo-PSAAuditText {
    param([AllowNull()][string]$Text, [int]$MaxLength = 500)

    if ([string]::IsNullOrEmpty($Text)) { return '' }
    if ($Text -match $script:SecretPattern) {
        throw 'Audit text looks like it contains a secret and was refused.'
    }
    $clean = ($Text -replace '[\x00-\x1F]', ' ').Trim()
    if ($clean.Length -gt $MaxLength) { $clean = $clean.Substring(0, $MaxLength) + '...' }
    return $clean
}

function Write-PSAAuditEvent {
    <#
    .SYNOPSIS
        Appends one audit record. Returns $true when the record was written.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)][ValidateNotNullOrEmpty()][string]$Module,
        [Parameter(Mandatory)][ValidateNotNullOrEmpty()][string]$Action,
        [string]$Target = '',
        [ValidateScript({ $_ -in $script:AllowedModes })][string]$Mode = 'NotApplicable',
        [Parameter(Mandatory)][ValidateScript({ $_ -in $script:AllowedResults })][string]$Result,
        [string]$Details = ''
    )

    try {
        $record = [ordered]@{
            Timestamp = (Get-Date).ToUniversalTime().ToString('o')
            SessionId = $script:SessionId
            Operator  = Get-PSAAuditOperator
            Computer  = [Environment]::MachineName
            Module    = ConvertTo-PSAAuditText $Module 80
            Action    = ConvertTo-PSAAuditText $Action 120
            Target    = ConvertTo-PSAAuditText $Target 256
            Mode      = $Mode
            Result    = $Result
            Details   = ConvertTo-PSAAuditText $Details 500
        }

        $directory = Get-PSAAuditLogDirectory
        $null = New-Item -ItemType Directory -Path $directory -Force
        $file = Join-Path $directory ('audit-{0}.jsonl' -f (Get-Date).ToUniversalTime().ToString('yyyy-MM'))
        $line = ($record | ConvertTo-Json -Compress) + [Environment]::NewLine
        [System.IO.File]::AppendAllText($file, $line, [System.Text.UTF8Encoding]::new($false))
        return $true
    }
    catch {
        Write-Warning "Audit record not written: $($_.Exception.Message)"
        return $false
    }
}

function Get-PSAAuditEvent {
    <#
    .SYNOPSIS
        Returns the most recent audit records (newest last).
    #>
    [CmdletBinding()]
    param([ValidateRange(1, 10000)][int]$Last = 20)

    $directory = Get-PSAAuditLogDirectory
    if (-not (Test-Path -LiteralPath $directory -PathType Container)) { return @() }

    $files = @(Get-ChildItem -LiteralPath $directory -Filter 'audit-*.jsonl' -File | Sort-Object Name)
    $lines = [System.Collections.Generic.List[string]]::new()
    for ($i = $files.Count - 1; $i -ge 0 -and $lines.Count -lt $Last; $i--) {
        $content = @(Get-Content -LiteralPath $files[$i].FullName -Encoding utf8 | Where-Object { $_ })
        for ($j = $content.Count - 1; $j -ge 0 -and $lines.Count -lt $Last; $j--) {
            $lines.Insert(0, $content[$j])
        }
    }

    return @($lines | ForEach-Object {
        try { $_ | ConvertFrom-Json -ErrorAction Stop } catch { $null }
    } | Where-Object { $null -ne $_ })
}

Export-ModuleMember -Function @(
    'Write-PSAAuditEvent',
    'Get-PSAAuditEvent',
    'Get-PSAAuditLogDirectory'
)
