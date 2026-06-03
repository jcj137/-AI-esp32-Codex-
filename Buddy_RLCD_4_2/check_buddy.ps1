$ErrorActionPreference = "Continue"

$Root = $PSScriptRoot
$RequiredFiles = @(
    "Buddy_RLCD_4_2.ino",
    "ui_buddy.cpp",
    "ui_buddy.h",
    "buddy_config.ps1",
    "mosquitto_buddy.conf",
    "start_buddy.bat",
    "start_web_buddy.bat",
    "stop_buddy.bat",
    "stop_buddy.ps1",
    "restart_buddy.bat",
    "ensure_buddy.bat",
    "ensure_buddy.ps1",
    "buddy_daemon.bat",
    "send_state.bat",
    "buddy_state.txt",
    "buddy_cli.bat",
    "buddy_cli.ps1",
    "buddy_menu.bat",
    "buddy_event.bat",
    "buddy_event.ps1",
    "buddy_inbox.bat",
    "buddy_inbox.ps1",
    "buddy_workflow_adapter.bat",
    "buddy_workflow_adapter.ps1",
    "buddy_workflow_events.bat",
    "buddy_workflow_events.ps1",
    "append_workflow_event.bat",
    "append_workflow_event.ps1",
    "buddy_text_markers.bat",
    "buddy_text_markers.ps1",
    "append_text_marker.bat",
    "append_text_marker.ps1",
    "buddy_state_guard.bat",
    "buddy_state_guard.ps1",
    "buddy_marker_client.py",
    "demo_python_tool_with_buddy.py",
    "demo_python_tool_with_buddy.bat",
    "local_ai_workflow_demo.py",
    "local_ai_workflow_demo.bat",
    "local_ai_workflow_fail_demo.bat",
    "local_ai_workflow_readme.md",
    "desktop_ai_adapter_template.py",
    "desktop_ai_adapter_template.bat",
    "desktop_ai_adapter_template_readme.md",
    "desktop_ai_provider_status.bat",
    "desktop_ai_claude_preview.bat",
    "desktop_ai_codex_preview.bat",
    "desktop_ai_claude_smoke.bat",
    "desktop_ai_codex_smoke.bat",
    "desktop_ai_last_result.bat",
    "desktop_ai_last_result.ps1",
    "desktop_ai_last_result.json",
    "buddy_tool_template.ps1",
    "buddy_tool_template.bat",
    "set_workflow_state.bat",
    "set_workflow_state.ps1",
    "demo_ai_events.bat",
    "buddy_session.bat",
    "buddy_session.ps1",
    "buddy_session_report.bat",
    "buddy_session_report.ps1",
    "demo_session.bat",
    "buddy_http_server.bat",
    "buddy_http_server.ps1",
    "send_http_state.bat",
    "open_control_panel.bat",
    "run_with_buddy.bat",
    "run_with_buddy.ps1",
    "demo_command_session.bat",
    "buddy_task_runner.bat",
    "buddy_task_runner.ps1",
    "demo_task_runner.bat",
    "submit_buddy_task.bat",
    "submit_buddy_task.ps1",
    "demo_workflow_adapter.bat",
    "demo_workflow_events.bat",
    "demo_text_markers.bat",
    "buddy_task_drafts.bat",
    "buddy_task_drafts.ps1",
    "buddy_session_guard.bat",
    "buddy_session_guard.ps1",
    "buddy_status.bat",
    "monitor_buddy.bat",
    "buddy_health.bat",
    "buddy_health.ps1",
    "buddy_cleanup.bat",
    "buddy_cleanup.ps1",
    "firmware_upload_preflight.bat",
    "firmware_upload_preflight.ps1",
    "buddy_regression_test.bat",
    "buddy_regression_test.ps1",
    "buddy_diagnostic_report.bat",
    "buddy_diagnostic_report.ps1",
    "buddy_doctor.bat",
    "buddy_doctor.ps1",
    "buddy_snapshot.bat",
    "buddy_snapshot.ps1",
    "check_ip_config.bat",
    "check_ip_config.ps1",
    "update_mqtt_host_to_current_ip.bat",
    "update_mqtt_host_to_current_ip.ps1",
    "install_startup_shortcut.bat",
    "install_startup_shortcut.ps1",
    "uninstall_startup_shortcut.bat",
    "uninstall_startup_shortcut.ps1",
    "beginner_menu_readme.md",
    "daily_use_checklist.md",
    "handoff_summary.md",
    "idle.bat",
    "thinking.bat",
    "happy.bat",
    "sad.bat",
    "speaking.bat",
    "error.bat"
)

