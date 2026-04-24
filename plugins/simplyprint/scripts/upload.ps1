#Requires -Version 7.0
<#
.SYNOPSIS
    Upload a local file to SimplyPrint via files.simplyprint.io.

.DESCRIPTION
    Returns the API file id (a hex hash) usable with queue/AddItem (fileId)
    or printers/actions/CreateJob (file_id).

    On success, prints exactly one line to stdout: FILE_ID=<hex-hash>
    All human-readable output and errors go to stderr.

.EXAMPLE
    ./upload.ps1 -File C:\parts\widget.stl
#>

[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)][string]$File,
    [string]$CompanyId = $env:SIMPLYPRINT_COMPANY_ID,
    [string]$ApiKey = $env:SIMPLYPRINT_API_KEY,
    [string]$BaseUrl
)

$ErrorActionPreference = 'Stop'

. "$PSScriptRoot/lib/common.ps1"

if (-not $BaseUrl) { $BaseUrl = Get-SpDefaultFilesBaseUrl }

Assert-SpRequired '-File' $File
Assert-SpRequired '-CompanyId (or SIMPLYPRINT_COMPANY_ID)' $CompanyId
Assert-SpRequired '-ApiKey (or SIMPLYPRINT_API_KEY)' $ApiKey
Assert-SpFile $File

$trimmedBase = $BaseUrl.TrimEnd('/')
$url = "$trimmedBase/$CompanyId/files/Upload"

$form = @{ file = Get-Item -LiteralPath $File }
$headers = @{
    'X-API-Key' = $ApiKey
    'Accept'    = 'application/json'
}

[Console]::Error.WriteLine("Uploading $(Split-Path -Leaf $File) to $url")

try {
    $response = Invoke-RestMethod -Method Post -Uri $url -Headers $headers -Form $form -TimeoutSec 600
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

$fileId = Get-SpFilesApiId $response

if (-not $fileId) {
    $raw = $response | ConvertTo-Json -Depth 6 -Compress
    [Console]::Error.WriteLine("upload succeeded but no file id found in response.")
    [Console]::Error.WriteLine("body: " + (Get-SpTruncated $raw 500))
    exit 1
}

[Console]::Error.WriteLine("Upload ok: file id $fileId")
Write-Output "FILE_ID=$fileId"
