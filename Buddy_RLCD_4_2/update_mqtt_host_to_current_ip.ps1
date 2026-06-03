$ErrorActionPreference = "Stop"

$Root = $PSScriptRoot
$InoPath = Join-Path $Root "Buddy_RLCD_4_2.ino"

if (-not (Test-Path $InoPath)) {
    throw "Cannot find Arduino sketch: $InoPath"
}

$wifiConfig = Get-NetIPConfiguration |
    Where-Object {
        $_.IPv4Address -and
        $_.NetAdapter.Status -eq "Up" -and
        ($_.InterfaceAlias -match "WLAN|Wi-Fi|Wireless")
    } |
    Select-Object -First 1

if (-not $wifiConfig) {
    throw "Cannot find active Wi-Fi IPv4 address."
}

$currentIp = $wifiConfig.IPv4Address.IPAddress
$ino = Get-Content -Path $InoPath -Raw
$pattern = 'static\s+const\s+char\s+\*MQTT_HOST\s*=\s*"([^"]+)";'

if ($ino -notmatch $pattern) {
    throw "Cannot find MQTT_HOST line in Buddy_RLCD_4_2.ino"
}

$oldIp = $Matches[1]
if ($oldIp -eq $currentIp) {
    Write-Host "MQTT_HOST already matches current Wi-Fi IP."
    Write-Host "Current IP: $currentIp"
    Write-Host ""
    Write-Host "No Arduino code change is needed."
    exit 0
}

$backupPath = "$InoPath.bak"
Copy-Item -Path $InoPath -Destination $backupPath -Force

$updated = [regex]::Replace(
    $ino,
    $pattern,
    "static const char *MQTT_HOST = `"$currentIp`";",
    1
)

Set-Content -Path $InoPath -Value $updated -Encoding utf8

Write-Host "Updated MQTT_HOST in Buddy_RLCD_4_2.ino"
Write-Host "Old: $oldIp"
Write-Host "New: $currentIp"
Write-Host "Backup: $backupPath"
Write-Host ""
Write-Host "Next step in Arduino IDE:"
Write-Host "1. Open Buddy_RLCD_4_2.ino"
Write-Host "2. Click Verify"
Write-Host "3. Click Upload"
Write-Host "4. Open Tools > Serial Monitor, baud 115200"
Write-Host "5. Look for: MQTT connected"
