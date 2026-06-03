param(
    [ValidateSet("watch", "once", "status")]
    [string]$Mode = "watch",

    [int]$PollMs = 1000
)

$ErrorActionPreference = "Stop"

$Root = $PSScriptRoot
if (Test-Path "$PSScriptRoot\buddy_config.ps1") {
    . "$PSScriptRoot\buddy_config.ps1"
}

$InboxDir = if ($BuddyInboxDir) { $BuddyInboxDir } else { Join-Path $Root "buddy_inbox" }
$DoneDir = if ($BuddyInboxDoneDir) { $BuddyInboxDoneDir } else { Join-Path $Root "buddy_inbox_done" }
$FailedDir = if ($BuddyInboxFailedDir) { $BuddyInboxFailedDir } else { Join-Path $Root "buddy_inbox_failed" }
$SetState = Join-Path $Root "set_buddy_state.ps1"
$EventScript = Join-Path $Root "buddy_event.ps1"
$SessionScript = Join-Path $Root "buddy_session.ps1"
$ValidSessionActions = @("start", "speaking", "touch", "success", "error", "idle", "status", "clear")
$MutexName = "Global\ESP32DesktopBuddyInbox"
$createdNew = $false
$mutex = New-Object System.Threading.Mutex($true, $MutexName, [ref]$createdNew)

if (($Mode -eq "watch") -and (-not $createdNew)) {
    Write-Host "Buddy inbox adapter is already running."
    Write-Host "Drop JSON files into $InboxDir"
    exit 0
}

if (($Mode -eq "once") -and (-not $createdNew)) {
    Write-Host "Buddy inbox adapter is already running."
    Write-Host "Pending inbox files will be processed automatically."
    exit 0
}

function Ensure-Directory {
    param([string]$Path)

    if (-not (Test-Path $Path)) {
        New-Item -ItemType Directory -Path $Path | Out-Null
    }
}

function Get-JsonStringProperty {
    param(
        [object]$Object,
        [string[]]$Names
    )

    foreach ($name in $Names) {
        $property = $Object.PSObject.Properties[$name]
        if ($property -and $null -ne $property.Value) {
            $value = "$($property.Value)".Trim()
            if ($value) {
                return $value
            }
        }
    }

    return ""
}

function Get-NormalizedSessionAction {
    param([string]$Action)

    switch ($Action.Trim().ToLowerInvariant()) {
        "start" { return "start" }
        "thinking" { return "start" }
        "speaking" { return "speaking" }
        "output" { return "speaking" }
        "touch" { return "touch" }
        "heartbeat" { return "touch" }
        "ping" { return "touch" }
        "success" { return "success" }
        "done" { return "success" }
        "error" { return "error" }
        "fail" { return "error" }
        "idle" { return "idle" }
        "status" { return "status" }
        "clear" { return "clear" }
        default { return $Action.Trim().ToLowerInvariant() }
    }
}

function Invoke-BuddyJsonMessage {
    param(
        [string]$Kind,
        [string]$Value,
        [string]$Note
    )

    $kindValue = $Kind.Trim().ToLowerInvariant()
    $valueValue = $Value.Trim().ToLowerInvariant()
    $noteValue = $Note.Trim()

    switch ($kindValue) {
        "state" {
            & powershell -NoProfile -ExecutionPolicy Bypass -File $SetState $valueValue
            return
        }

        "event" {
            if ($noteValue) {
                & powershell -NoProfile -ExecutionPolicy Bypass -File $EventScript $valueValue $noteValue
            } else {
                & powershell -NoProfile -ExecutionPolicy Bypass -File $EventScript $valueValue
            }
            return
        }

        "session" {
            $action = Get-NormalizedSessionAction -Action $valueValue
            if (-not $ValidSessionActions.Contains($action)) {
                throw "Unsupported session action '$valueValue'"
            }

            if ($noteValue) {
                & powershell -NoProfile -ExecutionPolicy Bypass -File $SessionScript $action $noteValue
            } else {
                & powershell -NoProfile -ExecutionPolicy Bypass -File $SessionScript $action
            }
            return
        }

        default {
            throw "Unsupported message type '$Kind'. Use state, event, or session."
        }
    }
}

function Get-MessageDescriptor {
    param([object]$Json)

    $kind = ""
    $value = ""

    $stateValue = Get-JsonStringProperty -Object $Json -Names @("state")
    if ($stateValue) {
        $kind = "state"
        $value = $stateValue
    }

    if (-not $kind) {
        $eventValue = Get-JsonStringProperty -Object $Json -Names @("event")
        if ($eventValue) {
            $kind = "event"
            $value = $eventValue
        }
    }

    if (-not $kind) {
        $sessionValue = Get-JsonStringProperty -Object $Json -Names @("session")
        if ($sessionValue) {
            $kind = "session"
            $value = $sessionValue
        }
    }

    if (-not $kind) {
        $kind = Get-JsonStringProperty -Object $Json -Names @("type", "kind", "mode", "channel")
        $value = Get-JsonStringProperty -Object $Json -Names @("value", "action", "name")
    }

    $note = Get-JsonStringProperty -Object $Json -Names @("note", "message", "text", "reason", "title")

    if (-not $kind) {
        throw "Cannot determine message type. Expected state/event/session, or type + value."
    }

    if (-not $value) {
        throw "Cannot determine message value."
    }

    return [pscustomobject]@{
        kind  = $kind.Trim().ToLowerInvariant()
        value = $value.Trim().ToLowerInvariant()
        note  = $note
    }
}

