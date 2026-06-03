$ErrorActionPreference = "Stop"

$Startup = [Environment]::GetFolderPath("Startup")
$ShortcutPath = Join-Path $Startup "ESP32 Desktop Buddy.lnk"

if (Test-Path $ShortcutPath) {
    Remove-Item $ShortcutPath
    Write-Host "Removed startup shortcut:"
    Write-Host $ShortcutPath
} else {
    Write-Host "Startup shortcut was not installed:"
    Write-Host $ShortcutPath
}
