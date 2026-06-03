param(
    [Parameter(Mandatory = $true, Position = 0)]
    [string]$Phase,

    [Parameter(Position = 1)]
    [string]$Note = "",

    [string]$TaskId = "",

    [string]$Source = "manual-event-log"
)

$ErrorActionPreference = "Stop"

$Root = $PSScriptRoot
if (Test-Path "$PSScriptRoot\buddy_config.ps1") {
    . "$PSScriptRoot\buddy_config.ps1"
}

$EventsFile = if ($BuddyWorkflowEventsFile) { $BuddyWorkflowEventsFile } else { Join-Path $Root "buddy_workflow_events.ndjson" }
$WorkflowStateFile = if ($BuddyWorkflowStateFile) { $BuddyWorkflowStateFile } else { Join-Path $Root "buddy_workflow_state.json" }

function Get-NormalizedPhase {
    param([string]$Value)

    switch ($Value.Trim().ToLowerInvariant()) {
        "start" { return "thinking" }
        "thinking" { return "thinking" }
        "running" { return "thinking" }
        "working" { return "thinking" }
        "touch" { return "touch" }
        "heartbeat" { return "touch" }
        "progress" { return "touch" }
        "speaking" { return "speaking" }
        "output" { return "speaking" }
        "streaming" { return "speaking" }
        "success" { return "success" }
        "done" { return "success" }
        "complete" { return "success" }
        "completed" { return "success" }
        "error" { return "error" }
        "fail" { return "error" }
        "failed" { return "error" }
        "idle" { return "idle" }
        "reset" { return "idle" }
        "clear" { return "idle" }
        default { return $Value.Trim().ToLowerInvariant() }
    }
}

function Read-ExistingWorkflowState {
    if (-not (Test-Path $WorkflowStateFile)) {
        return $null
    }

    try {
        $raw = Get-Content -Path $WorkflowStateFile -Raw
        if (-not $raw.Trim()) {
            return $null
        }
        return $raw | ConvertFrom-Json
    } catch {
        return $null
    }
}

function Read-LastWorkflowEvent {
    if (-not (Test-Path $EventsFile)) {
        return $null
    }

    $lines = @(Get-Content -Path $EventsFile -ErrorAction SilentlyContinue | Where-Object { $_.Trim() })
    if ($lines.Count -eq 0) {
        return $null
    }

    try {
        return ($lines[-1] | ConvertFrom-Json)
    } catch {
        return $null
    }
}

$normalized = Get-NormalizedPhase -Value $Phase
if (-not @("thinking", "touch", "speaking", "success", "error", "idle").Contains($normalized)) {
    throw "Unsupported workflow event phase '$Phase'."
}

$existing = Read-ExistingWorkflowState
$lastEvent = Read-LastWorkflowEvent
if (-not $TaskId) {
    if ($normalized -eq "idle") {
        $TaskId = ""
    } elseif (($normalized -in @("success", "error")) -and $lastEvent -and $lastEvent.task_id) {
        $TaskId = "$($lastEvent.task_id)"
    } elseif ($lastEvent -and $lastEvent.task_id -and ("$($lastEvent.phase)".Trim().ToLowerInvariant() -in @("thinking", "touch", "speaking"))) {
        $TaskId = "$($lastEvent.task_id)"
    } elseif (($normalized -in @("success", "error")) -and $existing -and $existing.task_id) {
        $TaskId = "$($existing.task_id)"
    } elseif ($existing -and $existing.task_id -and ($existing.phase -in @("thinking", "touch", "speaking"))) {
        $TaskId = "$($existing.task_id)"
    } else {
        $TaskId = [guid]::NewGuid().ToString()
    }
}

$parent = Split-Path -Path $EventsFile -Parent
if ($parent -and -not (Test-Path $parent)) {
    New-Item -ItemType Directory -Path $parent | Out-Null
}
if (-not (Test-Path $EventsFile)) {
    $utf8NoBom = New-Object System.Text.UTF8Encoding($false)
    [System.IO.File]::WriteAllText($EventsFile, "", $utf8NoBom)
}

$payload = [ordered]@{
    phase = $normalized
    note = $Note
    updated_at = (Get-Date).ToString("s")
    source = $Source
}

if ($TaskId) {
    $payload.task_id = $TaskId
}

Add-Content -Path $EventsFile -Encoding utf8 -Value ($payload | ConvertTo-Json -Compress)

Write-Host "Appended workflow event:"
Write-Host "  file:    $EventsFile"
Write-Host "  phase:   $normalized"
Write-Host "  task_id: $TaskId"
Write-Host "  note:    $Note"
