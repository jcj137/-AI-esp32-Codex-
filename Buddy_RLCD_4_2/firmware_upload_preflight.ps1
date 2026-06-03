$ErrorActionPreference = "Continue"

$root = $PSScriptRoot
$inoPath = Join-Path $root "Buddy_RLCD_4_2.ino"
$configPath = Join-Path $root "buddy_config.ps1"

if (Test-Path $configPath) {
    . $configPath
}

$mqttPort = if ($BuddyMqttPort) { $BuddyMqttPort } else { 1884 }

function Write-Status {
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

Write-Host "ESP32 Desktop Buddy firmware upload preflight"
Write-Host "Project: $root"
Write-Host ""

Write-Status "Arduino sketch exists" (Test-Path $inoPath) $inoPath

$configuredHost = ""
if (Test-Path $inoPath) {
    $ino = Get-Content -Path $inoPath -Raw
    $match = [regex]::Match($ino, 'static\s+const\s+char\s+\*MQTT_HOST\s*=\s*"([^"]+)"')
    if ($match.Success) {
        $configuredHost = $match.Groups[1].Value
        Write-Status "MQTT_HOST line found" $true "MQTT_HOST=$configuredHost"
    } else {
        Write-Status "MQTT_HOST line found" $false "Cannot find static const char *MQTT_HOST"
    }
}

$wifi = Get-NetIPConfiguration |
    Where-Object {
        $_.IPv4Address -and
        $_.NetAdapter.Status -eq "Up" -and
        ($_.InterfaceAlias -match "WLAN|Wi-Fi|Wireless")
    } |
    Select-Object -First 1

$currentIp = if ($wifi) { $wifi.IPv4Address.IPAddress } else { "" }
Write-Status "Computer Wi-Fi IPv4 found" ([bool]$currentIp) $(if ($currentIp) { $currentIp } else { "Connect Wi-Fi first" })

if ($configuredHost -and $currentIp) {
    Write-Status "MQTT_HOST matches computer IP" ($configuredHost -eq $currentIp) "MQTT_HOST=$configuredHost CurrentIP=$currentIp"
}

$mqtt = Get-NetTCPConnection -LocalPort $mqttPort -State Listen -ErrorAction SilentlyContinue | Select-Object -First 1
Write-Status "MQTT port $mqttPort listening" ([bool]$mqtt) $(if ($mqtt) { "PID $($mqtt.OwningProcess)" } else { "Run buddy_menu.bat option 1 first" })

$ports = @(Get-CimInstance Win32_SerialPort -ErrorAction SilentlyContinue)
if ($ports.Count -gt 0) {
    Write-Status "Serial ports detected" $true "$($ports.Count) port(s)"
    foreach ($port in $ports) {
        Write-Host "  $($port.DeviceID) - $($port.Name)"
    }
} else {
    Write-Status "Serial ports detected" $false "Plug in the ESP32 USB cable, then check Arduino IDE port"
}

Write-Host ""
Write-Host "Arduino IDE settings to use:"
Write-Host "  Board: ESP32S3 Dev Module"
Write-Host "  USB CDC On Boot: Enabled"
Write-Host "  CPU Frequency: 240MHz (WiFi)"
Write-Host "  Flash Size: 16MB"
Write-Host "  PSRAM: OPI PSRAM"
Write-Host "  Partition Scheme: 16M Flash (3MB APP/9.9MB FATFS)"
Write-Host "  USB Mode: Hardware CDC and JTAG"
Write-Host "  Upload Speed: default first; lower it if upload fails"
Write-Host "  Serial Monitor baud: 115200"
Write-Host ""
Write-Host "Upload steps:"
Write-Host "  1. Open Arduino IDE"
Write-Host "  2. Open Buddy_RLCD_4_2.ino"
Write-Host "  3. Click Verify"
Write-Host "  4. Click Upload"
Write-Host "  5. Open Tools > Serial Monitor"
Write-Host "  6. Look for: WiFi connected, MQTT connected, MQTT message"
Write-Host ""

if (($configuredHost -and $currentIp -and $configuredHost -ne $currentIp) -or (-not $mqtt)) {
    Write-Host "Recommended before upload:"
    if ($configuredHost -and $currentIp -and $configuredHost -ne $currentIp) {
        Write-Host "  Run: .\buddy_cli.bat ipfix"
    }
    if (-not $mqtt) {
        Write-Host "  Run: .\buddy_cli.bat ensure"
    }
    exit 2
}

Write-Host "Preflight result: ready to verify/upload in Arduino IDE."
