$ErrorActionPreference = "Stop"

$Root = $PSScriptRoot
$Target = Join-Path $Root "start_buddy.bat"
$Startup = [Environment]::GetFolderPath("Startup")
$ShortcutPath = Join-Path $Startup "ESP32 Desktop Buddy.lnk"

if (-not (Test-Path $Target)) {
    throw "Cannot find start_buddy.bat: $Target"
}

$shell = New-Object -ComObject WScript.Shell
$shortcut = $shell.CreateShortcut($ShortcutPath)
$shortcut.TargetPath = $Target
$shortcut.WorkingDirectory = $Root
$shortcut.Description = "Start ESP32 Desktop Buddy"
$shortcut.Save()

Write-Host "Installed startup shortcut:"
Write-Host $ShortcutPath
Write-Host ""
Write-Host "It will run start_buddy.bat when Windows signs in."
