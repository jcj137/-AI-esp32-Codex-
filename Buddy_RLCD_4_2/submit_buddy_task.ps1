param(
    [Parameter(Mandatory = $true, Position = 0)]
    [string]$Command,

    [Parameter(Position = 1)]
    [string]$Note = "",

    [int]$ReturnToIdleSeconds = 3
)

$ErrorActionPreference = "Stop"

$Root = $PSScriptRoot
if (Test-Path "$PSScriptRoot\buddy_config.ps1") {
    . "$PSScriptRoot\buddy_config.ps1"
}

$TaskDir = if ($BuddyTaskDir) { $BuddyTaskDir } else { Join-Path $Root "buddy_tasks" }

if (-not (Test-Path $TaskDir)) {
    New-Item -ItemType Directory -Path $TaskDir | Out-Null
}

$stamp = Get-Date -Format "yyyyMMdd_HHmmss_fff"
$id = [guid]::NewGuid().ToString("N").Substring(0, 8)
$tmpPath = Join-Path $TaskDir "${stamp}_${id}.tmp"
$jsonPath = [System.IO.Path]::ChangeExtension($tmpPath, ".json")

$payload = [pscustomobject]@{
    command = $Command
    note = $Note
    return_to_idle_seconds = $ReturnToIdleSeconds
}

$payload | ConvertTo-Json -Depth 3 | Set-Content -Path $tmpPath -Encoding utf8
Move-Item -LiteralPath $tmpPath -Destination $jsonPath -Force

Write-Host "Queued task: $jsonPath"
