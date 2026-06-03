param(
    [ValidateSet("watch", "once", "status")]
    [string]$Mode = "watch",

    [int]$PollMs = 1000
)

$ErrorActionPreference = "Stop"

$Root = $PSScriptRoot
if (Test-Path "$PSScriptRoot\buddy_config.ps1") {
    . "$PSScriptRoot\buddy_config.ps1"
    if ($PollMs -eq 1000 -and $BuddyWorkflowAdapterPollMs) {
        $PollMs = $BuddyWorkflowAdapterPollMs
    }
}

$WorkflowFile = if ($BuddyWorkflowStateFile) { $BuddyWorkflowStateFile } else { Join-Path $Root "buddy_workflow_state.json" }
$AdapterStateFile = if ($BuddyWorkflowAdapterStateFile) { $BuddyWorkflowAdapterStateFile } else { Join-Path $Root "buddy_workflow_adapter_state.json" }
$SessionFile = if ($BuddySessionCurrentFile) { $BuddySessionCurrentFile } else { Join-Path $Root "buddy_current_session.json" }
$SessionScript = Join-Path $Root "buddy_session.ps1"
$MutexName = "Global\ESP32DesktopBuddyWorkflowAdapter"
$createdNew = $false
$mutex = New-Object System.Threading.Mutex($true, $MutexName, [ref]$createdNew)

if (($Mode -eq "watch") -and (-not $createdNew)) {
    Write-Host "Buddy workflow adapter is already running."
    Write-Host "Update $WorkflowFile to drive workflow sessions."
    exit 0
}

if (($Mode -eq "once") -and (-not $createdNew)) {
    Write-Host "Buddy workflow adapter is already running."
    Write-Host "Workflow file updates will be processed automatically."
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
    param([string]$Phase)

    switch ($Phase.Trim().ToLowerInvariant()) {
        "start" { return "thinking" }
        "thinking" { return "thinking" }
        "running" { return "thinking" }
        "working" { return "thinking" }
        "progress" { return "touch" }
        "touch" { return "touch" }
        "heartbeat" { return "touch" }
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
        default { return $Phase.Trim().ToLowerInvariant() }
    }
}

function Read-WorkflowDescriptor {
    if (-not (Test-Path $WorkflowFile)) {
        return $null
    }

    $raw = Get-Content -Path $WorkflowFile -Raw
    if (-not $raw.Trim()) {
        return $null
    }

    $json = $raw | ConvertFrom-Json
    $phaseRaw = Get-JsonStringProperty -Object $json -Names @("phase", "status", "state", "event", "action")
    if (-not $phaseRaw) {
        throw "Workflow file needs phase/status/state/event/action."
    }

    $phase = Get-NormalizedPhase -Phase $phaseRaw
    if (-not @("thinking", "touch", "speaking", "success", "error", "idle").Contains($phase)) {
        throw "Unsupported workflow phase '$phaseRaw'."
    }

    $taskId = Get-JsonStringProperty -Object $json -Names @("task_id", "id", "session_id", "workflow_id", "job_id")
    $note = Get-JsonStringProperty -Object $json -Names @("note", "message", "text", "title", "summary")
    $updatedAt = Get-JsonStringProperty -Object $json -Names @("updated_at", "timestamp", "time")
    $source = Get-JsonStringProperty -Object $json -Names @("source", "from")

    if (-not $updatedAt) {
        $updatedAt = (Get-Item -LiteralPath $WorkflowFile).LastWriteTime.ToString("s")
    }

    return [pscustomobject]@{
        phase = $phase
        task_id = $taskId
        note = $note
        updated_at = $updatedAt
        source = $source
    }
}

function Read-AdapterState {
    if (-not (Test-Path $AdapterStateFile)) {
        return [pscustomobject]@{
            last_signature = ""
            last_result = ""
            last_task_id = ""
            last_phase = ""
            last_note = ""
            last_updated_at = ""
            last_processed_at = ""
        }
    }

    $raw = Get-Content -Path $AdapterStateFile -Raw
    if (-not $raw.Trim()) {
        return [pscustomobject]@{
            last_signature = ""
            last_result = ""
            last_task_id = ""
            last_phase = ""
            last_note = ""
            last_updated_at = ""
            last_processed_at = ""
        }
    }

    return $raw | ConvertFrom-Json
}

