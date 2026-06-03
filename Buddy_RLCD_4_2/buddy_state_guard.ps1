param(
    [ValidateSet("watch", "once", "status")]
    [string]$Mode = "watch",

    [int]$PollSeconds = 1,

    [int]$HappySeconds = 8,

    [int]$ErrorSeconds = 15,

    [int]$SadSeconds = 12
)

$ErrorActionPreference = "Stop"

$Root = $PSScriptRoot
if (Test-Path "$PSScriptRoot\buddy_config.ps1") {
    . "$PSScriptRoot\buddy_config.ps1"
    if ($PollSeconds -eq 1 -and $BuddyStateGuardPollSeconds) { $PollSeconds = $BuddyStateGuardPollSeconds }
    if ($HappySeconds -eq 8 -and $BuddyHappyReturnToIdleSeconds) { $HappySeconds = $BuddyHappyReturnToIdleSeconds }
    if ($ErrorSeconds -eq 15 -and $BuddyErrorReturnToIdleSeconds) { $ErrorSeconds = $BuddyErrorReturnToIdleSeconds }
    if ($SadSeconds -eq 12 -and $BuddySadReturnToIdleSeconds) { $SadSeconds = $BuddySadReturnToIdleSeconds }
}

$StateFile = if ($BuddyStateFile) { $BuddyStateFile } else { Join-Path $Root "buddy_state.txt" }
$SetState = Join-Path $Root "set_buddy_state.ps1"
$RuntimeFile = Join-Path $Root "buddy_state_guard_runtime.json"
$MutexName = "Global\ESP32DesktopBuddyStateGuard"
$createdNew = $false
$mutex = New-Object System.Threading.Mutex($true, $MutexName, [ref]$createdNew)

if (($Mode -eq "watch") -and (-not $createdNew)) {
    Write-Host "Buddy state guard is already running."
    exit 0
}

if (($Mode -eq "once") -and (-not $createdNew)) {
    Write-Host "Buddy state guard is already running."
    exit 0
}

function Get-NowText {
    return (Get-Date).ToString("s")
}

function Read-StateValue {
    if (-not (Test-Path $StateFile)) {
        return "idle"
    }

    $value = (Get-Content -Path $StateFile -Raw -ErrorAction SilentlyContinue).Trim().ToLowerInvariant()
    if (-not $value) {
        return "idle"
    }

    return $value
}

function Read-Runtime {
    if (-not (Test-Path $RuntimeFile)) {
        return [pscustomobject]@{
            observed_state = ""
            observed_at = ""
            last_action = ""
            last_action_at = ""
        }
    }

    try {
        $raw = ""
        for ($attempt = 1; $attempt -le 5; $attempt++) {
            try {
                $raw = Get-Content -Path $RuntimeFile -Raw
                break
            } catch {
                if ($attempt -eq 5) { throw }
                Start-Sleep -Milliseconds (50 * $attempt)
            }
        }
        if (-not $raw.Trim()) {
            throw "empty runtime"
        }
        return $raw | ConvertFrom-Json
    } catch {
        return [pscustomobject]@{
            observed_state = ""
            observed_at = ""
            last_action = "reset-invalid-runtime"
            last_action_at = Get-NowText
        }
    }
}

function Write-Runtime {
    param(
        [string]$ObservedState,
        [string]$ObservedAt,
        [string]$LastAction = "",
        [string]$LastActionAt = ""
    )

    $json = [pscustomobject]@{
        observed_state = $ObservedState
        observed_at = $ObservedAt
        last_action = $LastAction
        last_action_at = $LastActionAt
    } | ConvertTo-Json -Depth 3

    $tempFile = "$RuntimeFile.$PID.tmp"
    for ($attempt = 1; $attempt -le 8; $attempt++) {
        try {
            Set-Content -Path $tempFile -Value $json -Encoding utf8
            Move-Item -Path $tempFile -Destination $RuntimeFile -Force
            return
        } catch {
            Remove-Item -Path $tempFile -Force -ErrorAction SilentlyContinue
            if ($attempt -eq 8) { throw }
            Start-Sleep -Milliseconds (75 * $attempt)
        }
    }
}

function Get-StateDelaySeconds {
    param([string]$State)

    switch ($State) {
        "happy" { return $HappySeconds }
        "error" { return $ErrorSeconds }
        "sad" { return $SadSeconds }
        default { return 0 }
    }
}

function Invoke-GuardOnce {
    $state = Read-StateValue
    $runtime = Read-Runtime
    $now = Get-Date

    if ($runtime.observed_state -ne $state -or -not $runtime.observed_at) {
        Write-Runtime -ObservedState $state -ObservedAt (Get-NowText) -LastAction "observed-state-change" -LastActionAt (Get-NowText)
        Write-Host "Observed state: $state"
        return
    }

    $delay = Get-StateDelaySeconds -State $state
    if ($delay -le 0) {
        Write-Runtime -ObservedState $state -ObservedAt $runtime.observed_at -LastAction "stable-no-timeout" -LastActionAt (Get-NowText)
        Write-Host "State '$state' does not need auto-idle."
        return
    }

    $observedAt = [datetime]::Parse($runtime.observed_at)
    $age = [math]::Round(($now - $observedAt).TotalSeconds, 1)
    if ($age -lt $delay) {
        Write-Runtime -ObservedState $state -ObservedAt $runtime.observed_at -LastAction "waiting" -LastActionAt (Get-NowText)
        Write-Host "State '$state' age ${age}s, waiting for ${delay}s."
        return
    }

    if (-not (Test-Path $SetState)) {
        throw "Cannot find set_buddy_state.ps1: $SetState"
    }

    & powershell -NoProfile -ExecutionPolicy Bypass -File $SetState idle | Out-Host
    Write-Runtime -ObservedState "idle" -ObservedAt (Get-NowText) -LastAction "auto-idle-from-$state-after-${age}s" -LastActionAt (Get-NowText)
    Write-Host "Auto returned $state to idle after ${age}s."
}

try {
    if ($Mode -eq "status") {
        $state = Read-StateValue
        $runtime = Read-Runtime
        Write-Host "Buddy state guard status"
        Write-Host "State file: $StateFile"
        Write-Host "Current state: $state"
        Write-Host "Observed state: $($runtime.observed_state)"
        Write-Host "Observed at: $($runtime.observed_at)"
        Write-Host "Last action: $($runtime.last_action)"
        Write-Host "Last action at: $($runtime.last_action_at)"
        Write-Host "Delays: happy=${HappySeconds}s error=${ErrorSeconds}s sad=${SadSeconds}s"
        exit 0
    }

    if ($Mode -eq "once") {
        Invoke-GuardOnce
        exit 0
    }

    Write-Host "Buddy state guard"
    Write-Host "State file: $StateFile"
    Write-Host "Delays: happy=${HappySeconds}s error=${ErrorSeconds}s sad=${SadSeconds}s"
    Write-Host ""
    while ($true) {
        Invoke-GuardOnce | Out-Null
        Start-Sleep -Seconds $PollSeconds
    }
} finally {
    if ($createdNew -and $mutex) {
        $mutex.ReleaseMutex() | Out-Null
    }
    if ($mutex) {
        $mutex.Dispose()
    }
}
