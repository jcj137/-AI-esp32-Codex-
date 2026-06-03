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

$DraftDir = if ($BuddyDraftDir) { $BuddyDraftDir } else { Join-Path $Root "buddy_task_drafts" }
$DoneDir = if ($BuddyDraftDoneDir) { $BuddyDraftDoneDir } else { Join-Path $Root "buddy_task_drafts_done" }
$FailedDir = if ($BuddyDraftFailedDir) { $BuddyDraftFailedDir } else { Join-Path $Root "buddy_task_drafts_failed" }
$SubmitTask = Join-Path $Root "submit_buddy_task.ps1"
$SetState = Join-Path $Root "set_buddy_state.ps1"
$EventScript = Join-Path $Root "buddy_event.ps1"
$SessionScript = Join-Path $Root "buddy_session.ps1"
$MutexName = "Global\ESP32DesktopBuddyTaskDrafts"
$createdNew = $false
$mutex = New-Object System.Threading.Mutex($true, $MutexName, [ref]$createdNew)

if (($Mode -eq "watch") -and (-not $createdNew)) {
    Write-Host "Buddy task draft adapter is already running."
    Write-Host "Drop .txt or .md files into $DraftDir"
    exit 0
}

if (($Mode -eq "once") -and (-not $createdNew)) {
    Write-Host "Buddy task draft adapter is already running."
    Write-Host "Pending draft files will be processed automatically."
    exit 0
}

function Ensure-Directory {
    param([string]$Path)

    if (-not (Test-Path $Path)) {
        New-Item -ItemType Directory -Path $Path | Out-Null
    }
}

function Move-DraftFile {
    param(
        [string]$SourcePath,
        [string]$TargetDir,
        [string]$Suffix = ""
    )

    $baseName = [System.IO.Path]::GetFileNameWithoutExtension($SourcePath)
    $extension = [System.IO.Path]::GetExtension($SourcePath)
    $stamp = Get-Date -Format "yyyyMMdd_HHmmss_fff"
    $fileName = if ($Suffix) { "${stamp}_${baseName}_${Suffix}${extension}" } else { "${stamp}_${baseName}${extension}" }
    $targetPath = Join-Path $TargetDir $fileName
    Move-Item -LiteralPath $SourcePath -Destination $targetPath -Force
    return $targetPath
}

function Get-PendingDraftFiles {
    if (-not (Test-Path $DraftDir)) {
        return @()
    }

    return @(Get-ChildItem -Path $DraftDir -File |
        Where-Object { $_.Extension -in @(".txt", ".md") } |
        Where-Object { $_.Name -ne "README.txt" } |
        Sort-Object LastWriteTime, Name)
}

function Read-DraftFields {
    param([string]$Path)

    $fields = @{}
    $bodyLines = New-Object System.Collections.Generic.List[string]
    $lines = Get-Content -Path $Path

    foreach ($line in $lines) {
        $trimmed = $line.Trim()
        if (-not $trimmed) {
            continue
        }

        if ($trimmed.StartsWith("#")) {
            continue
        }

        if ($trimmed -match '^[-*]\s+(.*)$') {
            $trimmed = $Matches[1].Trim()
        }

        if ($trimmed -match '^(command|cmd|run|exec|note|title|name|state|event|session|idle|idle_seconds|return_to_idle_seconds)\s*:\s*(.+)$') {
            $fields[$Matches[1].ToLowerInvariant()] = $Matches[2].Trim()
        } else {
            $bodyLines.Add($trimmed)
        }
    }

    if (-not $fields.ContainsKey("note") -and $bodyLines.Count -gt 0) {
        $fields["note"] = ($bodyLines -join " ")
    }

    return $fields
}

function Get-Field {
    param(
        [hashtable]$Fields,
        [string[]]$Names
    )

    foreach ($name in $Names) {
        if ($Fields.ContainsKey($name)) {
            $value = "$($Fields[$name])".Trim()
            if ($value) {
                return $value
            }
        }
    }

    return ""
}

