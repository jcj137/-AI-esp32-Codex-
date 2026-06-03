param(
    [switch]$SkipEnsure,

    [int]$AutoIdleWaitSeconds = 11
)

$ErrorActionPreference = "Stop"

$Root = $PSScriptRoot
$EnsureScript = Join-Path $Root "ensure_buddy.ps1"
$HealthScript = Join-Path $Root "buddy_health.ps1"
$SetState = Join-Path $Root "set_buddy_state.ps1"
$AppendMarker = Join-Path $Root "append_text_marker.ps1"
$ReportScript = Join-Path $Root "buddy_diagnostic_report.ps1"
$ReportDir = Join-Path $Root "buddy_reports"
$ValidStates = @("idle", "thinking", "happy", "sad", "speaking", "error")

function Add-Result {
    param(
        [System.Collections.Generic.List[object]]$Results,
        [string]$Name,
        [bool]$Pass,
        [string]$Detail = ""
    )

    $Results.Add([pscustomobject]@{
        name = $Name
        pass = $Pass
        detail = $Detail
    }) | Out-Null

    $mark = if ($Pass) { "PASS" } else { "FAIL" }
    $line = "[$mark] $Name"
    if ($Detail) {
        $line = "$line - $Detail"
    }
    Write-Host $line
}

function Get-Health {
    $raw = & powershell -NoProfile -ExecutionPolicy Bypass -File $HealthScript -Json
    return ($raw | Out-String | ConvertFrom-Json)
}

function Test-CoreHealth {
    param([object]$Health)

    return [bool](
        $Health.mqtt.listening -and
        $Health.services.bridge -and
        $Health.services.inbox -and
        $Health.services.workflow_adapter -and
        $Health.services.workflow_events -and
        $Health.services.text_markers -and
        $Health.services.state_guard -and
        $Health.services.session_guard
    )
}

function Wait-Until {
    param(
        [scriptblock]$Condition,
        [int]$TimeoutSeconds = 15,
        [int]$PollMs = 500
    )

    $deadline = (Get-Date).AddSeconds($TimeoutSeconds)
    do {
        if (& $Condition) {
            return $true
        }
        Start-Sleep -Milliseconds $PollMs
    } while ((Get-Date) -lt $deadline)

    return $false
}

function Set-State {
    param([string]$State)
    & powershell -NoProfile -ExecutionPolicy Bypass -File $SetState $State | Out-Host
}

function Read-State {
    $health = Get-Health
    return "$($health.state)".Trim().ToLowerInvariant()
}

$results = New-Object System.Collections.Generic.List[object]
$startedAt = Get-Date

Write-Host "Buddy regression test"
Write-Host "Project: $Root"
Write-Host "Started: $($startedAt.ToString("s"))"
Write-Host ""

try {
    foreach ($path in @($HealthScript, $SetState, $AppendMarker, $ReportScript)) {
        Add-Result -Results $results -Name "File exists: $([System.IO.Path]::GetFileName($path))" -Pass (Test-Path $path) -Detail $path
    }

    if (-not $SkipEnsure) {
        Write-Host ""
        Write-Host "Ensuring services..."
        & powershell -NoProfile -ExecutionPolicy Bypass -File $EnsureScript | Out-Host
    }

    $health = Get-Health
    Add-Result -Results $results -Name "Core services healthy" -Pass (Test-CoreHealth -Health $health) -Detail "mqtt=$($health.mqtt.listening), bridge=$($health.services.bridge), text_markers=$($health.services.text_markers)"

    Write-Host ""
    Write-Host "Testing direct states..."
    foreach ($state in $ValidStates) {
        Set-State $state
        $ok = Wait-Until -TimeoutSeconds 5 -Condition { (Read-State) -eq $state }
        Add-Result -Results $results -Name "Direct state: $state" -Pass $ok -Detail "current=$(Read-State)"
    }

    Write-Host ""
    Write-Host "Testing text marker chain..."
    & powershell -NoProfile -ExecutionPolicy Bypass -File $AppendMarker thinking "regression thinking" | Out-Host
    $thinkingOk = Wait-Until -TimeoutSeconds 12 -Condition { (Read-State) -eq "thinking" }
    Add-Result -Results $results -Name "Text marker -> thinking" -Pass $thinkingOk -Detail "current=$(Read-State)"

    & powershell -NoProfile -ExecutionPolicy Bypass -File $AppendMarker speaking "regression speaking" | Out-Host
    $speakingOk = Wait-Until -TimeoutSeconds 12 -Condition { (Read-State) -eq "speaking" }
    Add-Result -Results $results -Name "Text marker -> speaking" -Pass $speakingOk -Detail "current=$(Read-State)"

    & powershell -NoProfile -ExecutionPolicy Bypass -File $AppendMarker success "regression success" | Out-Host
    $happyOk = Wait-Until -TimeoutSeconds 12 -Condition { (Read-State) -eq "happy" }
    Add-Result -Results $results -Name "Text marker success -> happy" -Pass $happyOk -Detail "current=$(Read-State)"

    Write-Host ""
    Write-Host "Testing auto-idle guard..."
    Start-Sleep -Seconds $AutoIdleWaitSeconds
    $idleOk = Wait-Until -TimeoutSeconds 8 -Condition { (Read-State) -eq "idle" }
    Add-Result -Results $results -Name "Auto idle after happy" -Pass $idleOk -Detail "current=$(Read-State)"

    Write-Host ""
    Write-Host "Testing diagnostic report..."
    $beforeReportCount = if (Test-Path $ReportDir) { @(Get-ChildItem -Path $ReportDir -File -Filter "buddy_diagnostic_*.md").Count } else { 0 }
    & powershell -NoProfile -ExecutionPolicy Bypass -File $ReportScript | Out-Host
    $afterReports = if (Test-Path $ReportDir) { @(Get-ChildItem -Path $ReportDir -File -Filter "buddy_diagnostic_*.md") } else { @() }
    $reportOk = $afterReports.Count -gt $beforeReportCount
    $latestReport = $afterReports | Sort-Object LastWriteTime | Select-Object -Last 1
    Add-Result -Results $results -Name "Diagnostic report generated" -Pass $reportOk -Detail $(if ($latestReport) { $latestReport.FullName } else { "none" })

    $finalHealth = Get-Health
    Add-Result -Results $results -Name "Queues drained" -Pass ($finalHealth.workflow_events_file.pending_lines -eq 0 -and $finalHealth.text_markers_file.pending_lines -eq 0) -Detail "flow_pending=$($finalHealth.workflow_events_file.pending_lines), marker_pending=$($finalHealth.text_markers_file.pending_lines)"

} catch {
    Add-Result -Results $results -Name "Unexpected error" -Pass $false -Detail $_.Exception.Message
} finally {
    try {
        Set-State idle
    } catch {
        Write-Host "Could not restore idle: $($_.Exception.Message)"
    }
}

$failed = @($results | Where-Object { -not $_.pass })
$duration = [math]::Round(((Get-Date) - $startedAt).TotalSeconds, 1)

Write-Host ""
Write-Host "Regression summary"
Write-Host "Duration: ${duration}s"
Write-Host "Passed:   $($results.Count - $failed.Count)"
Write-Host "Failed:   $($failed.Count)"

if ($failed.Count -gt 0) {
    Write-Host ""
    Write-Host "Failed checks:"
    $failed | Format-Table name, detail -AutoSize
    exit 1
}

Write-Host ""
Write-Host "All regression checks passed."
exit 0
