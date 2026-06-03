param(
    [string]$MqttHost = "127.0.0.1",
    [int]$MqttPort = 1884,
    [int]$Seconds = 3
)

$ErrorActionPreference = "Stop"

if (Test-Path "$PSScriptRoot\buddy_config.ps1") {
    . "$PSScriptRoot\buddy_config.ps1"
    if ($MqttHost -eq "127.0.0.1") { $MqttHost = $BuddyMqttHost }
    if ($MqttPort -eq 1884) { $MqttPort = $BuddyMqttPort }
}

$MqttSub = if ($BuddyMosquittoSubExe) { $BuddyMosquittoSubExe } else { "C:\Program Files\mosquitto\mosquitto_sub.exe" }
$MqttPub = if ($BuddyMosquittoPubExe) { $BuddyMosquittoPubExe } else { "C:\Program Files\mosquitto\mosquitto_pub.exe" }

if (-not (Test-Path $MqttSub)) {
    throw "Cannot find mosquitto_sub.exe: $MqttSub"
}

if (-not (Test-Path $MqttPub)) {
    throw "Cannot find mosquitto_pub.exe: $MqttPub"
}

Write-Host "Buddy MQTT snapshot"
Write-Host "MQTT: $MqttHost`:$MqttPort"
Write-Host "Listening for $Seconds seconds..."
Write-Host ""

$temp = New-TemporaryFile
try {
    $proc = Start-Process `
        -FilePath $MqttSub `
        -ArgumentList @("-h", $MqttHost, "-p", $MqttPort, "-v", "-t", "buddy/#") `
        -NoNewWindow `
        -RedirectStandardOutput $temp.FullName `
        -PassThru

    Start-Sleep -Milliseconds 300
    $stateFile = if ($BuddyStateFile) { $BuddyStateFile } else { "$PSScriptRoot\buddy_state.txt" }
    $topic = if ($BuddyMqttTopicState) { $BuddyMqttTopicState } else { "buddy/state" }
    & $MqttPub -h $MqttHost -p $MqttPort -t $topic -m ((Get-Content $stateFile -Raw).Trim())
    Start-Sleep -Seconds $Seconds

    if (-not $proc.HasExited) {
        $proc.Kill()
        $proc.WaitForExit()
    }

    $lines = Get-Content $temp.FullName -ErrorAction SilentlyContinue
    if (-not $lines) {
        Write-Host "No buddy MQTT messages received."
        Write-Host "Check that ESP32 is powered on and MQTT shows OK."
        exit 1
    }

    $latest = @{}
    foreach ($line in $lines) {
        $parts = $line -split " ", 2
        if ($parts.Count -eq 2) {
            $latest[$parts[0]] = $parts[1]
        }
    }

    foreach ($topic in @(
        "buddy/availability",
        "buddy/current_state",
        "buddy/ip",
        "buddy/uptime",
        "buddy/wifi_rssi",
        "buddy/state"
    )) {
        if ($latest.ContainsKey($topic)) {
            Write-Host "$topic $($latest[$topic])"
        } else {
            Write-Host "$topic --"
        }
    }
} finally {
    Remove-Item $temp.FullName -ErrorAction SilentlyContinue
}
