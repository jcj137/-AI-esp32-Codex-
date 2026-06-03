param(
    [Parameter(Mandatory = $true, Position = 0)]
    [string]$Marker,

    [Parameter(Position = 1)]
    [string]$Note = ""
)

$ErrorActionPreference = "Stop"

$Root = $PSScriptRoot
if (Test-Path "$PSScriptRoot\buddy_config.ps1") {
    . "$PSScriptRoot\buddy_config.ps1"
}

$MarkerFile = if ($BuddyTextMarkersFile) { $BuddyTextMarkersFile } else { Join-Path $Root "buddy_agent_log.txt" }
$parent = Split-Path -Path $MarkerFile -Parent
if ($parent -and -not (Test-Path $parent)) {
    New-Item -ItemType Directory -Path $parent | Out-Null
}
if (-not (Test-Path $MarkerFile)) {
    $utf8NoBom = New-Object System.Text.UTF8Encoding($false)
    [System.IO.File]::WriteAllText($MarkerFile, "", $utf8NoBom)
}

$cleanMarker = $Marker.Trim().TrimStart("[").TrimEnd("]")
if ($cleanMarker.StartsWith("buddy:", [System.StringComparison]::OrdinalIgnoreCase)) {
    $cleanMarker = $cleanMarker.Substring(6)
}

$line = "[buddy:$cleanMarker]"
if ($Note) {
    $line = "$line $Note"
}

Add-Content -Path $MarkerFile -Encoding utf8 -Value $line

Write-Host "Appended text marker:"
Write-Host "  file:   $MarkerFile"
Write-Host "  marker: $cleanMarker"
Write-Host "  note:   $Note"