function Write-AdapterState {
    param(
        [string]$Signature,
        [string]$Result,
        [object]$Descriptor,
        [string]$Detail = ""
    )

    Ensure-ParentDirectory -Path $AdapterStateFile
    $payload = [pscustomobject]@{
        last_signature = $Signature
        last_result = $Result
        last_task_id = if ($Descriptor) { $Descriptor.task_id } else { "" }
        last_phase = if ($Descriptor) { $Descriptor.phase } else { "" }
        last_note = if ($Descriptor) { $Descriptor.note } else { "" }
        last_updated_at = if ($Descriptor) { $Descriptor.updated_at } else { "" }
        last_processed_at = (Get-Date).ToString("s")
        detail = $Detail
    } | ConvertTo-Json -Depth 4

    $tmp = "$AdapterStateFile.tmp"
    for ($attempt = 1; $attempt -le 5; $attempt++) {
        try {
            $payload | Set-Content -Path $tmp -Encoding utf8 -ErrorAction Stop
            Move-Item -LiteralPath $tmp -Destination $AdapterStateFile -Force -ErrorAction Stop
            return
        } catch {
            Remove-Item -LiteralPath $tmp -Force -ErrorAction SilentlyContinue
            if ($attempt -eq 5) {
                throw
            }
            Start-Sleep -Milliseconds (100 * $attempt)
        }
    }
}

function Get-WorkflowSignature {
    if (-not (Test-Path $WorkflowFile)) {
        return ""
    }

    $item = Get-Item -LiteralPath $WorkflowFile
    return "$($item.LastWriteTimeUtc.Ticks):$($item.Length)"
}

function Read-CurrentSession {
    if (-not (Test-Path $SessionFile)) {
        return $null
    }

    $raw = Get-Content -Path $SessionFile -Raw
    if (-not $raw.Trim()) {
        return $null
    }

    return $raw | ConvertFrom-Json
}

function Invoke-SessionAction {
    param(
        [string]$Action,
        [string]$Note = ""
    )

    if ($Note) {
        & powershell -NoProfile -ExecutionPolicy Bypass -File $SessionScript $Action $Note | Out-Host
    } else {
        & powershell -NoProfile -ExecutionPolicy Bypass -File $SessionScript $Action | Out-Host
    }
}

function Get-WorkflowNote {
    param([object]$Descriptor)

    if ($Descriptor.note) {
        return $Descriptor.note
    }

    if ($Descriptor.task_id) {
        return "workflow task $($Descriptor.task_id)"
    }

    return "workflow $($Descriptor.phase)"
}

