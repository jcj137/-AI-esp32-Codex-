$ErrorActionPreference = "Stop"

$Root = $PSScriptRoot
if (Test-Path "$PSScriptRoot\buddy_config.ps1") {
    . "$PSScriptRoot\buddy_config.ps1"
}

$DaemonBat = Join-Path $Root "buddy_daemon.bat"
$HealthScript = Join-Path $Root "buddy_health.ps1"
$SetState = Join-Path $Root "set_buddy_state.ps1"
$mqttHost = if ($BuddyMqttHost) { $BuddyMqttHost } else { "127.0.0.1" }
$mqttPort = if ($BuddyMqttPort) { $BuddyMqttPort } else { 1884 }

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

function Get-BuddyHealth {
    if (-not (Test-Path $HealthScript)) {
        return $null
    }

    try {
        $raw = & powershell -NoProfile -ExecutionPolicy Bypass -File $HealthScript -Json
        return ($raw | Out-String | ConvertFrom-Json)
    } catch {
        Write-Host "Health check failed: $($_.Exception.Message)"
        return $null
    }
}

function Test-CoreServicesReady {
    param([object]$Health)

    if (-not $Health) {
        return $false
    }

    return [bool](
        $Health.mqtt.listening -and
        $Health.services.bridge -and
        $Health.services.inbox -and
        $Health.services.workflow_adapter -and
        $Health.services.workflow_events -and
        $Health.services.text_markers -and
        $Health.services.state_guard -and
        $Health.services.session_guard
    )
}

function Write-CoreServices {
    param([object]$Health)

    if (-not $Health) {
        Write-Host "  health: unavailable"
        return
    }

    Write-Host "  mqtt:          $($Health.mqtt.listening)"
    Write-Host "  bridge:        $($Health.services.bridge)"
    Write-Host "  inbox:         $($Health.services.inbox)"
    Write-Host "  workflow:      $($Health.services.workflow_adapter)"
    Write-Host "  workflow log:  $($Health.services.workflow_events)"
    Write-Host "  text markers:  $($Health.services.text_markers)"
    Write-Host "  state guard:   $($Health.services.state_guard)"
    Write-Host "  session guard: $($Health.services.session_guard)"
}

function Wait-CoreServicesReady {
    param([int]$TimeoutSeconds = 15)

    $deadline = (Get-Date).AddSeconds($TimeoutSeconds)
    do {
        Start-Sleep -Seconds 1
        $health = Get-BuddyHealth
        if (Test-CoreServicesReady -Health $health) {
            return $health
        }
    } while ((Get-Date) -lt $deadline)

    return Get-BuddyHealth
}

Write-Host "Ensuring ESP32 Desktop Buddy is running..."
Write-Host "Project: $Root"
Write-Host ""

if (-not (Test-Path $DaemonBat)) {
    throw "Cannot find buddy_daemon.bat: $DaemonBat"
}

if (-not (Test-Path $SetState)) {
    throw "Cannot find set_buddy_state.ps1: $SetState"
}

$before = Get-BuddyHealth
Write-Host "Before:"
Write-CoreServices -Health $before
Write-Host ""

if (Test-CoreServicesReady -Health $before) {
    Write-Host "Core services are already ready."
} else {
    if (Test-TcpPort -HostName $mqttHost -Port $mqttPort) {
        Write-Host "MQTT $mqttPort is reachable, but at least one Buddy helper is missing."
    } else {
        Write-Host "MQTT $mqttPort is not reachable."
    }

    Write-Host "Starting Buddy Daemon..."
    Start-Process -FilePath $DaemonBat -WorkingDirectory $Root -WindowStyle Normal

    $afterStart = Wait-CoreServicesReady -TimeoutSeconds 20
    Write-Host ""
    Write-Host "After starting daemon:"
    Write-CoreServices -Health $afterStart
    Write-Host ""

    if (-not (Test-CoreServicesReady -Health $afterStart)) {
        throw "Buddy core services did not all become ready. Check the Buddy Daemon window and run buddy_cli.bat health."
    }

    Write-Host "Core services are ready."
}

Write-Host "Sending idle test state..."
& powershell -NoProfile -ExecutionPolicy Bypass -File $SetState idle | Out-Host

Write-Host ""
Write-Host "Buddy desktop service is ready."
Write-Host "If the ESP32 is powered and on Wi-Fi, it should show idle."
