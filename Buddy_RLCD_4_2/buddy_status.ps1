$ErrorActionPreference = "Continue"

$Root = $PSScriptRoot
if (Test-Path "$PSScriptRoot\buddy_config.ps1") {
    . "$PSScriptRoot\buddy_config.ps1"
}

$StateFile = if ($BuddyStateFile) { $BuddyStateFile } else { Join-Path $Root "buddy_state.txt" }
$LogFile = if ($BuddyEventsLog) { $BuddyEventsLog } else { Join-Path $Root "buddy_events.log" }

Write-Host "Buddy status"
Write-Host "Project: $Root"
Write-Host ""

if (Test-Path $StateFile) {
    $state = (Get-Content -Path $StateFile -Raw).Trim()
    Write-Host "Current state: $state"
} else {
    Write-Host "Current state: missing buddy_state.txt"
}

$mqttPort = if ($BuddyMqttPort) { $BuddyMqttPort } else { 1884 }
$mqtt = Get-NetTCPConnection -LocalPort $mqttPort -ErrorAction SilentlyContinue |
    Where-Object { $_.State -eq "Listen" } |
    Select-Object -First 1

if ($mqtt) {
    Write-Host "MQTT ${mqttPort}: listening, PID $($mqtt.OwningProcess)"
} else {
    Write-Host "MQTT ${mqttPort}: not listening"
}

Write-Host ""
Write-Host "Recent events:"
if (Test-Path $LogFile) {
    Get-Content -Path $LogFile -Tail 10
} else {
    Write-Host "No buddy_events.log yet."
}
