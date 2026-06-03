param(
    [switch]$Json
)

$ErrorActionPreference = "Continue"

$Root = $PSScriptRoot
if (Test-Path "$PSScriptRoot\buddy_config.ps1") {
    . "$PSScriptRoot\buddy_config.ps1"
}

$StateFile = if ($BuddyStateFile) { $BuddyStateFile } else { Join-Path $Root "buddy_state.txt" }
$CurrentSessionFile = if ($BuddySessionCurrentFile) { $BuddySessionCurrentFile } else { Join-Path $Root "buddy_current_session.json" }
$MqttPort = if ($BuddyMqttPort) { $BuddyMqttPort } else { 1884 }
$InboxDir = if ($BuddyInboxDir) { $BuddyInboxDir } else { Join-Path $Root "buddy_inbox" }
$TaskDir = if ($BuddyTaskDir) { $BuddyTaskDir } else { Join-Path $Root "buddy_tasks" }
$DraftDir = if ($BuddyDraftDir) { $BuddyDraftDir } else { Join-Path $Root "buddy_task_drafts" }
$WorkflowStateFile = if ($BuddyWorkflowStateFile) { $BuddyWorkflowStateFile } else { Join-Path $Root "buddy_workflow_state.json" }
$WorkflowEventsFile = if ($BuddyWorkflowEventsFile) { $BuddyWorkflowEventsFile } else { Join-Path $Root "buddy_workflow_events.ndjson" }
$WorkflowEventsStateFile = if ($BuddyWorkflowEventsAdapterStateFile) { $BuddyWorkflowEventsAdapterStateFile } else { Join-Path $Root "buddy_workflow_events_adapter_state.json" }
$TextMarkersFile = if ($BuddyTextMarkersFile) { $BuddyTextMarkersFile } else { Join-Path $Root "buddy_agent_log.txt" }
$TextMarkersStateFile = if ($BuddyTextMarkersAdapterStateFile) { $BuddyTextMarkersAdapterStateFile } else { Join-Path $Root "buddy_text_markers_adapter_state.json" }
$DesktopAiLastResultFile = if ($BuddyDesktopAiLastResultFile) { $BuddyDesktopAiLastResultFile } else { Join-Path $Root "desktop_ai_last_result.json" }

function Get-ProcessMatch {
    param([string]$Pattern)

    return Get-CimInstance Win32_Process -ErrorAction SilentlyContinue |
        Where-Object {
            $_.Name -match '^(powershell|pwsh)(\.exe)?$' -and
            $_.CommandLine -and
            $_.CommandLine -like $Pattern
        } |
        Select-Object -First 1
}

function Get-QueueCount {
    param(
        [string]$Path,
        [string[]]$Extensions,
        [string[]]$ExcludeNames = @()
    )

    if (-not (Test-Path $Path)) {
        return 0
    }

    return @(Get-ChildItem -Path $Path -File -ErrorAction SilentlyContinue |
        Where-Object { $Extensions.Contains($_.Extension.ToLowerInvariant()) -and -not $ExcludeNames.Contains($_.Name) }).Count
}

function Get-SessionDate {
    param([string]$Value)

    if (-not $Value) {
        return $null
    }

    try {
        return [datetime]::Parse($Value)
    } catch {
        return $null
    }
}

function Get-ElapsedSeconds {
    param([string]$Since)

    $dateValue = Get-SessionDate $Since
    if ($null -eq $dateValue) {
        return $null
    }

    return [math]::Round(((Get-Date) - $dateValue).TotalSeconds, 1)
}

function Read-ActiveSession {
    if (-not (Test-Path $CurrentSessionFile)) {
        return $null
    }

    $raw = Get-Content -Path $CurrentSessionFile -Raw
    if (-not $raw.Trim()) {
        return $null
    }

    try {
        return $raw | ConvertFrom-Json
    } catch {
        return [pscustomobject]@{
            id = "invalid"
            phase = "invalid"
            note = $_.Exception.Message
        }
    }
}