function Write-Check {
    param(
        [string]$Name,
        [bool]$Ok,
        [string]$Detail = ""
    )

    $mark = if ($Ok) { "OK " } else { "BAD" }
    if ($Detail) {
        Write-Host "[$mark] $Name - $Detail"
    } else {
        Write-Host "[$mark] $Name"
    }
}

function Write-Info {
    param(
        [string]$Name,
        [string]$Detail = ""
    )

    if ($Detail) {
        Write-Host "[INFO] $Name - $Detail"
    } else {
        Write-Host "[INFO] $Name"
    }
}

function Get-RunningScriptProcess {
    param([string]$Pattern)

    $currentProcessId = $PID
    $currentProcess = Get-CimInstance Win32_Process -Filter "ProcessId = $currentProcessId" -ErrorAction SilentlyContinue
    $parentProcessId = if ($currentProcess) { $currentProcess.ParentProcessId } else { -1 }

    return Get-CimInstance Win32_Process -ErrorAction SilentlyContinue |
        Where-Object {
            $_.Name -match '^(powershell|pwsh)(\.exe)?$' -and
            $_.ProcessId -ne $currentProcessId -and
            $_.ProcessId -ne $parentProcessId -and
            $_.CommandLine -and
            $_.CommandLine -like $Pattern
        } |
        Select-Object -First 1
}

Write-Host "Buddy project check"
Write-Host "Project: $Root"
Write-Host ""

foreach ($file in $RequiredFiles) {
    $path = Join-Path $Root $file
    Write-Check "File $file" (Test-Path $path)
}

Write-Host ""

if (Test-Path "$PSScriptRoot\buddy_config.ps1") {
    . "$PSScriptRoot\buddy_config.ps1"
}

$mosquitto = if ($BuddyMosquittoExe) { $BuddyMosquittoExe } else { "C:\Program Files\mosquitto\mosquitto.exe" }
$pub = if ($BuddyMosquittoPubExe) { $BuddyMosquittoPubExe } else { "C:\Program Files\mosquitto\mosquitto_pub.exe" }
$sub = if ($BuddyMosquittoSubExe) { $BuddyMosquittoSubExe } else { "C:\Program Files\mosquitto\mosquitto_sub.exe" }
Write-Check "Mosquitto broker" (Test-Path $mosquitto) $mosquitto
Write-Check "Mosquitto publisher" (Test-Path $pub) $pub
Write-Check "Mosquitto subscriber" (Test-Path $sub) $sub

$mqttPort = if ($BuddyMqttPort) { $BuddyMqttPort } else { 1884 }
$mqtt = Get-NetTCPConnection -LocalPort $mqttPort -ErrorAction SilentlyContinue |
    Where-Object { $_.State -eq "Listen" } |
    Select-Object -First 1
Write-Check "MQTT port $mqttPort listening" ($null -ne $mqtt) $(if ($mqtt) { "PID $($mqtt.OwningProcess)" } else { "run buddy_daemon.bat" })

$wifi = Get-NetIPConfiguration |
    Where-Object { $_.IPv4Address -and $_.NetAdapter.Status -eq "Up" -and $_.InterfaceAlias -match "WLAN|Wi-Fi" } |
    Select-Object -First 1
Write-Check "Wi-Fi adapter has IPv4" ($null -ne $wifi) $(if ($wifi) { $wifi.IPv4Address.IPAddress } else { "check Windows Wi-Fi" })

$startupShortcut = Join-Path ([Environment]::GetFolderPath("Startup")) "ESP32 Desktop Buddy.lnk"
if (Test-Path $startupShortcut) {
    Write-Check "Windows startup shortcut installed" $true $startupShortcut
} else {
    Write-Info "Windows startup shortcut installed" "optional: run install_startup_shortcut.bat"
}

$inboxDir = if ($BuddyInboxDir) { $BuddyInboxDir } else { Join-Path $Root "buddy_inbox" }
$pendingInboxCount = if (Test-Path $inboxDir) { @(Get-ChildItem -Path $inboxDir -File -Filter *.json -ErrorAction SilentlyContinue).Count } else { 0 }
Write-Info "Buddy inbox pending files" "$pendingInboxCount in $inboxDir"

$workflowStateFile = if ($BuddyWorkflowStateFile) { $BuddyWorkflowStateFile } else { Join-Path $Root "buddy_workflow_state.json" }
if (Test-Path $workflowStateFile) {
    Write-Info "Buddy workflow state file" $workflowStateFile
} else {
    Write-Info "Buddy workflow state file" "optional until workflow adapter is used"
}

