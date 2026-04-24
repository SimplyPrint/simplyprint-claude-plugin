#Requires -Version 7.0
# Shared helpers for simplyprint-claude-plugin PowerShell scripts.
# Dot-source this file: `. "$PSScriptRoot/lib/common.ps1"`

$ErrorActionPreference = 'Stop'

function Write-SpError {
    param([string]$Message)
    [Console]::Error.WriteLine("error: $Message")
}

function Stop-SpScript {
    param([string]$Message, [int]$ExitCode = 1)
    Write-SpError $Message
    exit $ExitCode
}

function Get-SpDefaultBaseUrl {
    if ($env:SIMPLYPRINT_BASE_URL) {
        return $env:SIMPLYPRINT_BASE_URL
    }
    return 'https://api.simplyprint.io'
}

function Get-SpDefaultFilesBaseUrl {
    if ($env:SIMPLYPRINT_FILES_BASE_URL) {
        return $env:SIMPLYPRINT_FILES_BASE_URL
    }
    return 'https://files.simplyprint.io'
}

function Assert-SpRequired {
    param([string]$Name, $Value)
    if (-not $Value) {
        Stop-SpScript "missing required argument: $Name"
    }
}

function Assert-SpFile {
    param([string]$Path)
    if (-not (Test-Path -LiteralPath $Path -PathType Leaf)) {
        Stop-SpScript "file not found: $Path"
    }
}

function Get-SpFilesApiId {
    param($Response)
    if ($null -eq $Response) { return $null }
    # files.simplyprint.io Upload returns { file: { id: "<hex>" } }.
    if ($Response.PSObject.Properties.Name -contains 'file') {
        $inner = $Response.file
        if ($inner -and $inner.PSObject.Properties.Name -contains 'id') {
            $val = $inner.id
            if ($val -is [string] -and $val.Length -gt 0) { return $val }
        }
    }
    # Defensive fallbacks for other shapes.
    foreach ($key in 'file_id', 'fileId', 'id') {
        if ($Response.PSObject.Properties.Name -contains $key) {
            $val = $Response.$key
            if ($val -is [string] -and $val.Length -gt 0) { return $val }
            if ($val -is [int] -or $val -is [long]) { return [string]$val }
        }
    }
    return $null
}

function Get-SpQueueItemId {
    param($Response)
    if ($null -eq $Response) { return $null }
    foreach ($key in 'created_id', 'queue_item_id', 'queueItemId', 'id') {
        if ($Response.PSObject.Properties.Name -contains $key) {
            $val = $Response.$key
            if ($val -is [int] -or $val -is [long]) { return [int]$val }
            if ($val -is [string] -and $val -match '^\d+$') { return [int]$val }
        }
    }
    foreach ($wrap in 'data', 'result', 'item') {
        if ($Response.PSObject.Properties.Name -contains $wrap) {
            $inner = Get-SpQueueItemId $Response.$wrap
            if ($inner) { return $inner }
        }
    }
    return $null
}

function Get-SpJobIds {
    param($Response)
    $ids = New-Object System.Collections.Generic.List[int]
    if ($null -eq $Response) { return $ids }
    foreach ($key in 'id', 'job_id', 'jobId') {
        if ($Response.PSObject.Properties.Name -contains $key) {
            $val = $Response.$key
            if ($val -is [int] -or $val -is [long]) { $ids.Add([int]$val); return $ids }
            if ($val -match '^\d+$') { $ids.Add([int]$val); return $ids }
        }
    }
    foreach ($wrap in 'data', 'jobs', 'result') {
        if ($Response.PSObject.Properties.Name -contains $wrap) {
            $inner = $Response.$wrap
            if ($inner -is [System.Collections.IEnumerable] -and -not ($inner -is [string])) {
                foreach ($entry in $inner) {
                    $sub = Get-SpJobIds $entry
                    foreach ($n in $sub) { $ids.Add($n) }
                }
            }
            else {
                $sub = Get-SpJobIds $inner
                foreach ($n in $sub) { $ids.Add($n) }
            }
            if ($ids.Count -gt 0) { return $ids }
        }
    }
    return $ids
}

function Get-SpTruncated {
    param([string]$Text, [int]$Max = 500)
    if ($null -eq $Text) { return '' }
    if ($Text.Length -le $Max) { return $Text }
    return $Text.Substring(0, $Max)
}