function Read-WorkflowState {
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
        return [pscustomobject]@{
            phase = "invalid"
            note = $_.Exception.Message
        }
    }
}

function Get-FileLineCount {
    param([string]$Path)

    if (-not (Test-Path $Path)) {
        return 0
    }

    return @(Get-Content -Path $Path -ErrorAction SilentlyContinue).Count
}

function Read-WorkflowEventsState {
    if (-not (Test-Path $WorkflowEventsStateFile)) {
        return $null
    }

    try {
        $raw = Get-Content -Path $WorkflowEventsStateFile -Raw
        if (-not $raw.Trim()) {
            return $null
        }
        return $raw | ConvertFrom-Json
    } catch {
        return [pscustomobject]@{
            last_result = "invalid"
            detail = $_.Exception.Message
        }
    }
}

function Read-TextMarkersState {
    if (-not (Test-Path $TextMarkersStateFile)) {
        return $null
    }

    try {
        $raw = Get-Content -Path $TextMarkersStateFile -Raw
        if (-not $raw.Trim()) {
            return $null
        }
        return $raw | ConvertFrom-Json
    } catch {
        return [pscustomobject]@{
            last_result = "invalid"
            detail = $_.Exception.Message
        }
    }
}

function Read-DesktopAiLastResult {
    if (-not (Test-Path $DesktopAiLastResultFile)) {
        return $null
    }

    try {
        $raw = Get-Content -Path $DesktopAiLastResultFile -Raw
        if (-not $raw.Trim()) {
            return $null
        }
        return $raw | ConvertFrom-Json
    } catch {
        return [pscustomobject]@{
            provider = "invalid"
            ok = $false
            output = $_.Exception.Message
        }
    }
}

$state = if (Test-Path $StateFile) { (Get-Content -Path $StateFile -Raw).Trim() } else { "missing" }
$mqtt = Get-NetTCPConnection -LocalPort $MqttPort -State Listen -ErrorAction SilentlyContinue | Select-Object -First 1
$bridge = Get-ProcessMatch -Pattern "*buddy_bridge.ps1*"
$daemon = Get-ProcessMatch -Pattern "*buddy_daemon.ps1*"
$http = Get-ProcessMatch -Pattern "*buddy_http_server.ps1*"
$inbox = Get-ProcessMatch -Pattern "*buddy_inbox.ps1*"
$workflowAdapter = Get-ProcessMatch -Pattern "*buddy_workflow_adapter.ps1*"
$workflowEvents = Get-ProcessMatch -Pattern "*buddy_workflow_events.ps1*"
$textMarkers = Get-ProcessMatch -Pattern "*buddy_text_markers.ps1*"
$stateGuard = Get-ProcessMatch -Pattern "*buddy_state_guard.ps1*"
$taskRunner = Get-ProcessMatch -Pattern "*buddy_task_runner.ps1*"
$draftRunner = Get-ProcessMatch -Pattern "*buddy_task_drafts.ps1*"
$guard = Get-ProcessMatch -Pattern "*buddy_session_guard.ps1*"
$activeSession = Read-ActiveSession
$workflowState = Read-WorkflowState
$workflowEventsState = Read-WorkflowEventsState
$workflowEventLines = Get-FileLineCount -Path $WorkflowEventsFile
$textMarkersState = Read-TextMarkersState
$textMarkerLines = Get-FileLineCount -Path $TextMarkersFile
$desktopAiLastResult = Read-DesktopAiLastResult

