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

$TaskDir = if ($BuddyTaskDir) { $BuddyTaskDir } else { Join-Path $Root "buddy_tasks" }
$DoneDir = if ($BuddyTaskDoneDir) { $BuddyTaskDoneDir } else { Join-Path $Root "buddy_tasks_done" }
$FailedDir = if ($BuddyTaskFailedDir) { $BuddyTaskFailedDir } else { Join-Path $Root "buddy_tasks_failed" }
$Runner = Join-Path $Root "run_with_buddy.ps1"
$MutexName = "Global\ESP32DesktopBuddyTaskRunner"
$createdNew = $false
$mutex = New-Object System.Threading.Mutex($true, $MutexName, [ref]$createdNew)

if (($Mode -eq "watch") -and (-not $createdNew)) {
    Write-Host "Buddy task runner is already running."
    Write-Host "Drop task JSON files into $TaskDir"
    exit 0
}

if (($Mode -eq "once") -and (-not $createdNew)) {
    Write-Host "Buddy task runner is already running."
    Write-Host "Pending task files will be processed automatically."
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

function Get-JsonIntProperty {
    param(
        [object]$Object,
        [string[]]$Names,
        [int]$Default
    )

    foreach ($name in $Names) {
        $property = $Object.PSObject.Properties[$name]
        if ($property -and $null -ne $property.Value) {
            $raw = "$($property.Value)".Trim()
            if ($raw -match '^\d+$') {
                return [int]$raw
            }
        }
    }

    return $Default
}

function Move-TaskFile {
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

function Get-PendingTaskFiles {
    if (-not (Test-Path $TaskDir)) {
        return @()
    }

    return @(Get-ChildItem -Path $TaskDir -File -Filter *.json |
        Sort-Object LastWriteTime, Name)
}

function Invoke-TaskFile {
    param([string]$Path)

    $raw = Get-Content -Path $Path -Raw
    if (-not $raw.Trim()) {
        throw "Task file is empty."
    }

    $json = $raw | ConvertFrom-Json
    $command = Get-JsonStringProperty -Object $json -Names @("command", "cmd", "run", "exec")
    $note = Get-JsonStringProperty -Object $json -Names @("note", "name", "title", "message")
    $returnToIdleSeconds = Get-JsonIntProperty -Object $json -Names @("return_to_idle_seconds", "idle_seconds", "idleDelay") -Default 3

    if (-not $command) {
        throw "Task file must include command/cmd/run/exec."
    }

    Write-Host "Running task: $([System.IO.Path]::GetFileName($Path))"
    if ($note) {
        Write-Host "Note: $note"
    }
    Write-Host "Command: $command"

    $runnerArgs = @(
        "-NoProfile",
        "-ExecutionPolicy", "Bypass",
        "-File", $Runner,
        "-Command", $command,
        "-ReturnToIdleSeconds", "$returnToIdleSeconds"
    )
    if ($note) {
        $runnerArgs += @("-SessionNote", $note)
    }

    & powershell @runnerArgs | Out-Host
    $exitCode = $LASTEXITCODE

    if ($exitCode -eq 0) {
        $donePath = Move-TaskFile -SourcePath $Path -TargetDir $DoneDir
        Write-Host "Task completed. Archived: $donePath"
    } else {
        $failedPath = Move-TaskFile -SourcePath $Path -TargetDir $FailedDir -Suffix "failed"
        $errorPath = [System.IO.Path]::ChangeExtension($failedPath, ".error.txt")
        Set-Content -Path $errorPath -Value "Command failed with exit code $exitCode" -Encoding utf8
        Write-Host "Task failed. Archived: $failedPath"
    }

    return $exitCode
}

Ensure-Directory -Path $TaskDir
Ensure-Directory -Path $DoneDir
Ensure-Directory -Path $FailedDir

if (-not (Test-Path $Runner)) {
    throw "Cannot find run_with_buddy.ps1: $Runner"
}

switch ($Mode) {
    "status" {
        $pending = @(Get-PendingTaskFiles).Count
        Write-Host "Buddy task runner status"
        Write-Host "Tasks:   $TaskDir"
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
            foreach ($file in Get-PendingTaskFiles) {
                try {
                    $exitCode = Invoke-TaskFile -Path $file.FullName
                    $processedCount++
                    if ($exitCode -ne 0) {
                        $failedCount++
                    }
                } catch {
                    $failedPath = Move-TaskFile -SourcePath $file.FullName -TargetDir $FailedDir -Suffix "failed"
                    $errorPath = [System.IO.Path]::ChangeExtension($failedPath, ".error.txt")
                    Set-Content -Path $errorPath -Value $_.Exception.Message -Encoding utf8
                    Write-Host "Failed: $($file.Name)"
                    Write-Host $_.Exception.Message
                    $failedCount++
                }
            }

            Write-Host "Processed $processedCount task file(s), failed $failedCount."
        } finally {
            if ($createdNew) {
                $mutex.ReleaseMutex() | Out-Null
                $mutex.Dispose()
            }
        }
        exit $(if ($failedCount -eq 0) { 0 } else { 1 })
    }
}

Write-Host "Buddy task runner"
Write-Host "Tasks:   $TaskDir"
Write-Host "Done:    $DoneDir"
Write-Host "Failed:  $FailedDir"
Write-Host "Mode:    watch"
Write-Host ""
Write-Host "Drop task JSON files into the tasks folder."
Write-Host "Example:"
Write-Host '  {"command":"echo hello","note":"demo task"}'
Write-Host ""
Write-Host "Press Ctrl+C to stop."
Write-Host ""

try {
    while ($true) {
        foreach ($file in Get-PendingTaskFiles) {
            try {
                Invoke-TaskFile -Path $file.FullName | Out-Null
            } catch {
                $failedPath = Move-TaskFile -SourcePath $file.FullName -TargetDir $FailedDir -Suffix "failed"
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
