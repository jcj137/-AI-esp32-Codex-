param(
    [string]$TaskName = "PowerShell tool template"
)

$ErrorActionPreference = "Stop"
$Root = $PSScriptRoot
$AppendMarker = Join-Path $Root "append_text_marker.ps1"

function Send-BuddyMarker {
    param(
        [string]$Marker,
        [string]$Note = ""
    )

    & powershell -NoProfile -ExecutionPolicy Bypass -File $AppendMarker $Marker $Note | Out-Host
}

Send-BuddyMarker start "$TaskName started"

try {
    Start-Sleep -Seconds 1
    Send-BuddyMarker touch "$TaskName step 1"

    Start-Sleep -Seconds 1
    Send-BuddyMarker speaking "$TaskName output"
    Write-Host "Do your real PowerShell work here."

    Start-Sleep -Seconds 1
    Send-BuddyMarker success "$TaskName finished"
    exit 0
} catch {
    Send-BuddyMarker error "$TaskName failed: $($_.Exception.Message)"
    throw
}