$health = [pscustomobject]@{
    project = $Root
    generated_at = (Get-Date).ToString("s")
    state = $state
    mqtt = [pscustomobject]@{
        port = $MqttPort
        listening = [bool]$mqtt
        pid = if ($mqtt) { $mqtt.OwningProcess } else { $null }
    }
    services = [pscustomobject]@{
        daemon = [bool]$daemon
        bridge = [bool]$bridge
        http = [bool]$http
        inbox = [bool]$inbox
        workflow_adapter = [bool]$workflowAdapter
        workflow_events = [bool]$workflowEvents
        text_markers = [bool]$textMarkers
        state_guard = [bool]$stateGuard
        task_runner = [bool]$taskRunner
        draft_runner = [bool]$draftRunner
        session_guard = [bool]$guard
    }
    queues = [pscustomobject]@{
        inbox = Get-QueueCount -Path $InboxDir -Extensions @(".json")
        tasks = Get-QueueCount -Path $TaskDir -Extensions @(".json") -ExcludeNames @("README.txt")
        drafts = Get-QueueCount -Path $DraftDir -Extensions @(".txt", ".md") -ExcludeNames @("README.txt")
    }
    workflow_file = [pscustomobject]@{
        path = $WorkflowStateFile
        exists = [bool](Test-Path $WorkflowStateFile)
        phase = if ($workflowState) { $workflowState.phase } else { $null }
        task_id = if ($workflowState) { $workflowState.task_id } else { $null }
        updated_at = if ($workflowState) { $workflowState.updated_at } else { $null }
        note = if ($workflowState) { $workflowState.note } else { $null }
    }
    workflow_events_file = [pscustomobject]@{
        path = $WorkflowEventsFile
        exists = [bool](Test-Path $WorkflowEventsFile)
        lines = $workflowEventLines
        processed_lines = if ($workflowEventsState -and $workflowEventsState.last_line_count -ne $null) { [int]$workflowEventsState.last_line_count } else { 0 }
        pending_lines = [Math]::Max(0, $workflowEventLines - $(if ($workflowEventsState -and $workflowEventsState.last_line_count -ne $null) { [int]$workflowEventsState.last_line_count } else { 0 }))
        last_phase = if ($workflowEventsState) { $workflowEventsState.last_phase } else { $null }
        last_task_id = if ($workflowEventsState) { $workflowEventsState.last_task_id } else { $null }
        last_result = if ($workflowEventsState) { $workflowEventsState.last_result } else { $null }
    }
    text_markers_file = [pscustomobject]@{
        path = $TextMarkersFile
        exists = [bool](Test-Path $TextMarkersFile)
        lines = $textMarkerLines
        processed_lines = if ($textMarkersState -and $textMarkersState.last_line_count -ne $null) { [int]$textMarkersState.last_line_count } else { 0 }
        pending_lines = [Math]::Max(0, $textMarkerLines - $(if ($textMarkersState -and $textMarkersState.last_line_count -ne $null) { [int]$textMarkersState.last_line_count } else { 0 }))
        last_marker = if ($textMarkersState) { $textMarkersState.last_marker } else { $null }
        last_phase = if ($textMarkersState) { $textMarkersState.last_phase } else { $null }
        last_result = if ($textMarkersState) { $textMarkersState.last_result } else { $null }
    }
    desktop_ai = [pscustomobject]@{
        path = $DesktopAiLastResultFile
        exists = [bool](Test-Path $DesktopAiLastResultFile)
        provider = if ($desktopAiLastResult) { $desktopAiLastResult.provider } else { $null }
        ok = if ($desktopAiLastResult) { $desktopAiLastResult.ok } else { $null }
        ended_at = if ($desktopAiLastResult) { $desktopAiLastResult.ended_at } else { $null }
        elapsed_seconds = if ($desktopAiLastResult) { $desktopAiLastResult.elapsed_seconds } else { $null }
        output = if ($desktopAiLastResult) { $desktopAiLastResult.output } else { $null }
    }
    active_session = if ($activeSession) {
        [pscustomobject]@{
            id = $activeSession.id
            phase = $activeSession.phase
            started_at = $activeSession.started_at
            updated_at = $activeSession.updated_at
            runtime_seconds = Get-ElapsedSeconds -Since $activeSession.started_at
            inactive_seconds = Get-ElapsedSeconds -Since $(if ($activeSession.updated_at) { $activeSession.updated_at } else { $activeSession.started_at })
            note = $activeSession.note
            last_update_note = $activeSession.last_update_note
        }
    } else {
        $null
    }
}

if ($Json) {
    $health | ConvertTo-Json -Depth 5
    exit 0
}

