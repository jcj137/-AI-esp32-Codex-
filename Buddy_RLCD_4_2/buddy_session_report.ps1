param(
    [int]$Recent = 10
)

$ErrorActionPreference = "Stop"

$Root = $PSScriptRoot
if (Test-Path "$PSScriptRoot\buddy_config.ps1") {
    . "$PSScriptRoot\buddy_config.ps1"
}

$HistoryFile = if ($BuddySessionHistoryFile) { $BuddySessionHistoryFile } else { Join-Path $Root "buddy_session_history.csv" }

Write-Host "Buddy session report"
Write-Host "Project: $Root"
Write-Host ""

if (-not (Test-Path $HistoryFile)) {
    Write-Host "No session history yet."
    Write-Host "Run a session first, for example:"
    Write-Host "  .\buddy_cli.bat session-demo"
    exit 0
}

$rows = @(Import-Csv -Path $HistoryFile)
if ($rows.Count -eq 0) {
    Write-Host "Session history file is empty."
    exit 0
}

$total = $rows.Count
$success = @($rows | Where-Object { $_.result -eq "success" }).Count
$errorCount = @($rows | Where-Object { $_.result -eq "error" }).Count
$durations = @(
    $rows |
        Where-Object { $_.duration_seconds -match '^-?\d+(\.\d+)?$' } |
        ForEach-Object { [double]$_.duration_seconds }
)

$avgDuration = if ($durations.Count -gt 0) {
    [math]::Round((($durations | Measure-Object -Average).Average), 1)
} else {
    0
}

$successRate = if ($total -gt 0) {
    [math]::Round(($success / $total) * 100, 1)
} else {
    0
}

Write-Host "Total sessions:   $total"
Write-Host "Success:          $success"
Write-Host "Error:            $errorCount"
Write-Host "Success rate:     $successRate%"
Write-Host "Avg duration:     ${avgDuration}s"
Write-Host ""

Write-Host "Recent sessions:"
$rows |
    Select-Object -Last $Recent |
    Select-Object started_at, duration_seconds, result, note, result_note |
    Format-Table -AutoSize

$failed = @($rows | Where-Object { $_.result -eq "error" } | Select-Object -Last 5)
if ($failed.Count -gt 0) {
    Write-Host ""
    Write-Host "Recent errors:"
    $failed |
        Select-Object started_at, duration_seconds, note, result_note |
        Format-Table -AutoSize
}