function Process-WorkflowFile {
    $signature = Get-WorkflowSignature
    if (-not $signature) {
        return $false
    }

    $state = Read-AdapterState
    if ($state.last_signature -eq $signature) {
        return $false
    }

    $descriptor = $null
    try {
        $descriptor = Read-WorkflowDescriptor
        if (-not $descriptor) {
            Write-AdapterState -Signature $signature -Result "skipped" -Descriptor $null -Detail "Workflow file is empty."
            return $false
        }

        $currentSession = Read-CurrentSession
        $sameTask = [bool]($descriptor.task_id -and $state.last_task_id -and $descriptor.task_id -eq $state.last_task_id)
        $note = Get-WorkflowNote -Descriptor $descriptor

        if ($currentSession -and $descriptor.task_id -and $state.last_task_id -and ($descriptor.task_id -ne $state.last_task_id) -and ($descriptor.phase -in @("thinking", "touch", "speaking"))) {
            Invoke-SessionAction -Action "error" -Note "workflow task replaced by $($descriptor.task_id)"
            $currentSession = $null
        }

        switch ($descriptor.phase) {
            "thinking" {
                if ($currentSession) {
                    Invoke-SessionAction -Action "touch" -Note $note
                } else {
                    Invoke-SessionAction -Action "start" -Note $note
                }
            }

            "touch" {
                if ($currentSession) {
                    Invoke-SessionAction -Action "touch" -Note $note
                } else {
                    Invoke-SessionAction -Action "start" -Note $note
                }
            }

            "speaking" {
                if (-not $currentSession) {
                    Invoke-SessionAction -Action "start" -Note $note
                    Start-Sleep -Milliseconds 100
                }

                if ($sameTask -and $state.last_phase -eq "speaking") {
                    Invoke-SessionAction -Action "touch" -Note $note
                } else {
                    Invoke-SessionAction -Action "speaking" -Note $note
                }
            }

            "success" {
                Invoke-SessionAction -Action "success" -Note $note
            }

            "error" {
                Invoke-SessionAction -Action "error" -Note $note
            }

            "idle" {
                Invoke-SessionAction -Action "idle" -Note $note
            }
        }

        Write-AdapterState -Signature $signature -Result "ok" -Descriptor $descriptor
        Write-Host "Processed workflow phase: $($descriptor.phase)"
        return $true
    } catch {
        Write-AdapterState -Signature $signature -Result "failed" -Descriptor $descriptor -Detail $_.Exception.Message
        Write-Host "Workflow adapter error:"
        Write-Host $_.Exception.Message
        return $false
    }
}

if (-not (Test-Path $SessionScript)) {
    throw "Cannot find buddy_session.ps1: $SessionScript"
}

switch ($Mode) {
    "status" {
        $descriptor = $null
        try {
            $descriptor = Read-WorkflowDescriptor
        } catch {
            Write-Host "Workflow file parse error:"
            Write-Host $_.Exception.Message
        }
        $state = Read-AdapterState
        Write-Host "Buddy workflow adapter status"
        Write-Host "Workflow file: $WorkflowFile"
        Write-Host "Adapter state:  $AdapterStateFile"
        Write-Host "Poll:          ${PollMs}ms"
        Write-Host "Exists:        $(Test-Path $WorkflowFile)"
        if ($descriptor) {
            Write-Host "Phase:         $($descriptor.phase)"
            Write-Host "Task ID:       $($descriptor.task_id)"
            Write-Host "Updated:       $($descriptor.updated_at)"
            Write-Host "Note:          $($descriptor.note)"
        }
        Write-Host "Last signature: $($state.last_signature)"
        Write-Host "Last result:    $($state.last_result)"
        Write-Host "Last phase:     $($state.last_phase)"
        Write-Host "Last task ID:   $($state.last_task_id)"
        Write-Host "Last processed: $($state.last_processed_at)"
        if ($createdNew) {
            $mutex.ReleaseMutex() | Out-Null
            $mutex.Dispose()
        }
        exit 0
    }

    "once" {
        try {
            Process-WorkflowFile | Out-Null
        } finally {
            if ($createdNew) {
                $mutex.ReleaseMutex() | Out-Null
                $mutex.Dispose()
            }
        }
        exit 0
    }
}

Write-Host "Buddy workflow adapter"
Write-Host "Workflow file: $WorkflowFile"
Write-Host "State file:    $AdapterStateFile"
Write-Host "Mode:          watch"
Write-Host "Poll:          ${PollMs}ms"
Write-Host ""
Write-Host "Update the workflow file with phase/task_id/note."
Write-Host "Examples:"
Write-Host '  {"phase":"thinking","task_id":"task-001","note":"starting"}'
Write-Host '  {"phase":"touch","task_id":"task-001","note":"heartbeat"}'
Write-Host '  {"phase":"success","task_id":"task-001","note":"done"}'
Write-Host ""
Write-Host "Press Ctrl+C to stop."
Write-Host ""

try {
    while ($true) {
        Process-WorkflowFile | Out-Null
        Start-Sleep -Milliseconds $PollMs
    }
} finally {
    if ($createdNew) {
        $mutex.ReleaseMutex() | Out-Null
        $mutex.Dispose()
    }
}