Write-Host "Buddy health"
Write-Host "Project: $($health.project)"
Write-Host "Generated: $($health.generated_at)"
Write-Host ""
Write-Host "State: $($health.state)"
Write-Host "MQTT ${MqttPort}: $(if ($health.mqtt.listening) { "listening, PID $($health.mqtt.pid)" } else { "not listening" })"
Write-Host ""
Write-Host "Services:"
Write-Host "  daemon:        $($health.services.daemon)"
Write-Host "  bridge:        $($health.services.bridge)"
Write-Host "  http:          $($health.services.http)"
Write-Host "  inbox:         $($health.services.inbox)"
Write-Host "  workflow:      $($health.services.workflow_adapter)"
Write-Host "  workflow log:  $($health.services.workflow_events)"
Write-Host "  text markers:  $($health.services.text_markers)"
Write-Host "  state guard:   $($health.services.state_guard)"
Write-Host "  task runner:   $($health.services.task_runner)"
Write-Host "  draft runner:  $($health.services.draft_runner)"
Write-Host "  session guard: $($health.services.session_guard)"
Write-Host ""
Write-Host "Queues:"
Write-Host "  inbox:  $($health.queues.inbox)"
Write-Host "  tasks:  $($health.queues.tasks)"
Write-Host "  drafts: $($health.queues.drafts)"
Write-Host ""
Write-Host "Workflow file:"
Write-Host "  exists:      $($health.workflow_file.exists)"
Write-Host "  phase:       $($health.workflow_file.phase)"
Write-Host "  task_id:     $($health.workflow_file.task_id)"
Write-Host "  updated_at:  $($health.workflow_file.updated_at)"
Write-Host "  note:        $($health.workflow_file.note)"
Write-Host ""
Write-Host "Workflow event log:"
Write-Host "  exists:      $($health.workflow_events_file.exists)"
Write-Host "  lines:       $($health.workflow_events_file.lines)"
Write-Host "  processed:   $($health.workflow_events_file.processed_lines)"
Write-Host "  pending:     $($health.workflow_events_file.pending_lines)"
Write-Host "  last_phase:  $($health.workflow_events_file.last_phase)"
Write-Host "  last_result: $($health.workflow_events_file.last_result)"
Write-Host ""
Write-Host "Text marker log:"
Write-Host "  exists:      $($health.text_markers_file.exists)"
Write-Host "  lines:       $($health.text_markers_file.lines)"
Write-Host "  processed:   $($health.text_markers_file.processed_lines)"
Write-Host "  pending:     $($health.text_markers_file.pending_lines)"
Write-Host "  last_marker: $($health.text_markers_file.last_marker)"
Write-Host "  last_phase:  $($health.text_markers_file.last_phase)"
Write-Host "  last_result: $($health.text_markers_file.last_result)"
Write-Host ""
Write-Host "Desktop AI last result:"
Write-Host "  exists:      $($health.desktop_ai.exists)"
Write-Host "  provider:    $($health.desktop_ai.provider)"
Write-Host "  ok:          $($health.desktop_ai.ok)"
Write-Host "  ended_at:    $($health.desktop_ai.ended_at)"
Write-Host "  elapsed_s:   $($health.desktop_ai.elapsed_seconds)"
Write-Host "  output:      $($health.desktop_ai.output)"
Write-Host ""
if ($health.active_session) {
    Write-Host "Active session:"
    Write-Host "  id:         $($health.active_session.id)"
    Write-Host "  phase:      $($health.active_session.phase)"
    Write-Host "  started_at: $($health.active_session.started_at)"
    Write-Host "  updated_at: $($health.active_session.updated_at)"
    Write-Host "  runtime_s:  $($health.active_session.runtime_seconds)"
    Write-Host "  idle_s:     $($health.active_session.inactive_seconds)"
    Write-Host "  note:       $($health.active_session.note)"
    Write-Host "  last_note:  $($health.active_session.last_update_note)"
} else {
    Write-Host "Active session: none"
}
