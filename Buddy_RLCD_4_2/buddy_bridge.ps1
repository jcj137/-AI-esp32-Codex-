param(
    [string]$StateFile = "$PSScriptRoot\buddy_state.txt",
    [string]$MqttHost = "127.0.0.1",
    [int]$MqttPort = 1884,
    [string]$Topic = "buddy/state",
    [int]$PollMs = 500,
    [switch]$Once
)

$ErrorActionPreference = "Stop"

if (Test-Path "$PSScriptRoot\buddy_config.ps1") {
    . "$PSScriptRoot\buddy_config.ps1"
    if ($MqttHost -eq "127.0.0.1") { $MqttHost = $BuddyMqttHost }
    if ($MqttPort -eq 1884) { $MqttPort = $BuddyMqttPort }
    if ($Topic -eq "buddy/state") { $Topic = $BuddyMqttTopicState }
    if ($StateFile -eq "$PSScriptRoot\buddy_state.txt") { $StateFile = $BuddyStateFile }
}

$MqttPub = if ($BuddyMosquittoPubExe) { $BuddyMosquittoPubExe } else { "C:\Program Files\mosquitto\mosquitto_pub.exe" }
$ValidStates = @("idle", "thinking", "happy", "sad", "speaking", "error")
$MutexName = "Global\ESP32DesktopBuddyBridge"
$createdNew = $false
$mutex = New-Object System.Threading.Mutex($true, $MutexName, [ref]$createdNew)

if (-not $createdNew) {
    Write-Host "Buddy bridge is already running."
    Write-Host "Use stop_buddy.bat if you want to stop the existing bridge."
    exit 0
}

function Send-BuddyState {
    param([string]$State)

    $state = $State.Trim().ToLowerInvariant()
    if (-not $ValidStates.Contains($state)) {
        Write-Host "Ignoring invalid state: $State"
        Write-Host "Valid states: $($ValidStates -join ', ')"
        return
    }

    & $MqttPub -h $MqttHost -p $MqttPort -t $Topic -m $state
    if ($LASTEXITCODE -ne 0) {
        throw "mosquitto_pub failed with exit code $LASTEXITCODE"
    }

    Write-Host "Sent state: $state"
}

if (-not (Test-Path $MqttPub)) {
    throw "Cannot find mosquitto_pub.exe. Expected: $MqttPub"
}

if (-not (Test-Path $StateFile)) {
    Set-Content -Path $StateFile -Value "idle" -Encoding ascii
}

Write-Host "Buddy bridge"
Write-Host "State file: $StateFile"
Write-Host "MQTT: $MqttHost`:$MqttPort / $Topic"
Write-Host "Valid states: $($ValidStates -join ', ')"
Write-Host ""

$lastState = $null

try {
    while ($true) {
        $state = (Get-Content -Path $StateFile -Raw).Trim()

        if ($state -ne $lastState) {
            Send-BuddyState -State $state
            $lastState = $state
        }

        if ($Once) {
            break
        }

        Start-Sleep -Milliseconds $PollMs
    }
} finally {
    $mutex.ReleaseMutex() | Out-Null
    $mutex.Dispose()
}
