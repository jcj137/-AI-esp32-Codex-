param(
    [Parameter(Mandatory = $true, Position = 0)]
    [ValidateSet("start", "thinking", "output", "speaking", "success", "done", "fail", "error", "idle")]
    [string]$Event,

    [Parameter(Position = 1)]
    [string]$Note = ""
)

$ErrorActionPreference = "Stop"

$Root = $PSScriptRoot
$SetState = Join-Path $Root "set_buddy_state.ps1"
$LogFile = Join-Path $Root "buddy_events.log"

function Resolve-State {
    param([string]$EventName)

    switch ($EventName.ToLowerInvariant()) {
        "start" { return "thinking" }
        "thinking" { return "thinking" }
        "output" { return "speaking" }
        "speaking" { return "speaking" }
        "success" { return "happy" }
        "done" { return "happy" }
        "fail" { return "error" }
        "error" { return "error" }
        "idle" { return "idle" }
    }
}

if (-not (Test-Path $SetState)) {
    throw "Cannot find set_buddy_state.ps1: $SetState"
}

$eventValue = $Event.ToLowerInvariant()
$state = Resolve-State $eventValue

& powershell -NoProfile -ExecutionPolicy Bypass -File $SetState $state | Out-Host

$timestamp = Get-Date -Format "yyyy-MM-dd HH:mm:ss"
$noteText = $Note.Trim()
if ($noteText) {
    Add-Content -Path $LogFile -Value "$timestamp event=$eventValue mapped_state=$state note=$noteText source=buddy_event.ps1" -Encoding utf8
} else {
    Add-Content -Path $LogFile -Value "$timestamp event=$eventValue mapped_state=$state source=buddy_event.ps1" -Encoding utf8
}

Write-Host "Event: $eventValue"
Write-Host "State: $state"
