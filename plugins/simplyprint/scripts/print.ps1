#Requires -Version 7.0
<#
.SYNOPSIS
    Start a print on one or more SimplyPrint printers.

.DESCRIPTION
    File sources (pick exactly one):
      -File        local file; uploaded first via files.simplyprint.io
      -FileId      API file id from a previous upload
      -QueueItemId existing queue item (used via queue_file)
      -Filesystem  user-file UID already in the library

    On success, prints one JOB_ID=<n> line per printer to stdout.
    All human-readable output and errors go to stderr.

.EXAMPLE
    ./print.ps1 -File C:\parts\widget.gcode -PrinterId "7,12"
#>

[CmdletBinding(DefaultParameterSetName = 'Upload')]
param(
    [Parameter(Mandatory = $true, ParameterSetName = 'Upload')][string]$File,
    [Parameter(Mandatory = $true, ParameterSetName = 'FileId')][string]$FileId,
    [Parameter(Mandatory = $true, ParameterSetName = 'QueueItem')][int]$QueueItemId,
    [Parameter(Mandatory = $true, ParameterSetName = 'Filesystem')][string]$Filesystem,

    [Parameter(Mandatory = $true)][string]$PrinterId,

    [string]$CustomFields,
    [string]$CompanyId = $env:SIMPLYPRINT_COMPANY_ID,
    [string]$ApiKey = $env:SIMPLYPRINT_API_KEY,
    [string]$BaseUrl,
    [string]$FilesBaseUrl
)

$ErrorActionPreference = 'Stop'

. "$PSScriptRoot/lib/common.ps1"

if (-not $BaseUrl)      { $BaseUrl      = Get-SpDefaultBaseUrl }
if (-not $FilesBaseUrl) { $FilesBaseUrl = Get-SpDefaultFilesBaseUrl }

Assert-SpRequired '-PrinterId' $PrinterId
Assert-SpRequired '-CompanyId (or SIMPLYPRINT_COMPANY_ID)' $CompanyId
Assert-SpRequired '-ApiKey (or SIMPLYPRINT_API_KEY)' $ApiKey

if ($PSCmdlet.ParameterSetName -eq 'Upload') {
    Assert-SpFile $File
    $uploadArgs = @('-File', $File, '-CompanyId', $CompanyId, '-ApiKey', $ApiKey, '-BaseUrl', $FilesBaseUrl)

    $uploadOut = & pwsh -NoProfile -File (Join-Path $PSScriptRoot 'upload.ps1') @uploadArgs
    if ($LASTEXITCODE -ne 0) {
        Stop-SpScript "upload step failed"
    }

    $match = $uploadOut | Select-String -Pattern '^FILE_ID=([A-Za-z0-9_-]+)' | Select-Object -First 1
    if (-not $match) {
        Stop-SpScript "upload step produced no FILE_ID on stdout"
    }
    $FileId = $match.Matches[0].Groups[1].Value
}

if (-not $CustomFields) { $CustomFields = '[]' }

try {
    $customFieldsObj = $CustomFields | ConvertFrom-Json -AsHashtable -Depth 10
    if ($null -eq $customFieldsObj) { $customFieldsObj = @() }
}
catch {
    Stop-SpScript "-CustomFields is not valid JSON: $($_.Exception.Message)"
}

$payload = @{
    pid           = $PrinterId
    custom_fields = $customFieldsObj
}

switch ($PSCmdlet.ParameterSetName) {
    'Upload'     { $payload['file_id']    = $FileId;      $sourceLog = "api file id $FileId" }
    'FileId'     { $payload['file_id']    = $FileId;      $sourceLog = "api file id $FileId" }
    'QueueItem'  { $payload['queue_file'] = $QueueItemId; $sourceLog = "queue item $QueueItemId" }
    'Filesystem' { $payload['filesystem'] = $Filesystem;  $sourceLog = "user-file uid $Filesystem" }
}

$payloadJson = $payload | ConvertTo-Json -Compress -Depth 10

$trimmedBase = $BaseUrl.TrimEnd('/')
$url = "$trimmedBase/$CompanyId/printers/actions/CreateJob"

$headers = @{
    'X-API-Key'    = $ApiKey
    'Content-Type' = 'application/json'
}

[Console]::Error.WriteLine("Starting print on printer(s) $PrinterId using $sourceLog")

try {
    $response = Invoke-RestMethod -Method Post -Uri $url -Headers $headers -Body $payloadJson -TimeoutSec 120
}
catch {
    $status = $null
    $body = $null
    if ($_.Exception.Response) {
        $status = [int]$_.Exception.Response.StatusCode
        try {
            $stream = $_.Exception.Response.GetResponseStream()
            $reader = New-Object System.IO.StreamReader($stream)
            $body = $reader.ReadToEnd()
        }
        catch { $body = $_.ErrorDetails.Message }
    }
    [Console]::Error.WriteLine("POST $url -> HTTP $status")
    if ($body) { [Console]::Error.WriteLine("body: " + (Get-SpTruncated $body 500)) }
    else { [Console]::Error.WriteLine($_.Exception.Message) }
    exit 1
}

$jobIds = Get-SpJobIds $response

if (-not $jobIds -or $jobIds.Count -eq 0) {
    $raw = $response | ConvertTo-Json -Depth 6 -Compress
    [Console]::Error.WriteLine("CreateJob succeeded but no job ids found in response.")
    [Console]::Error.WriteLine("body: " + (Get-SpTruncated $raw 500))
    exit 1
}

foreach ($id in $jobIds) {
    Write-Output "JOB_ID=$id"
}

[Console]::Error.WriteLine("Print started.")