$workflowEventsFile = if ($BuddyWorkflowEventsFile) { $BuddyWorkflowEventsFile } else { Join-Path $Root "buddy_workflow_events.ndjson" }
if (Test-Path $workflowEventsFile) {
    Write-Info "Buddy workflow event log" $workflowEventsFile
} else {
    Write-Info "Buddy workflow event log" "optional until workflow event adapter is used"
}

$textMarkersFile = if ($BuddyTextMarkersFile) { $BuddyTextMarkersFile } else { Join-Path $Root "buddy_agent_log.txt" }
if (Test-Path $textMarkersFile) {
    Write-Info "Buddy text marker log" $textMarkersFile
} else {
    Write-Info "Buddy text marker log" "optional until text marker adapter is used"
}

$taskDir = if ($BuddyTaskDir) { $BuddyTaskDir } else { Join-Path $Root "buddy_tasks" }
$pendingTaskCount = if (Test-Path $taskDir) { @(Get-ChildItem -Path $taskDir -File -Filter *.json -ErrorAction SilentlyContinue).Count } else { 0 }
Write-Info "Buddy task pending files" "$pendingTaskCount in $taskDir"

$draftDir = if ($BuddyDraftDir) { $BuddyDraftDir } else { Join-Path $Root "buddy_task_drafts" }
$pendingDraftCount = if (Test-Path $draftDir) { @(Get-ChildItem -Path $draftDir -File -ErrorAction SilentlyContinue | Where-Object { $_.Extension -in @(".txt", ".md") -and $_.Name -ne "README.txt" }).Count } else { 0 }
Write-Info "Buddy task draft pending files" "$pendingDraftCount in $draftDir"

$guardProcess = Get-RunningScriptProcess -Pattern "*buddy_session_guard.ps1*"
if ($guardProcess) {
    Write-Check "Buddy session guard running" $true "PID $($guardProcess.ProcessId)"
} else {
    Write-Info "Buddy session guard running" "starts with buddy_daemon.bat"
}

$workflowProcess = Get-RunningScriptProcess -Pattern "*buddy_workflow_adapter.ps1*"
if ($workflowProcess) {
    Write-Check "Buddy workflow adapter running" $true "PID $($workflowProcess.ProcessId)"
} else {
    Write-Info "Buddy workflow adapter running" "starts with buddy_daemon.bat"
}

$workflowEventsProcess = Get-RunningScriptProcess -Pattern "*buddy_workflow_events.ps1*"
if ($workflowEventsProcess) {
    Write-Check "Buddy workflow event adapter running" $true "PID $($workflowEventsProcess.ProcessId)"
} else {
    Write-Info "Buddy workflow event adapter running" "starts with buddy_daemon.bat"
}

$textMarkersProcess = Get-RunningScriptProcess -Pattern "*buddy_text_markers.ps1*"
if ($textMarkersProcess) {
    Write-Check "Buddy text marker adapter running" $true "PID $($textMarkersProcess.ProcessId)"
} else {
    Write-Info "Buddy text marker adapter running" "starts with buddy_daemon.bat"
}

$stateGuardProcess = Get-RunningScriptProcess -Pattern "*buddy_state_guard.ps1*"
if ($stateGuardProcess) {
    Write-Check "Buddy state guard running" $true "PID $($stateGuardProcess.ProcessId)"
} else {
    Write-Info "Buddy state guard running" "starts with buddy_daemon.bat"
}

$inoPath = Join-Path $Root "Buddy_RLCD_4_2.ino"
if ((Test-Path $inoPath) -and $wifi) {
    $ino = Get-Content -Path $inoPath -Raw
    $match = [regex]::Match($ino, 'static\s+const\s+char\s+\*MQTT_HOST\s*=\s*"([^"]+)"')
    if ($match.Success) {
        $configuredHost = $match.Groups[1].Value
        $currentIp = $wifi.IPv4Address.IPAddress
        Write-Check "Arduino MQTT_HOST matches Wi-Fi IP" ($configuredHost -eq $currentIp) "MQTT_HOST=$configuredHost CurrentIP=$currentIp"
    } else {
        Write-Check "Arduino MQTT_HOST matches Wi-Fi IP" $false "cannot find MQTT_HOST"
    }
}

Write-Host ""
Write-Host "Quick state test:"
Write-Host "  .\send_state.bat happy"
Write-Host "  .\send_state.bat thinking"
Write-Host ""
Write-Host "Auto repair:"
Write-Host "  .\ensure_buddy.bat"
