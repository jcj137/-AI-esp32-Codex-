param(
    [Parameter(Mandatory = $true, Position = 0)]
    [ValidateSet("idle", "thinking", "happy", "sad", "speaking", "error")]
    [string]$State
)

$StateFile = "$PSScriptRoot\buddy_state.txt"
$LogFile = "$PSScriptRoot\buddy_events.log"
if (Test-Path "$PSScriptRoot\buddy_config.ps1") {
    . "$PSScriptRoot\buddy_config.ps1"
    $StateFile = $BuddyStateFile
    $LogFile = $BuddyEventsLog
}
$stateValue = $State.ToLowerInvariant()

Set-Content -Path $StateFile -Value $State.ToLowerInvariant() -Encoding ascii
$timestamp = Get-Date -Format "yyyy-MM-dd HH:mm:ss"
Add-Content -Path $LogFile -Value "$timestamp state=$stateValue source=set_buddy_state.ps1" -Encoding utf8

Write-Host "Wrote state to $StateFile`: $stateValue"
