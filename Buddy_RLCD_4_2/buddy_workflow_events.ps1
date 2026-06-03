param(
    [ValidateSet("watch", "once", "status")]
    [string]$Mode = "watch",

    [int]$PollMs = 1000
)

$ErrorActionPreference = "Stop"

$Root = $PSScriptRoot
if (Test-Path "$PSScriptRoot\buddy_config.ps1") {
    . "$PSScriptRoot\buddy_config.ps1"
    if ($PollMs -eq 1000 -and $BuddyWorkflowEventsPollMs) {
        $PollMs = $BuddyWorkflowEventsPollMs
    }
}

$EventsFile = if ($BuddyWorkflowEventsFile) { $BuddyWorkflowEventsFile } else { Join-Path $Root "buddy_workflow_events.ndjson" }
$StateFile = if ($BuddyWorkflowEventsAdapterStateFile) { $BuddyWorkflowEventsAdapterStateFile } else { Join-Path $Root "buddy_workflow_events_adapter_state.json" }
$WorkflowStateFile = if ($BuddyWorkflowStateFile) { $BuddyWorkflowStateFile } else { Join-Path $Root "buddy_workflow_state.json" }
$WorkflowAdapterStateFile = if ($BuddyWorkflowAdapterStateFile) { $BuddyWorkflowAdapterStateFile } else { Join-Path $Root "buddy_workflow_adapter_state.json" }
$SetWorkflowState = Join-Path $Root "set_workflow_state.ps1"
$MutexName = "Global\ESP32DesktopBuddyWorkflowEvents"
$createdNew = $false
$mutex = New-Object System.Threading.Mutex($true, $MutexName, [ref]$createdNew)

if (($Mode -eq "watch") -and (-not $createdNew)) {
    Write-Host "Buddy workflow event adapter is already running."
    Write-Host "Append JSON lines to $EventsFile"
    exit 0
}

if (($Mode -eq "once") -and (-not $createdNew)) {
    Write-Host "Buddy workflow event adapter is already running."
    Write-Host "Pending workflow events will be processed automatically."
    exit 0
}

function Ensure-ParentDirectory {
    param([string]$Path)

    $parent = Split-Path -Path $Path -Parent
    if ($parent -and -not (Test-Path $parent)) {
        New-Item -ItemType Directory -Path $parent | Out-Null
    }
}

function Get-JsonStringProperty {
    param(
        [object]$Object,
        [string[]]$Names
    )

    foreach ($name in $Names) {
        $property = $Object.PSObject.Properties[$name]
        if ($property -and $null -ne $property.Value) {
            $value = "$($property.Value)".Trim()
            if ($value) {
                return $value
            }
        }
    }

    return ""
}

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
        "update" { return "touch" }
        "ping" { return "touch" }
        "speaking" { return "speaking" }
        "output" { return "speaking" }
        "streaming" { return "speaking" }
        "replying" { return "speaking" }
        "success" { return "success" }
        "done" { return "success" }
        "complete" { return "success" }
        "completed" { return "success" }
        "ok" { return "success" }
        "error" { return "error" }
        "fail" { return "error" }
        "failed" { return "error" }
        "timeout" { return "error" }
        "cancelled" { return "error" }
        "canceled" { return "error" }
        "idle" { return "idle" }
        "reset" { return "idle" }
        "clear" { return "idle" }
        default { return $Value.Trim().ToLowerInvariant() }
    }
}

function Read-State {
    if (-not (Test-Path $StateFile)) {
        return [pscustomobject]@{
            last_line_count = 0
            last_processed_at = ""
            last_result = ""
            last_phase = ""
            last_task_id = ""
            last_detail = ""
        }
    }

    $raw = Get-Content -Path $StateFile -Raw
    if (-not $raw.Trim()) {
        return [pscustomobject]@{
            last_line_count = 0
            last_processed_at = ""
            last_result = ""
            last_phase = ""
            last_task_id = ""
            last_detail = ""
        }
    }

    return $raw | ConvertFrom-Json
}

