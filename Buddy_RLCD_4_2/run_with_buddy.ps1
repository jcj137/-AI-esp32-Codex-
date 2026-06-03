param(
    [Parameter(Mandatory = $true, Position = 0)]
    [string]$Command,

    [int]$ReturnToIdleSeconds = 3,

    [string]$SessionNote = "",

    [int]$TouchSeconds = 0
)

$ErrorActionPreference = "Continue"
$Root = $PSScriptRoot
$BuddySessionTouchSeconds = 60
if (Test-Path "$PSScriptRoot\buddy_config.ps1") {
    . "$PSScriptRoot\buddy_config.ps1"
    if ($TouchSeconds -eq 0 -and $BuddySessionTouchSeconds) {
        $TouchSeconds = $BuddySessionTouchSeconds
    }
}
$SetState = Join-Path $Root "set_buddy_state.ps1"
$Session = Join-Path $Root "buddy_session.ps1"

function Set-BuddyState {
    param([string]$State)
    & powershell -NoProfile -ExecutionPolicy Bypass -File $SetState $State | Out-Host
}

function Invoke-BuddySession {
    param(
        [string]$Action,
        [string]$Note = ""
    )

    if ($Note) {
        & powershell -NoProfile -ExecutionPolicy Bypass -File $Session $Action $Note | Out-Host
    } else {
        & powershell -NoProfile -ExecutionPolicy Bypass -File $Session $Action | Out-Host
    }
}

if (-not (Test-Path $SetState)) {
    Write-Host "Cannot find set_buddy_state.ps1: $SetState"
    exit 1
}

if (-not (Test-Path $Session)) {
    Write-Host "Cannot find buddy_session.ps1: $Session"
    exit 1
}

Write-Host "Buddy command runner"
Write-Host "Command: $Command"
if ($SessionNote) {
    Write-Host "Note: $SessionNote"
}
if ($TouchSeconds -gt 0) {
    Write-Host "Heartbeat: every ${TouchSeconds}s"
}
Write-Host ""

$startNote = if ($SessionNote) { $SessionNote } else { $Command }
Invoke-BuddySession start $startNote

$start = Get-Date
$process = $null

try {
    $process = New-Object System.Diagnostics.Process
    $process.StartInfo = New-Object System.Diagnostics.ProcessStartInfo
    $process.StartInfo.FileName = "cmd.exe"
    $process.StartInfo.Arguments = "/d /c $Command"
    $process.StartInfo.UseShellExecute = $false
    $process.StartInfo.CreateNoWindow = $true
    [void]$process.Start()
} catch {
    Write-Host "Failed to start command:"
    Write-Host $_.Exception.Message
    Invoke-BuddySession error "start_failed=$($_.Exception.Message)"
    Start-Sleep -Seconds $ReturnToIdleSeconds
    Invoke-BuddySession idle
    exit 1
}

if ($TouchSeconds -gt 0) {
    $waitMs = [Math]::Max(1, $TouchSeconds) * 1000
    while (-not $process.WaitForExit($waitMs)) {
        Invoke-BuddySession touch "command still running"
    }
    $process.WaitForExit()
} else {
    $process.WaitForExit()
}

$exitCode = $process.ExitCode
$duration = (Get-Date) - $start
$process.Dispose()

Write-Host ""
Write-Host "Command exit code: $exitCode"
Write-Host ("Duration: {0:n1}s" -f $duration.TotalSeconds)

if ($exitCode -eq 0) {
    Invoke-BuddySession success "exit_code=0"
} else {
    Invoke-BuddySession error "exit_code=$exitCode"
}

Start-Sleep -Seconds $ReturnToIdleSeconds
Invoke-BuddySession idle

exit $exitCode
