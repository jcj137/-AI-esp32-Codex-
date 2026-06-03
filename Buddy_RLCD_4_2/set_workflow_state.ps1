param(
    [Parameter(Mandatory = $true, Position = 0)]
    [string]$Phase,

    [Parameter(Position = 1)]
    [string]$Note = "",

    [string]$TaskId = "",

    [string]$Source = "manual",

    [string]$UpdatedAt = ""
)

$ErrorActionPreference = "Stop"

$Root = $PSScriptRoot
if (Test-Path "$PSScriptRoot\buddy_config.ps1") {
    . "$PSScriptRoot\buddy_config.ps1"
}

$WorkflowFile = if ($BuddyWorkflowStateFile) { $BuddyWorkflowStateFile } else { Join-Path $Root "buddy_workflow_state.json" }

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
    if (-not (Test-Path $WorkflowFile)) {
        return $null
    }

    try {
        $raw = Get-Content -Path $WorkflowFile -Raw
        if (-not $raw.Trim()) {
            return $null
        }
        return $raw | ConvertFrom-Json
    } catch {
        return $null
    }
}

$normalized = Get-NormalizedPhase -Value $Phase
if (-not @("thinking", "touch", "speaking", "success", "error", "idle").Contains($normalized)) {
    throw "Unsupported workflow phase '$Phase'."
}

$existing = Read-ExistingWorkflowState
if (-not $TaskId) {
    if ($normalized -eq "idle") {
        $TaskId = ""
    } elseif (($normalized -in @("success", "error")) -and $existing -and $existing.task_id) {
        $TaskId = "$($existing.task_id)"
    } elseif ($existing -and $existing.task_id -and ($existing.phase -in @("thinking", "touch", "speaking"))) {
        $TaskId = "$($existing.task_id)"
    } else {
        $TaskId = [guid]::NewGuid().ToString()
    }
}

$parent = Split-Path -Path $WorkflowFile -Parent
if ($parent -and -not (Test-Path $parent)) {
    New-Item -ItemType Directory -Path $parent | Out-Null
}

$payload = [ordered]@{
    phase = $normalized
    note = $Note
    updated_at = $(if ($UpdatedAt) { $UpdatedAt } else { (Get-Date).ToString("s") })
    source = $Source
}

if ($TaskId) {
    $payload.task_id = $TaskId
}

$payload | ConvertTo-Json -Depth 4 | Set-Content -Path $WorkflowFile -Encoding utf8

Write-Host "Wrote workflow state:"
Write-Host "  file:    $WorkflowFile"
Write-Host "  phase:   $normalized"
Write-Host "  task_id: $TaskId"
Write-Host "  note:    $Note"
