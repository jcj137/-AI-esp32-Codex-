$ErrorActionPreference = "Stop"

$root = $PSScriptRoot
$path = Join-Path $root "desktop_ai_last_result.json"

Write-Host "Desktop AI last result"
Write-Host "File: $path"
Write-Host ""

if (-not (Test-Path $path)) {
    Write-Host "No result file yet."
    exit 0
}

try {
    $result = Get-Content -Path $path -Raw | ConvertFrom-Json
} catch {
    Write-Host "Cannot read result file:"
    Write-Host $_.Exception.Message
    exit 1
}

Write-Host "provider:        $($result.provider)"
Write-Host "ok:              $($result.ok)"
Write-Host "started_at:      $($result.started_at)"
Write-Host "ended_at:        $($result.ended_at)"
Write-Host "elapsed_seconds: $($result.elapsed_seconds)"
Write-Host "timeout_seconds: $($result.timeout_seconds)"
Write-Host ""
Write-Host "prompt:"
Write-Host $result.prompt
Write-Host ""
Write-Host "output:"
Write-Host $result.output
