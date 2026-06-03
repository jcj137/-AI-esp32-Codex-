param(
    [ValidateSet("watch", "once", "status")]
    [string]$Mode = "watch",

    [int]$PollMs = 1000
)

$ErrorActionPreference = "Stop"

$Root = $PSScriptRoot
if (Test-Path "$PSScriptRoot\buddy_config.ps1") {
    . "$PSScriptRoot\buddy_config.ps1"
    if ($PollMs -eq 1000 -and $BuddyTextMarkersPollMs) {
        $PollMs = $BuddyTextMarkersPollMs
    }
}

$MarkerFile = if ($BuddyTextMarkersFile) { $BuddyTextMarkersFile } else { Join-Path $Root "buddy_agent_log.txt" }
$StateFile = if ($BuddyTextMarkersAdapterStateFile) { $BuddyTextMarkersAdapterStateFile } else { Join-Path $Root "buddy_text_markers_adapter_state.json" }
$AppendWorkflowEvent = Join-Path $Root "append_workflow_event.ps1"
$MutexName = "Global\ESP32DesktopBuddyTextMarkers"
$createdNew = $false
$mutex = New-Object System.Threading.Mutex($true, $MutexName, [ref]$createdNew)

if (($Mode -eq "watch") -and (-not $createdNew)) {
    Write-Host "Buddy text marker adapter is already running."
    Write-Host "Append text lines to $MarkerFile"
    exit 0
}

if (($Mode -eq "once") -and (-not $createdNew)) {
    Write-Host "Buddy text marker adapter is already running."
    Write-Host "Pending text markers will be processed automatically."
    exit 0
}

function Ensure-ParentDirectory {
    param([string]$Path)

    $parent = Split-Path -Path $Path -Parent
    if ($parent -and -not (Test-Path $parent)) {
        New-Item -ItemType Directory -Path $parent | Out-Null
    }
}

function Ensure-MarkerFile {
    Ensure-ParentDirectory -Path $MarkerFile
    if (-not (Test-Path $MarkerFile)) {
        $utf8NoBom = New-Object System.Text.UTF8Encoding($false)
        [System.IO.File]::WriteAllText($MarkerFile, "", $utf8NoBom)
    }
}

function Read-State {
    if (-not (Test-Path $StateFile)) {
        return [pscustomobject]@{
            last_line_count = 0
            last_processed_at = ""
            last_result = ""
            last_marker = ""
            last_phase = ""
            last_detail = ""
        }
    }

    $raw = Get-Content -Path $StateFile -Raw
    if (-not $raw.Trim()) {
        return [pscustomobject]@{
            last_line_count = 0
            last_processed_at = ""
            last_result = ""
            last_marker = ""
            last_phase = ""
            last_detail = ""
        }
    }

    return $raw | ConvertFrom-Json
}

function Write-State {
    param(
        [int]$LineCount,
        [string]$Result,
        [string]$Marker = "",
        [string]$Phase = "",
        [string]$Detail = ""
    )

    Ensure-ParentDirectory -Path $StateFile
    [pscustomobject]@{
        last_line_count = $LineCount
        last_processed_at = (Get-Date).ToString("s")
        last_result = $Result
        last_marker = $Marker
        last_phase = $Phase
        last_detail = $Detail
    } | ConvertTo-Json -Depth 4 | Set-Content -Path $StateFile -Encoding utf8
}

function Get-NormalizedMarkerPhase {
    param([string]$Value)

    switch ($Value.Trim().ToLowerInvariant()) {
        "start" { return "thinking" }
        "think" { return "thinking" }
        "thinking" { return "thinking" }
        "run" { return "thinking" }
        "running" { return "thinking" }
        "work" { return "thinking" }
        "working" { return "thinking" }
        "touch" { return "touch" }
        "heartbeat" { return "touch" }
        "progress" { return "touch" }
        "ping" { return "touch" }
        "speak" { return "speaking" }
        "speaking" { return "speaking" }
        "output" { return "speaking" }
        "reply" { return "speaking" }
        "replying" { return "speaking" }
        "success" { return "success" }
        "done" { return "success" }
        "ok" { return "success" }
        "complete" { return "success" }
        "completed" { return "success" }
        "error" { return "error" }
        "fail" { return "error" }
        "failed" { return "error" }
        "timeout" { return "error" }
        "idle" { return "idle" }
        "reset" { return "idle" }
        "clear" { return "idle" }
        default { return "" }
    }
}