function Invoke-Draft {
    param([string]$Path)

    $fields = Read-DraftFields -Path $Path
    $command = Get-Field -Fields $fields -Names @("command", "cmd", "run", "exec")
    $state = Get-Field -Fields $fields -Names @("state")
    $event = Get-Field -Fields $fields -Names @("event")
    $session = Get-Field -Fields $fields -Names @("session")
    $note = Get-Field -Fields $fields -Names @("note", "title", "name")
    $idleRaw = Get-Field -Fields $fields -Names @("return_to_idle_seconds", "idle_seconds", "idle")
    $idleSeconds = if ($idleRaw -match '^\d+$') { [int]$idleRaw } else { 3 }

    if ($command) {
        & powershell -NoProfile -ExecutionPolicy Bypass -File $SubmitTask $command $note -ReturnToIdleSeconds $idleSeconds | Out-Host
        Write-Host "Draft queued task: $([System.IO.Path]::GetFileName($Path))"
        return
    }

    if ($session) {
        if ($note) {
            & powershell -NoProfile -ExecutionPolicy Bypass -File $SessionScript $session $note | Out-Host
        } else {
            & powershell -NoProfile -ExecutionPolicy Bypass -File $SessionScript $session | Out-Host
        }
        Write-Host "Draft sent session: $session"
        return
    }

    if ($event) {
        if ($note) {
            & powershell -NoProfile -ExecutionPolicy Bypass -File $EventScript $event $note | Out-Host
        } else {
            & powershell -NoProfile -ExecutionPolicy Bypass -File $EventScript $event | Out-Host
        }
        Write-Host "Draft sent event: $event"
        return
    }

    if ($state) {
        & powershell -NoProfile -ExecutionPolicy Bypass -File $SetState $state | Out-Host
        Write-Host "Draft set state: $state"
        return
    }

    throw "Draft needs command, session, event, or state."
}

Ensure-Directory -Path $DraftDir
Ensure-Directory -Path $DoneDir
Ensure-Directory -Path $FailedDir

foreach ($required in @($SubmitTask, $SetState, $EventScript, $SessionScript)) {
    if (-not (Test-Path $required)) {
        throw "Cannot find required script: $required"
    }
}

switch ($Mode) {
    "status" {
        $pending = @(Get-PendingDraftFiles).Count
        Write-Host "Buddy task draft adapter status"
        Write-Host "Drafts:  $DraftDir"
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
        $processedCount = 0
        $failedCount = 0
        try {
            foreach ($file in Get-PendingDraftFiles) {
                try {
                    Invoke-Draft -Path $file.FullName
                    Move-DraftFile -SourcePath $file.FullName -TargetDir $DoneDir | Out-Null
                    $processedCount++
                } catch {
                    $failedPath = Move-DraftFile -SourcePath $file.FullName -TargetDir $FailedDir -Suffix "failed"
                    $errorPath = [System.IO.Path]::ChangeExtension($failedPath, ".error.txt")
                    Set-Content -Path $errorPath -Value $_.Exception.Message -Encoding utf8
                    Write-Host "Failed: $($file.Name)"
                    Write-Host $_.Exception.Message
                    $failedCount++
                }
            }

            Write-Host "Processed $processedCount draft file(s), failed $failedCount."
        } finally {
            if ($createdNew) {
                $mutex.ReleaseMutex() | Out-Null
                $mutex.Dispose()
            }
        }
        exit $(if ($failedCount -eq 0) { 0 } else { 1 })
    }
}

Write-Host "Buddy task draft adapter"
Write-Host "Drafts:  $DraftDir"
Write-Host "Done:    $DoneDir"
Write-Host "Failed:  $FailedDir"
Write-Host "Mode:    watch"
Write-Host ""
Write-Host "Drop .txt or .md files into the drafts folder."
Write-Host "Examples:"
Write-Host "  command: echo hello"
Write-Host "  session: start"
Write-Host "  session: touch"
Write-Host "  event: success"
Write-Host ""
Write-Host "Press Ctrl+C to stop."
Write-Host ""

try {
    while ($true) {
        foreach ($file in Get-PendingDraftFiles) {
            try {
                Invoke-Draft -Path $file.FullName
                Move-DraftFile -SourcePath $file.FullName -TargetDir $DoneDir | Out-Null
            } catch {
                $failedPath = Move-DraftFile -SourcePath $file.FullName -TargetDir $FailedDir -Suffix "failed"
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