function Move-InboxFile {
    param(
        [string]$SourcePath,
        [string]$TargetDir,
        [string]$Suffix = ""
    )

    $baseName = [System.IO.Path]::GetFileNameWithoutExtension($SourcePath)
    $stamp = Get-Date -Format "yyyyMMdd_HHmmss_fff"
    $fileName = if ($Suffix) { "${stamp}_${baseName}_${Suffix}.json" } else { "${stamp}_${baseName}.json" }
    $targetPath = Join-Path $TargetDir $fileName
    Move-Item -LiteralPath $SourcePath -Destination $targetPath -Force
    return $targetPath
}

function Process-InboxFile {
    param([string]$Path)

    $raw = Get-Content -Path $Path -Raw
    if (-not $raw.Trim()) {
        throw "Inbox file is empty."
    }

    $json = $raw | ConvertFrom-Json
    $message = Get-MessageDescriptor -Json $json
    Invoke-BuddyJsonMessage -Kind $message.kind -Value $message.value -Note $message.note

    $moved = Move-InboxFile -SourcePath $Path -TargetDir $DoneDir
    Write-Host "Processed: $([System.IO.Path]::GetFileName($Path)) -> $($message.kind)/$($message.value)"
    return $moved
}

function Get-PendingInboxFiles {
    if (-not (Test-Path $InboxDir)) {
        return @()
    }

    return @(Get-ChildItem -Path $InboxDir -File -Filter *.json |
        Sort-Object LastWriteTime, Name)
}

Ensure-Directory -Path $InboxDir
Ensure-Directory -Path $DoneDir
Ensure-Directory -Path $FailedDir

if (-not (Test-Path $SetState)) { throw "Cannot find set_buddy_state.ps1: $SetState" }
if (-not (Test-Path $EventScript)) { throw "Cannot find buddy_event.ps1: $EventScript" }
if (-not (Test-Path $SessionScript)) { throw "Cannot find buddy_session.ps1: $SessionScript" }

switch ($Mode) {
    "status" {
        $pending = @(Get-PendingInboxFiles).Count
        Write-Host "Buddy inbox status"
        Write-Host "Inbox:   $InboxDir"
        Write-Host "Done:    $DoneDir"
        Write-Host "Failed:  $FailedDir"
        Write-Host "Pending: $pending"
        if ($createdNew) {
            $mutex.ReleaseMutex() | Out-Null
            $mutex.Dispose()
        }
        exit 0
    }

    "once" {
        try {
            $processedCount = 0
            foreach ($file in Get-PendingInboxFiles) {
                try {
                    Process-InboxFile -Path $file.FullName | Out-Null
                    $processedCount++
                } catch {
                    $failedPath = Move-InboxFile -SourcePath $file.FullName -TargetDir $FailedDir -Suffix "failed"
                    $errorPath = [System.IO.Path]::ChangeExtension($failedPath, ".error.txt")
                    Set-Content -Path $errorPath -Value $_.Exception.Message -Encoding utf8
                    Write-Host "Failed: $($file.Name)"
                    Write-Host $_.Exception.Message
                }
            }

            Write-Host "Processed $processedCount inbox file(s)."
        } finally {
            if ($createdNew) {
                $mutex.ReleaseMutex() | Out-Null
                $mutex.Dispose()
            }
        }
        exit 0
    }
}

Write-Host "Buddy inbox adapter"
Write-Host "Inbox:   $InboxDir"
Write-Host "Done:    $DoneDir"
Write-Host "Failed:  $FailedDir"
Write-Host "Mode:    watch"
Write-Host ""
Write-Host "Drop JSON files into the inbox folder."
Write-Host "Supported messages:"
Write-Host '  {"state":"happy"}'
Write-Host '  {"event":"start","note":"task started"}'
Write-Host '  {"session":"success","note":"build passed"}'
Write-Host '  {"session":"touch","note":"heartbeat"}'
Write-Host ""
Write-Host "Press Ctrl+C to stop."
Write-Host ""

try {
    while ($true) {
        foreach ($file in Get-PendingInboxFiles) {
            try {
                Process-InboxFile -Path $file.FullName | Out-Null
            } catch {
                $failedPath = Move-InboxFile -SourcePath $file.FullName -TargetDir $FailedDir -Suffix "failed"
                $errorPath = [System.IO.Path]::ChangeExtension($failedPath, ".error.txt")
                Set-Content -Path $errorPath -Value $_.Exception.Message -Encoding utf8
                Write-Host "Failed: $($file.Name)"
                Write-Host $_.Exception.Message
            }
        }

        Start-Sleep -Milliseconds $PollMs
    }
} finally {
    if ($createdNew) {
        $mutex.ReleaseMutex() | Out-Null
        $mutex.Dispose()
    }
}