function Write-State {
    param(
        [int]$LineCount,
        [string]$Result,
        [string]$Phase = "",
        [string]$TaskId = "",
        [string]$Detail = ""
    )

    Ensure-ParentDirectory -Path $StateFile
    [pscustomobject]@{
        last_line_count = $LineCount
        last_processed_at = (Get-Date).ToString("s")
        last_result = $Result
        last_phase = $Phase
        last_task_id = $TaskId
        last_detail = $Detail
    } | ConvertTo-Json -Depth 4 | Set-Content -Path $StateFile -Encoding utf8
}

function Ensure-EventsFile {
    Ensure-ParentDirectory -Path $EventsFile
    if (-not (Test-Path $EventsFile)) {
        $utf8NoBom = New-Object System.Text.UTF8Encoding($false)
        [System.IO.File]::WriteAllText($EventsFile, "", $utf8NoBom)
    }
}

function Read-EventLines {
    Ensure-EventsFile
    return @(Get-Content -Path $EventsFile -ErrorAction SilentlyContinue)
}

function Invoke-WorkflowEvent {
    param(
        [string]$Phase,
        [string]$Note = "",
        [string]$TaskId = "",
        [string]$Source = "event-log",
        [string]$UpdatedAt = ""
    )

    $args = @($Phase, $Note, "-Source", $Source)
    if ($TaskId) {
        $args += @("-TaskId", $TaskId)
    }
    if ($UpdatedAt) {
        $args += @("-UpdatedAt", $UpdatedAt)
    }

    & powershell -NoProfile -ExecutionPolicy Bypass -File $SetWorkflowState @args | Out-Host
}

function Get-WorkflowStateSignature {
    if (-not (Test-Path $WorkflowStateFile)) {
        return ""
    }

    $item = Get-Item -LiteralPath $WorkflowStateFile
    return "$($item.LastWriteTimeUtc.Ticks):$($item.Length)"
}

function Read-WorkflowAdapterState {
    if (-not (Test-Path $WorkflowAdapterStateFile)) {
        return $null
    }

    try {
        $raw = Get-Content -Path $WorkflowAdapterStateFile -Raw
        if (-not $raw.Trim()) {
            return $null
        }
        return $raw | ConvertFrom-Json
    } catch {
        return $null
    }
}

function Wait-WorkflowAdapterSync {
    param([int]$TimeoutMs = 3000)

    $expectedSignature = Get-WorkflowStateSignature
    if (-not $expectedSignature) {
        return $false
    }

    $deadline = (Get-Date).AddMilliseconds($TimeoutMs)
    while ((Get-Date) -lt $deadline) {
        $adapterState = Read-WorkflowAdapterState
        if ($adapterState -and $adapterState.last_signature -eq $expectedSignature) {
            return $true
        }
        Start-Sleep -Milliseconds 100
    }

    return $false
}

function Parse-EventLine {
    param([string]$Line)

    $trimmed = $Line.Trim()
    if (-not $trimmed) {
        return $null
    }

    $json = $trimmed | ConvertFrom-Json
    $phaseRaw = Get-JsonStringProperty -Object $json -Names @("phase", "status", "state", "event", "action")
    if (-not $phaseRaw) {
        throw "Workflow event line needs phase/status/state/event/action."
    }

    $phase = Get-NormalizedPhase -Value $phaseRaw
    if (-not @("thinking", "touch", "speaking", "success", "error", "idle").Contains($phase)) {
        throw "Unsupported workflow event phase '$phaseRaw'."
    }

    $taskId = Get-JsonStringProperty -Object $json -Names @("task_id", "id", "session_id", "workflow_id", "job_id")
    $note = Get-JsonStringProperty -Object $json -Names @("note", "message", "text", "title", "summary")
    $source = Get-JsonStringProperty -Object $json -Names @("source", "from")
    $updatedAt = Get-JsonStringProperty -Object $json -Names @("updated_at", "timestamp", "time")

    if (-not $source) {
        $source = "event-log"
    }

    return [pscustomobject]@{
        phase = $phase
        task_id = $taskId
        note = $note
        source = $source
        updated_at = $updatedAt
    }
}

