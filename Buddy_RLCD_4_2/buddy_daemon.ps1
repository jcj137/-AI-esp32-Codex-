param(
    [int]$MqttPort = 1884,
    [string]$MqttHost = "127.0.0.1",
    [string]$Topic = "buddy/state"
)

$ErrorActionPreference = "Stop"

$Root = $PSScriptRoot
if (Test-Path "$PSScriptRoot\buddy_config.ps1") {
    . "$PSScriptRoot\buddy_config.ps1"
    if ($MqttHost -eq "127.0.0.1") { $MqttHost = $BuddyMqttHost }
    if ($MqttPort -eq 1884) { $MqttPort = $BuddyMqttPort }
    if ($Topic -eq "buddy/state") { $Topic = $BuddyMqttTopicState }
}

$Mosquitto = if ($BuddyMosquittoExe) { $BuddyMosquittoExe } else { "C:\Program Files\mosquitto\mosquitto.exe" }
$MosquittoConf = if ($BuddyMosquittoConf) { $BuddyMosquittoConf } else { Join-Path $Root "mosquitto_buddy.conf" }
$Bridge = Join-Path $Root "buddy_bridge.ps1"
$InboxAdapter = Join-Path $Root "buddy_inbox.ps1"
$WorkflowAdapter = Join-Path $Root "buddy_workflow_adapter.ps1"
$WorkflowEventsAdapter = Join-Path $Root "buddy_workflow_events.ps1"
$TextMarkersAdapter = Join-Path $Root "buddy_text_markers.ps1"
$StateGuard = Join-Path $Root "buddy_state_guard.ps1"
$SessionGuard = Join-Path $Root "buddy_session_guard.ps1"

function Test-TcpPort {
    param(
        [string]$HostName,
        [int]$Port
    )

    try {
        $client = New-Object System.Net.Sockets.TcpClient
        $iar = $client.BeginConnect($HostName, $Port, $null, $null)
        $connected = $iar.AsyncWaitHandle.WaitOne(1000, $false)
        if ($connected) {
            $client.EndConnect($iar)
        }
        $client.Close()
        return $connected
    } catch {
        return $false
    }
}

Write-Host "Buddy daemon"
Write-Host "Project: $Root"
Write-Host "MQTT: $MqttHost`:$MqttPort / $Topic"
Write-Host ""

if (-not (Test-Path $Mosquitto)) {
    throw "Cannot find Mosquitto. Expected: $Mosquitto"
}

if (-not (Test-Path $MosquittoConf)) {
    throw "Cannot find config file: $MosquittoConf"
}

if (-not (Test-TcpPort -HostName $MqttHost -Port $MqttPort)) {
    Write-Host "MQTT is not reachable yet. Starting Mosquitto..."
    $out = Join-Path $Root "mosquitto_daemon.out.log"
    $err = Join-Path $Root "mosquitto_daemon.err.log"
    Start-Process -FilePath $Mosquitto -ArgumentList @("-c", $MosquittoConf, "-v") -WindowStyle Hidden -RedirectStandardOutput $out -RedirectStandardError $err
    Start-Sleep -Seconds 2
}

if (Test-TcpPort -HostName $MqttHost -Port $MqttPort) {
    Write-Host "MQTT is ready."
} else {
    Write-Host "MQTT did not become reachable."
    Write-Host "Check these logs:"
    Write-Host "  $(Join-Path $Root "mosquitto_daemon.out.log")"
    Write-Host "  $(Join-Path $Root "mosquitto_daemon.err.log")"
    throw "MQTT startup failed."
}

Write-Host ""
if (Test-Path $InboxAdapter) {
    Write-Host "Starting JSON inbox adapter."
    $inboxOut = Join-Path $Root "buddy_inbox.out.log"
    $inboxErr = Join-Path $Root "buddy_inbox.err.log"
    Start-Process -FilePath "powershell.exe" -ArgumentList @("-NoProfile", "-ExecutionPolicy", "Bypass", "-File", $InboxAdapter, "-Mode", "watch") -WindowStyle Hidden -RedirectStandardOutput $inboxOut -RedirectStandardError $inboxErr
    Start-Sleep -Milliseconds 500
}

