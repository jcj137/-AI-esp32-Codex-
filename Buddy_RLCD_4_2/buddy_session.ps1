param(
    [Parameter(Mandatory = $true, Position = 0)]
    [ValidateSet("start", "speaking", "touch", "success", "error", "idle", "status", "clear")]
    [string]$Action,

    [Parameter(Position = 1)]
    [string]$Note = ""
)

$ErrorActionPreference = "Stop"

$Root = $PSScriptRoot
if (Test-Path "$PSScriptRoot\buddy_config.ps1") {
    . "$PSScriptRoot\buddy_config.ps1"
}

$CurrentFile = if ($BuddySessionCurrentFile) { $BuddySessionCurrentFile } else { Join-Path $Root "buddy_current_session.json" }
$HistoryFile = if ($BuddySessionHistoryFile) { $BuddySessionHistoryFile } else { Join-Path $Root "buddy_session_history.csv" }
$EventScript = Join-Path $Root "buddy_event.ps1"

function Get-SessionTimestamp {
    return (Get-Date).ToString("s")
}

function Get-SessionDate {
    param([string]$Value)

    if (-not $Value) {
        return Get-Date
    }

    return [datetime]::Parse($Value)
}

function Invoke-BuddyEvent {
    param(
        [string]$Event,
        [string]$EventNote = ""
    )

    if ($EventNote) {
        & powershell -NoProfile -ExecutionPolicy Bypass -File $EventScript $Event $EventNote | Out-Host
    } else {
        & powershell -NoProfile -ExecutionPolicy Bypass -File $EventScript $Event | Out-Host
    }
}

function Read-CurrentSession {
    if (-not (Test-Path $CurrentFile)) {
        return $null
    }

    $raw = Get-Content -Path $CurrentFile -Raw
    if (-not $raw.Trim()) {
        return $null
    }

    return $raw | ConvertFrom-Json
}

function Write-CurrentSession {
    param([object]$Session)

    $Session | ConvertTo-Json -Depth 4 | Set-Content -Path $CurrentFile -Encoding utf8
}

function Update-SessionActivity {
    param(
        [object]$Session,
        [string]$Phase = "",
        [string]$UpdateNote = ""
    )

    if ($Phase) {
        $Session.phase = $Phase
    }

    $Session.updated_at = Get-SessionTimestamp
    if ($UpdateNote) {
        $Session.last_update_note = $UpdateNote
    }

    Write-CurrentSession $Session
    return $Session
}

function Get-SessionElapsedSeconds {
    param([string]$Since)

    $start = Get-SessionDate $Since
    return [math]::Round(((Get-Date) - $start).TotalSeconds, 1)
}

function Complete-Session {
    param(
        [string]$Result,
        [string]$ResultNote
    )

    $session = Read-CurrentSession
    if (-not $session) {
        Write-Host "No active session. Creating one-shot history row."
        $session = [pscustomobject]@{
            id = [guid]::NewGuid().ToString()
            started_at = Get-SessionTimestamp
            updated_at = Get-SessionTimestamp
            note = ""
            last_update_note = ""
            phase = "unknown"
        }
    }

    $started = Get-SessionDate $session.started_at
    $ended = Get-Date
    $duration = [math]::Round(($ended - $started).TotalSeconds, 1)

    $row = [pscustomobject]@{
        id = $session.id
        started_at = $session.started_at
        ended_at = $ended.ToString("s")
        duration_seconds = $duration
        result = $Result
        note = $session.note
        result_note = $ResultNote
    }

    if (Test-Path $HistoryFile) {
        $row | Export-Csv -Path $HistoryFile -NoTypeInformation -Append -Encoding utf8
    } else {
        $row | Export-Csv -Path $HistoryFile -NoTypeInformation -Encoding utf8
    }

    Remove-Item -Path $CurrentFile -ErrorAction SilentlyContinue
    Write-Host "Session completed: $Result, duration ${duration}s"
}

if (-not (Test-Path $EventScript)) {
    throw "Cannot find buddy_event.ps1: $EventScript"
}

$actionValue = $Action.ToLowerInvariant()
$noteValue = $Note.Trim()

switch ($actionValue) {
    "start" {
        $session = [pscustomobject]@{
            id = [guid]::NewGuid().ToString()
            started_at = Get-SessionTimestamp
            updated_at = Get-SessionTimestamp
            note = $noteValue
            last_update_note = $noteValue
            phase = "thinking"
        }
        Write-CurrentSession $session
        Invoke-BuddyEvent "start" $noteValue
        Write-Host "Session started: $($session.id)"
    }

    "speaking" {
        $session = Read-CurrentSession
        if ($session) {
            Update-SessionActivity -Session $session -Phase "speaking" -UpdateNote $noteValue | Out-Null
        }
        Invoke-BuddyEvent "speaking" $noteValue
        Write-Host "Session phase: speaking"
    }

    "touch" {
        $session = Read-CurrentSession
        if (-not $session) {
            throw "No active session to touch."
        }

        Update-SessionActivity -Session $session -UpdateNote $noteValue | Out-Null
        Write-Host "Session touched: $($session.id)"
    }

    "success" {
        Invoke-BuddyEvent "success" $noteValue
        Complete-Session "success" $noteValue
    }

    "error" {
        Invoke-BuddyEvent "error" $noteValue
        Complete-Session "error" $noteValue
    }

    "idle" {
        Invoke-BuddyEvent "idle" $noteValue
    }

    "status" {
        $session = Read-CurrentSession
        if ($session) {
            $runtimeSeconds = Get-SessionElapsedSeconds $session.started_at
            $inactiveSeconds = Get-SessionElapsedSeconds $(if ($session.updated_at) { $session.updated_at } else { $session.started_at })
            [pscustomobject]@{
                id = $session.id
                phase = $session.phase
                started_at = $session.started_at
                updated_at = $session.updated_at
                runtime_seconds = $runtimeSeconds
                inactive_seconds = $inactiveSeconds
                note = $session.note
                last_update_note = $session.last_update_note
            } | Format-List
        } else {
            Write-Host "No active session."
        }

        if (Test-Path $HistoryFile) {
            Write-Host ""
            Write-Host "Recent sessions:"
            Import-Csv $HistoryFile | Select-Object -Last 5 | Format-Table -AutoSize
        }
    }

    "clear" {
        Remove-Item -Path $CurrentFile -ErrorAction SilentlyContinue
        Remove-Item -Path $HistoryFile -ErrorAction SilentlyContinue
        Write-Host "Cleared session files."
    }
}
