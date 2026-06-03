$ErrorActionPreference = "Continue"

$Root = $PSScriptRoot
$currentProcessId = $PID
$currentProcess = Get-CimInstance Win32_Process -Filter "ProcessId = $currentProcessId" -ErrorAction SilentlyContinue
$parentProcessId = if ($currentProcess) { $currentProcess.ParentProcessId } else { -1 }

Write-Host "Stopping ESP32 Desktop Buddy desktop services..."
Write-Host ""

$bridgeProcesses = Get-CimInstance Win32_Process |
    Where-Object {
        $_.CommandLine -and
        $_.Name -match '^(powershell|pwsh)(\.exe)?$' -and
        $_.ProcessId -ne $currentProcessId -and
        $_.ProcessId -ne $parentProcessId -and
        ($_.CommandLine -like "*buddy_bridge.ps1*" -or
         $_.CommandLine -like "*buddy_daemon.ps1*" -or
         $_.CommandLine -like "*buddy_http_server.ps1*" -or
         $_.CommandLine -like "*buddy_inbox.ps1*" -or
         $_.CommandLine -like "*buddy_workflow_adapter.ps1*" -or
         $_.CommandLine -like "*buddy_workflow_events.ps1*" -or
         $_.CommandLine -like "*buddy_text_markers.ps1*" -or
         $_.CommandLine -like "*buddy_state_guard.ps1*" -or
         $_.CommandLine -like "*buddy_session_guard.ps1*")
    }

foreach ($proc in $bridgeProcesses) {
    Write-Host "Stopping PowerShell process PID $($proc.ProcessId)"
    Stop-Process -Id $proc.ProcessId -Force -ErrorAction SilentlyContinue
}

$mqttConnections = Get-NetTCPConnection -LocalPort 1884 -State Listen -ErrorAction SilentlyContinue
$mqttPids = @($mqttConnections | Select-Object -ExpandProperty OwningProcess -Unique)

foreach ($mqttPid in $mqttPids) {
    $proc = Get-Process -Id $mqttPid -ErrorAction SilentlyContinue
    if ($proc -and $proc.ProcessName -eq "mosquitto") {
        Write-Host "Stopping project Mosquitto PID $mqttPid"
        Stop-Process -Id $mqttPid -Force -ErrorAction SilentlyContinue
    }
}

Write-Host ""
Write-Host "Done. If Arduino IDE serial monitor is open, ESP32 may keep running but MQTT will show disconnected."