function Process-EventsOnce {
    $state = Read-State
    $lines = Read-EventLines
    $lineCount = $lines.Count
    $startIndex = if ($state.last_line_count -gt $lineCount) { 0 } else { [int]$state.last_line_count }
    $processed = 0
    $failed = 0

    for ($i = $startIndex; $i -lt $lineCount; $i++) {
        $lineNumber = $i + 1
        $line = $lines[$i]
        try {
            $event = Parse-EventLine -Line $line
            if ($null -eq $event) {
                Write-State -LineCount $lineNumber -Result "skipped" -Detail "Line $lineNumber is empty."
                continue
            }

            Invoke-WorkflowEvent -Phase $event.phase -Note $event.note -TaskId $event.task_id -Source $event.source -UpdatedAt $event.updated_at
            [void](Wait-WorkflowAdapterSync)
            Write-State -LineCount $lineNumber -Result "ok" -Phase $event.phase -TaskId $event.task_id
            Write-Host "Processed workflow event line ${lineNumber}: $($event.phase)"
            $processed++
        } catch {
            if ($lineNumber -eq $lineCount) {
                Write-State -LineCount ($lineNumber - 1) -Result "pending" -Detail "Line ${lineNumber} is not complete yet."
                Write-Host "Workflow event line $lineNumber is incomplete; will retry."
                break
            }
            Write-State -LineCount $lineNumber -Result "failed" -Detail "Line ${lineNumber}: $($_.Exception.Message)"
            Write-Host "Workflow event line $lineNumber failed:"
            Write-Host $_.Exception.Message
            $failed++
        }
    }

    return [pscustomobject]@{
        processed = $processed
        failed = $failed
        total_lines = $lineCount
        processed_lines = $lineCount
    }
}

if (-not (Test-Path $SetWorkflowState)) {
    throw "Cannot find set_workflow_state.ps1: $SetWorkflowState"
}

Ensure-EventsFile

switch ($Mode) {
    "status" {
        $state = Read-State
        $lines = Read-EventLines
        $processedLines = if ($state.last_line_count -ne $null) { [int]$state.last_line_count } else { 0 }
        $pending = [Math]::Max(0, $lines.Count - $processedLines)
        Write-Host "Buddy workflow event adapter status"
        Write-Host "Events file:   $EventsFile"
        Write-Host "State file:    $StateFile"
        Write-Host "Poll:          ${PollMs}ms"
        Write-Host "Line count:    $($lines.Count)"
        Write-Host "Processed:     $processedLines"
        Write-Host "Pending:       $pending"
        Write-Host "Last result:   $($state.last_result)"
        Write-Host "Last phase:    $($state.last_phase)"
        Write-Host "Last task ID:  $($state.last_task_id)"
        Write-Host "Last detail:   $($state.last_detail)"
        Write-Host "Last time:     $($state.last_processed_at)"
        if ($createdNew) {
            $mutex.ReleaseMutex() | Out-Null
            $mutex.Dispose()
        }
        exit 0
    }

    "once" {
        try {
            $result = Process-EventsOnce
            Write-Host "Processed $($result.processed) workflow event(s), failed $($result.failed)."
        } finally {
            if ($createdNew) {
                $mutex.ReleaseMutex() | Out-Null
                $mutex.Dispose()
            }
        }
        exit 0
    }
}

Write-Host "Buddy workflow event adapter"
Write-Host "Events file: $EventsFile"
Write-Host "State file:  $StateFile"
Write-Host "Mode:        watch"
Write-Host "Poll:        ${PollMs}ms"
Write-Host ""
Write-Host "Append NDJSON lines like:"
Write-Host '  {"phase":"thinking","task_id":"task-001","note":"starting"}'
Write-Host '  {"phase":"touch","task_id":"task-001","note":"heartbeat"}'
Write-Host '  {"phase":"success","task_id":"task-001","note":"done"}'
Write-Host ""
Write-Host "Press Ctrl+C to stop."
Write-Host ""

try {
    while ($true) {
        Process-EventsOnce | Out-Null
        Start-Sleep -Milliseconds $PollMs
    }
} finally {
    if ($createdNew) {
        $mutex.ReleaseMutex() | Out-Null
        $mutex.Dispose()
    }
}
