param(
    [ValidateSet("watch", "once", "status")]
    [string]$Mode = "watch",

    [int]$TimeoutSeconds = 1800,

    [int]$PollSeconds = 30,

    [ValidateSet("error", "idle")]
    [string]$TimeoutAction = "error"
)

$ErrorActionPreference = "Stop"

$Root = $PSScriptRoot
if (Test-Path "$PSScriptRoot\buddy_config.ps1") {
    . "$PSScriptRoot\buddy_config.ps1"
    if ($TimeoutSeconds -eq 1800 -and $BuddySessionGuardTimeoutSeconds) { $TimeoutSeconds = $BuddySessionGuardTimeoutSeconds }
    if ($PollSeconds -eq 30 -and $BuddySessionGuardPollSeconds) { $PollSeconds = $BuddySessionGuardPollSeconds }
}

$CurrentFile = if ($BuddySessionCurrentFile) { $BuddySessionCurrentFile } else { Join-Path $Root "buddy_current_session.json" }
$SessionScript = Join-Path $Root "buddy_session.ps1"
$MutexName = "Global\ESP32DesktopBuddySessionGuard"
$createdNew = $false
$mutex = New-Object System.Threading.Mutex($true, $MutexName, [ref]$createdNew)

if (($Mode -eq "watch") -and (-not $createdNew)) {
    Write-Host "Buddy session guard is already running."
    exit 0
}

if (($Mode -eq "once") -and (-not $createdNew)) {
    Write-Host "Buddy session guard is already running."
    exit 0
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

function Get-SessionDate {
    param([string]$Value)

    if (-not $Value) {
        return Get-Date
    }

    return [datetime]::Parse($Value)
}

function Get-SessionRuntimeSeconds {
    param([object]$Session)

    $started = Get-SessionDate $Session.started_at
    return [math]::Round(((Get-Date) - $started).TotalSeconds, 1)
}

function Get-SessionInactiveSeconds {
    param([object]$Session)

    $updated = if ($Session.updated_at) { $Session.updated_at } else { $Session.started_at }
    $lastUpdated = Get-SessionDate $updated
    return [math]::Round(((Get-Date) - $lastUpdated).TotalSeconds, 1)
}

function Invoke-TimeoutAction {
    param(
        [object]$Session,
        [double]$InactiveSeconds
    )

    $runtimeSeconds = Get-SessionRuntimeSeconds -Session $Session
    $note = "session timeout after inactive ${InactiveSeconds}s (runtime ${runtimeSeconds}s)"
    if ($Session.note) {
        $note = "$note; $($Session.note)"
    }

    if ($TimeoutAction -eq "error") {
        & powershell -NoProfile -ExecutionPolicy Bypass -File $SessionScript error $note | Out-Host
    } else {
        & powershell -NoProfile -ExecutionPolicy Bypass -File $SessionScript idle $note | Out-Host
        Remove-Item -Path $CurrentFile -ErrorAction SilentlyContinue
    }

    Write-Host "Guard handled timed-out session: $($Session.id)"
}

function Test-SessionOnce {
    $session = Read-CurrentSession
    if (-not $session) {
        Write-Host "No active session."
        return $false
    }

    $runtime = Get-SessionRuntimeSeconds -Session $session
    $inactive = Get-SessionInactiveSeconds -Session $session
    Write-Host "Active session: $($session.id)"
    Write-Host "Phase: $($session.phase)"
    Write-Host "Started: $($session.started_at)"
    Write-Host "Updated: $(if ($session.updated_at) { $session.updated_at } else { $session.started_at })"
    Write-Host "Runtime: ${runtime}s"
    Write-Host "Inactive: ${inactive}s"
    Write-Host "Timeout: ${TimeoutSeconds}s"

    if ($inactive -ge $TimeoutSeconds) {
        Invoke-TimeoutAction -Session $session -InactiveSeconds $inactive
        return $true
    }

    Write-Host "Session is still within timeout."
    return $false
}

if (-not (Test-Path $SessionScript)) {
    throw "Cannot find buddy_session.ps1: $SessionScript"
}

switch ($Mode) {
    "status" {
        Write-Host "Buddy session guard status"
        Write-Host "Current file: $CurrentFile"
        Write-Host "Timeout: ${TimeoutSeconds}s"
        Write-Host "Poll: ${PollSeconds}s"
        Write-Host "Action: $TimeoutAction"
        $session = Read-CurrentSession
        if ($session) {
            $runtime = Get-SessionRuntimeSeconds -Session $session
            $inactive = Get-SessionInactiveSeconds -Session $session
            Write-Host "Active session: $($session.id)"
            Write-Host "Phase: $($session.phase)"
            Write-Host "Started: $($session.started_at)"
            Write-Host "Updated: $(if ($session.updated_at) { $session.updated_at } else { $session.started_at })"
            Write-Host "Runtime: ${runtime}s"
            Write-Host "Inactive: ${inactive}s"
            Write-Host "Note: $($session.note)"
            Write-Host "Last update note: $($session.last_update_note)"
        } else {
            Write-Host "Active session: none"
        }
        if ($createdNew) {
            $mutex.ReleaseMutex() | Out-Null
            $mutex.Dispose()
        }
        exit 0
    }

    "once" {
        try {
            Test-SessionOnce | Out-Null
        } finally {
            if ($createdNew) {
                $mutex.ReleaseMutex() | Out-Null
                $mutex.Dispose()
            }
        }
        exit 0
    }
}

Write-Host "Buddy session guard"
Write-Host "Current file: $CurrentFile"
Write-Host "Timeout: ${TimeoutSeconds}s"
Write-Host "Poll: ${PollSeconds}s"
Write-Host "Action: $TimeoutAction"
Write-Host ""
Write-Host "Press Ctrl+C to stop."
Write-Host ""

try {
    while ($true) {
        Test-SessionOnce | Out-Null
        Start-Sleep -Seconds $PollSeconds
    }
} finally {
    if ($createdNew) {
        $mutex.ReleaseMutex() | Out-Null
        $mutex.Dispose()
    }
}
