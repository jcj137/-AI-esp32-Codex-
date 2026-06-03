param(
    [switch]$DryRun,

    [int]$KeepLogLines = 300,

    [int]$KeepReports = 5,

    [switch]$IncludeSessionHistory
)

$ErrorActionPreference = "Continue"

$Root = $PSScriptRoot
if (Test-Path "$PSScriptRoot\buddy_config.ps1") {
    . "$PSScriptRoot\buddy_config.ps1"
}

$ReportDir = Join-Path $Root "buddy_reports"
$LineTrimFiles = @(
    "buddy_events.log",
    "buddy_agent_log.txt",
    "buddy_workflow_events.ndjson",
    "buddy_session_guard.out.log",
    "buddy_state_guard.out.log",
    "buddy_text_markers.out.log",
    "buddy_workflow_events.out.log",
    "buddy_workflow_adapter.out.log",
    "buddy_inbox.out.log",
    "mosquitto_daemon.err.log",
    "mosquitto_buddy.err.log",
    "test_text_markers.out.log",
    "test_workflow_adapter.out.log",
    "test_workflow_events.out.log"
)

$EmptyIfExistsFiles = @(
    "buddy_inbox.err.log",
    "buddy_session_guard.err.log",
    "buddy_state_guard.err.log",
    "buddy_text_markers.err.log",
    "buddy_workflow_adapter.err.log",
    "buddy_workflow_events.err.log",
    "daemon_test.err.log",
    "test_text_markers.err.log",
    "test_workflow_adapter.err.log",
    "test_workflow_events.err.log"
)

if ($IncludeSessionHistory) {
    $LineTrimFiles += "buddy_session_history.csv"
}

function Write-Action {
    param([string]$Message)
    if ($DryRun) {
        Write-Host "[DRY] $Message"
    } else {
        Write-Host "[OK ] $Message"
    }
}

function Write-Skip {
    param([string]$Message)
    Write-Host "[SKIP] $Message"
}

function Trim-TextFile {
    param(
        [string]$Path,
        [int]$KeepLines
    )

    if (-not (Test-Path $Path)) {
        return
    }

    $item = Get-Item -LiteralPath $Path -ErrorAction SilentlyContinue
    if (-not $item -or $item.Length -eq 0) {
        return
    }

    $lines = @(Get-Content -Path $Path -Tail $KeepLines -ErrorAction SilentlyContinue)
    if ($DryRun) {
        Write-Action "Would keep last $KeepLines line(s): $Path"
        return
    }

    $tmp = "$Path.tmp"
    try {
        Remove-Item -LiteralPath $tmp -Force -ErrorAction SilentlyContinue
        $lines | Set-Content -Path $tmp -Encoding utf8 -ErrorAction Stop
        Move-Item -LiteralPath $tmp -Destination $Path -Force -ErrorAction Stop
        Write-Action "Kept last $KeepLines line(s): $Path"
    } catch {
        Remove-Item -LiteralPath $tmp -Force -ErrorAction SilentlyContinue
        Write-Skip "File is busy; will clean after services stop: $Path"
    }
}

function Clear-TextFile {
    param([string]$Path)

    if (-not (Test-Path $Path)) {
        return
    }

    if ($DryRun) {
        Write-Action "Would clear empty/error log: $Path"
        return
    }

    try {
        Set-Content -Path $Path -Value "" -Encoding utf8 -ErrorAction Stop
        Write-Action "Cleared empty/error log: $Path"
    } catch {
        Write-Skip "File is busy; will clear after services stop: $Path"
    }
}

function Prune-Reports {
    param(
        [string]$Path,
        [int]$Keep
    )

    if (-not (Test-Path $Path)) {
        return
    }

    $reports = @(Get-ChildItem -Path $Path -File -Filter "buddy_diagnostic_*.md" -ErrorAction SilentlyContinue |
        Sort-Object LastWriteTime -Descending)

    if ($reports.Count -le $Keep) {
        Write-Action "Reports already within limit: $($reports.Count)/$Keep"
        return
    }

    $remove = @($reports | Select-Object -Skip $Keep)
    foreach ($file in $remove) {
        if (-not $DryRun) {
            Remove-Item -LiteralPath $file.FullName -Force -ErrorAction SilentlyContinue
        }
        Write-Action "Removed old report: $($file.FullName)"
    }
}

Write-Host "Buddy cleanup"
Write-Host "Project: $Root"
Write-Host "Mode: $(if ($DryRun) { "dry run" } else { "apply" })"
Write-Host "KeepLogLines: $KeepLogLines"
Write-Host "KeepReports: $KeepReports"
Write-Host ""

foreach ($name in $LineTrimFiles) {
    Trim-TextFile -Path (Join-Path $Root $name) -KeepLines $KeepLogLines
}

foreach ($name in $EmptyIfExistsFiles) {
    Clear-TextFile -Path (Join-Path $Root $name)
}

Prune-Reports -Path $ReportDir -Keep $KeepReports

Write-Host ""
Write-Host "Cleanup complete."
Write-Host "Tip: run with -DryRun to preview without changing files."
