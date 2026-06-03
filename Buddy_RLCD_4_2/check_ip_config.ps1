$ErrorActionPreference = "Continue"

$Root = $PSScriptRoot
$InoPath = Join-Path $Root "Buddy_RLCD_4_2.ino"

Write-Host "Buddy IP configuration check"
Write-Host "Project: $Root"
Write-Host ""

if (-not (Test-Path $InoPath)) {
    Write-Host "[BAD] Cannot find Arduino sketch: $InoPath"
    exit 1
}

$ino = Get-Content -Path $InoPath -Raw
$match = [regex]::Match($ino, 'static\s+const\s+char\s+\*MQTT_HOST\s*=\s*"([^"]+)"')
if (-not $match.Success) {
    Write-Host "[BAD] Cannot find MQTT_HOST in Buddy_RLCD_4_2.ino"
    exit 1
}

$configuredHost = $match.Groups[1].Value
$wifiConfigs = Get-NetIPConfiguration |
    Where-Object {
        $_.IPv4Address -and
        $_.NetAdapter.Status -eq "Up" -and
        ($_.InterfaceAlias -match "WLAN|Wi-Fi|Wireless")
    }

if (-not $wifiConfigs) {
    Write-Host "[BAD] Cannot find active Wi-Fi IPv4 address."
    Write-Host "Open Windows network settings and confirm Wi-Fi is connected."
    exit 1
}

$currentIps = @($wifiConfigs | ForEach-Object { $_.IPv4Address.IPAddress })
$currentIp = $currentIps[0]

Write-Host "Arduino MQTT_HOST: $configuredHost"
Write-Host "Current Wi-Fi IP:   $currentIp"
if ($currentIps.Count -gt 1) {
    Write-Host "Other Wi-Fi IPs:    $($currentIps[1..($currentIps.Count - 1)] -join ', ')"
}
Write-Host ""

if ($currentIps -contains $configuredHost) {
    Write-Host "[OK ] MQTT_HOST matches this computer's Wi-Fi IP."
    exit 0
}

Write-Host "[BAD] MQTT_HOST does not match this computer's Wi-Fi IP."
Write-Host ""
Write-Host "Fix option A:"
Write-Host "  Run: .\buddy_cli.bat ipfix"
Write-Host "  Then upload the sketch again in Arduino IDE."
Write-Host ""
Write-Host "Fix option B: set a static DHCP lease on your router so this computer keeps:"
Write-Host "  $configuredHost"
Write-Host ""
exit 2