function Parse-MarkerLine {
    param([string]$Line)

    $match = [regex]::Match($Line, '\[buddy:([a-zA-Z0-9_-]+)\]')
    if (-not $match.Success) {
        return $null
    }

    $marker = $match.Groups[1].Value
    $phase = Get-NormalizedMarkerPhase -Value $marker
    if (-not $phase) {
        throw "Unsupported buddy marker '$marker'."
    }

    $note = $Line.Remove($match.Index, $match.Length).Trim()
    if (-not $note) {
        $note = "text marker: $marker"
    }

    return [pscustomobject]@{
        marker = $marker
        phase = $phase
        note = $note
    }
}

function Invoke-MarkerEvent {
    param(
        [string]$Phase,
        [string]$Note
    )

    & powershell -NoProfile -ExecutionPolicy Bypass -File $AppendWorkflowEvent $Phase $Note -Source "text-marker" | Out-Host
}

function Invoke-Once {
    Ensure-MarkerFile
    $state = Read-State
    $lines = @(Get-Content -Path $MarkerFile -ErrorAction SilentlyContinue)
    $start = [int]$state.last_line_count

    if ($start -gt $lines.Count) {
        $start = 0
    }

    if ($lines.Count -eq $start) {
        Write-State -LineCount $lines.Count -Result "no-change" -Marker $state.last_marker -Phase $state.last_phase -Detail "No new marker lines."
        return
    }

    for ($i = $start; $i -lt $lines.Count; $i++) {
        $lineNumber = $i + 1
        $line = $lines[$i]
        try {
            $parsed = Parse-MarkerLine -Line $line
            if ($null -eq $parsed) {
                Write-State -LineCount $lineNumber -Result "ignored" -Detail "Line ${lineNumber} has no [buddy:*] marker."
                continue
            }

            Invoke-MarkerEvent -Phase $parsed.phase -Note $parsed.note
            Write-State -LineCount $lineNumber -Result "processed" -Marker $parsed.marker -Phase $parsed.phase -Detail $parsed.note
        } catch {
            Write-State -LineCount $i -Result "error" -Detail "Line ${lineNumber}: $($_.Exception.Message)"
            throw
        }
    }
}

try {
    if ($Mode -eq "status") {
        Ensure-MarkerFile
        $state = Read-State
        $lines = @(Get-Content -Path $MarkerFile -ErrorAction SilentlyContinue)
        $processed = if ($state.last_line_count -ne $null) { [int]$state.last_line_count } else { 0 }
        Write-Host "Buddy text marker adapter status"
        Write-Host "  file:      $MarkerFile"
        Write-Host "  lines:     $($lines.Count)"
        Write-Host "  processed: $processed"
        Write-Host "  pending:   $([Math]::Max(0, $lines.Count - $processed))"
        Write-Host "  result:    $($state.last_result)"
        Write-Host "  marker:    $($state.last_marker)"
        Write-Host "  phase:     $($state.last_phase)"
        Write-Host "  detail:    $($state.last_detail)"
        exit 0
    }

    if ($Mode -eq "once") {
        Invoke-Once
        exit 0
    }

    Write-Host "Buddy text marker adapter"
    Write-Host "Watching: $MarkerFile"
    Write-Host "Markers: [buddy:start], [buddy:thinking], [buddy:touch], [buddy:speaking], [buddy:success], [buddy:error], [buddy:idle]"
    Write-Host ""

    while ($true) {
        Invoke-Once
        Start-Sleep -Milliseconds $PollMs
    }
} finally {
    if ($createdNew -and $mutex) {
        $mutex.ReleaseMutex() | Out-Null
    }
    if ($mutex) {
        $mutex.Dispose()
    }
}