Write-Host ""
if (Test-Path $WorkflowAdapter) {
    Write-Host "Starting workflow state adapter."
    $workflowOut = Join-Path $Root "buddy_workflow_adapter.out.log"
    $workflowErr = Join-Path $Root "buddy_workflow_adapter.err.log"
    Start-Process -FilePath "powershell.exe" -ArgumentList @("-NoProfile", "-ExecutionPolicy", "Bypass", "-File", $WorkflowAdapter, "-Mode", "watch") -WindowStyle Hidden -RedirectStandardOutput $workflowOut -RedirectStandardError $workflowErr
    Start-Sleep -Milliseconds 500
}

Write-Host ""
if (Test-Path $WorkflowEventsAdapter) {
    Write-Host "Starting workflow event stream adapter."
    $workflowEventsOut = Join-Path $Root "buddy_workflow_events.out.log"
    $workflowEventsErr = Join-Path $Root "buddy_workflow_events.err.log"
    Start-Process -FilePath "powershell.exe" -ArgumentList @("-NoProfile", "-ExecutionPolicy", "Bypass", "-File", $WorkflowEventsAdapter, "-Mode", "watch") -WindowStyle Hidden -RedirectStandardOutput $workflowEventsOut -RedirectStandardError $workflowEventsErr
    Start-Sleep -Milliseconds 500
}

Write-Host ""
if (Test-Path $TextMarkersAdapter) {
    Write-Host "Starting text marker adapter."
    $textMarkersOut = Join-Path $Root "buddy_text_markers.out.log"
    $textMarkersErr = Join-Path $Root "buddy_text_markers.err.log"
    Start-Process -FilePath "powershell.exe" -ArgumentList @("-NoProfile", "-ExecutionPolicy", "Bypass", "-File", $TextMarkersAdapter, "-Mode", "watch") -WindowStyle Hidden -RedirectStandardOutput $textMarkersOut -RedirectStandardError $textMarkersErr
    Start-Sleep -Milliseconds 500
}

Write-Host ""
if (Test-Path $StateGuard) {
    Write-Host "Starting state guard."
    $stateGuardOut = Join-Path $Root "buddy_state_guard.out.log"
    $stateGuardErr = Join-Path $Root "buddy_state_guard.err.log"
    Start-Process -FilePath "powershell.exe" -ArgumentList @("-NoProfile", "-ExecutionPolicy", "Bypass", "-File", $StateGuard, "-Mode", "watch") -WindowStyle Hidden -RedirectStandardOutput $stateGuardOut -RedirectStandardError $stateGuardErr
    Start-Sleep -Milliseconds 500
}

Write-Host ""
if (Test-Path $SessionGuard) {
    Write-Host "Starting session guard."
    $guardOut = Join-Path $Root "buddy_session_guard.out.log"
    $guardErr = Join-Path $Root "buddy_session_guard.err.log"
    Start-Process -FilePath "powershell.exe" -ArgumentList @("-NoProfile", "-ExecutionPolicy", "Bypass", "-File", $SessionGuard, "-Mode", "watch") -WindowStyle Hidden -RedirectStandardOutput $guardOut -RedirectStandardError $guardErr
    Start-Sleep -Milliseconds 500
}

Write-Host ""
Write-Host "Starting file-to-MQTT bridge."
Write-Host "Keep this window open while using the ESP32 buddy."
Write-Host "Change buddy_state.txt or run set_buddy_state.ps1 to update the screen."
Write-Host "External tools can also drop JSON files into buddy_inbox."
Write-Host "Or update buddy_workflow_state.json for workflow-style integration."
Write-Host "Or append lines to buddy_workflow_events.ndjson for append-only workflow integration."
Write-Host "Or append [buddy:*] text markers to buddy_agent_log.txt for plain-log integration."
Write-Host "Terminal states happy/error/sad will return to idle automatically."
Write-Host ""

& powershell -NoProfile -ExecutionPolicy Bypass -File $Bridge -MqttHost $MqttHost -MqttPort $MqttPort -Topic $Topic
