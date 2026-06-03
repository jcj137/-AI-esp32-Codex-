param(
    [switch]$Open,

    [int]$RecentLines = 30
)

$ErrorActionPreference = "Continue"

$Root = $PSScriptRoot
if (Test-Path "$PSScriptRoot\buddy_config.ps1") {
    . "$PSScriptRoot\buddy_config.ps1"
}

$ReportDir = Join-Path $Root "buddy_reports"
$StateFile = if ($BuddyStateFile) { $BuddyStateFile } else { Join-Path $Root "buddy_state.txt" }
$EventsLog = if ($BuddyEventsLog) { $BuddyEventsLog } else { Join-Path $Root "buddy_events.log" }
$SessionHistoryFile = if ($BuddySessionHistoryFile) { $BuddySessionHistoryFile } else { Join-Path $Root "buddy_session_history.csv" }
$WorkflowStateFile = if ($BuddyWorkflowStateFile) { $BuddyWorkflowStateFile } else { Join-Path $Root "buddy_workflow_state.json" }
$WorkflowEventsFile = if ($BuddyWorkflowEventsFile) { $BuddyWorkflowEventsFile } else { Join-Path $Root "buddy_workflow_events.ndjson" }
$TextMarkersFile = if ($BuddyTextMarkersFile) { $BuddyTextMarkersFile } else { Join-Path $Root "buddy_agent_log.txt" }
$HealthScript = Join-Path $Root "buddy_health.ps1"
$CheckScript = Join-Path $Root "check_buddy.ps1"

function Add-Line {
    param(
        [System.Collections.Generic.List[string]]$Lines,
        [string]$Text = ""
    )

    $Lines.Add($Text) | Out-Null
}

function Add-CodeBlock {
    param(
        [System.Collections.Generic.List[string]]$Lines,
        [string[]]$Content,
        [string]$Language = "text"
    )

    $fence = ([string][char]96) * 3
    Add-Line $Lines ($fence + $Language)
    foreach ($line in $Content) {
        Add-Line $Lines $line
    }
    Add-Line $Lines $fence
}

function Get-CommandOutput {
    param([scriptblock]$Command)

    try {
        return @(& $Command 2>&1 | ForEach-Object { "$_" })
    } catch {
        return @("ERROR: $($_.Exception.Message)")
    }
}

function Read-TextFileTail {
    param([string]$Path)

    if (-not (Test-Path $Path)) {
        return @("missing: $Path")
    }

    $lines = @(Get-Content -Path $Path -Tail $RecentLines -ErrorAction SilentlyContinue)
    if ($lines.Count -eq 0) {
        return @("(empty)")
    }

    return $lines
}

function Read-JsonSummary {
    param([string]$Path)

    if (-not (Test-Path $Path)) {
        return @("missing: $Path")
    }

    try {
        $raw = Get-Content -Path $Path -Raw
        if (-not $raw.Trim()) {
            return @("(empty)")
        }
        $json = $raw | ConvertFrom-Json
        return @($json | ConvertTo-Json -Depth 6)
    } catch {
        return @("invalid json: $($_.Exception.Message)")
    }
}

function Get-WifiSummary {
    $configs = @(Get-NetIPConfiguration -ErrorAction SilentlyContinue |
        Where-Object { $_.IPv4Address -and $_.NetAdapter.Status -eq "Up" } |
        Select-Object InterfaceAlias, @{
            Name = "IPv4"
            Expression = { ($_.IPv4Address | Select-Object -First 1).IPAddress }
        }, @{
            Name = "Gateway"
            Expression = { ($_.IPv4DefaultGateway | Select-Object -First 1).NextHop }
        })

    if ($configs.Count -eq 0) {
        return @("No active IPv4 network adapter found.")
    }

    return @($configs | Format-Table -AutoSize | Out-String)
}

function Get-Health {
    if (-not (Test-Path $HealthScript)) {
        return $null
    }

    try {
        $raw = & powershell -NoProfile -ExecutionPolicy Bypass -File $HealthScript -Json
        return ($raw | Out-String | ConvertFrom-Json)
    } catch {
        return $null
    }
}

function Get-Recommendations {
    param([object]$Health)

    $items = New-Object System.Collections.Generic.List[string]
    if (-not $Health) {
        $items.Add("- Health JSON failed. Run '.\buddy_cli.bat health' and screenshot the output.") | Out-Null
        return $items.ToArray()
    }

    if (-not $Health.mqtt.listening) {
        $items.Add("- MQTT is not listening. Run '.\buddy_cli.bat ensure'.") | Out-Null
    }
    if (-not $Health.services.bridge) {
        $items.Add("- File-to-MQTT bridge is not running. Run '.\buddy_cli.bat ensure'.") | Out-Null
    }
    if (-not $Health.services.workflow_adapter) {
        $items.Add("- Workflow adapter is not running. Run '.\buddy_cli.bat ensure'.") | Out-Null
    }
    if (-not $Health.services.workflow_events) {
        $items.Add("- Workflow event adapter is not running. Run '.\buddy_cli.bat ensure'.") | Out-Null
    }
    if (-not $Health.services.text_markers) {
        $items.Add("- Text marker adapter is not running. Run '.\buddy_cli.bat ensure'.") | Out-Null
    }
    if (-not $Health.services.state_guard) {
        $items.Add("- State guard is not running. Run '.\buddy_cli.bat ensure'.") | Out-Null
    }
    if (-not $Health.services.session_guard) {
        $items.Add("- Session guard is not running. Run '.\buddy_cli.bat ensure'.") | Out-Null
    }
    if ($Health.workflow_events_file.pending_lines -gt 0) {
        $items.Add("- Workflow event log has pending lines. Run '.\buddy_cli.bat flowlog-status' and wait a few seconds.") | Out-Null
    }
    if ($Health.text_markers_file.pending_lines -gt 0) {
        $items.Add("- Text marker log has pending lines. Run '.\buddy_cli.bat mark-status' and wait a few seconds.") | Out-Null
    }
    if ($items.Count -eq 0) {
        $items.Add("- Desktop services look healthy. If ESP32 screen is not changing, check Arduino IDE Serial Monitor at 115200 and run '.\buddy_cli.bat snapshot'.") | Out-Null
    }

    return $items.ToArray()
}

if (-not (Test-Path $ReportDir)) {
    New-Item -ItemType Directory -Path $ReportDir | Out-Null
}

$stamp = Get-Date -Format "yyyyMMdd_HHmmss"
$ReportPath = Join-Path $ReportDir "buddy_diagnostic_$stamp.md"
$health = Get-Health
$lines = New-Object System.Collections.Generic.List[string]

Add-Line $lines "# ESP32 Desktop Buddy Diagnostic Report"
Add-Line $lines ""
Add-Line $lines ("- Generated: " + (Get-Date).ToString("s"))
Add-Line $lines "- Project: '$Root'"
Add-Line $lines "- Report: '$ReportPath'"
Add-Line $lines ""

Add-Line $lines "## Quick Summary"
if ($health) {
    Add-Line $lines "- State: '$($health.state)'"
    Add-Line $lines "- MQTT 1884 listening: '$($health.mqtt.listening)'"
    Add-Line $lines "- Bridge: '$($health.services.bridge)'"
    Add-Line $lines "- Workflow: '$($health.services.workflow_adapter)'"
    Add-Line $lines "- Workflow log: '$($health.services.workflow_events)'"
    Add-Line $lines "- Text markers: '$($health.services.text_markers)'"
    Add-Line $lines "- State guard: '$($health.services.state_guard)'"
    Add-Line $lines "- Session guard: '$($health.services.session_guard)'"
    Add-Line $lines "- Text marker pending: '$($health.text_markers_file.pending_lines)'"
    Add-Line $lines "- Workflow event pending: '$($health.workflow_events_file.pending_lines)'"
} else {
    Add-Line $lines "- Health JSON unavailable."
}
Add-Line $lines ""

Add-Line $lines "## Recommendations"
foreach ($item in Get-Recommendations -Health $health) {
    Add-Line $lines $item
}
Add-Line $lines ""

Add-Line $lines "## Network"
Add-CodeBlock $lines (Get-WifiSummary)
Add-Line $lines ""

Add-Line $lines "## Config Snapshot"
$configLines = @(
    "BuddyMqttHost=$BuddyMqttHost",
    "BuddyMqttPort=$BuddyMqttPort",
    "BuddyMqttTopicState=$BuddyMqttTopicState",
    "BuddyHttpPrefix=$BuddyHttpPrefix",
    "StateFile=$StateFile",
    "WorkflowStateFile=$WorkflowStateFile",
    "WorkflowEventsFile=$WorkflowEventsFile",
    "TextMarkersFile=$TextMarkersFile",
    "HappyReturnToIdleSeconds=$BuddyHappyReturnToIdleSeconds",
    "ErrorReturnToIdleSeconds=$BuddyErrorReturnToIdleSeconds",
    "SadReturnToIdleSeconds=$BuddySadReturnToIdleSeconds"
)
Add-CodeBlock $lines $configLines
Add-Line $lines ""

Add-Line $lines "## Health JSON"
if ($health) {
    Add-CodeBlock $lines @($health | ConvertTo-Json -Depth 8) "json"
} else {
    Add-CodeBlock $lines @("Health unavailable.")
}
Add-Line $lines ""

Add-Line $lines "## Project Check"
if (Test-Path $CheckScript) {
    Add-CodeBlock $lines (Get-CommandOutput { & powershell -NoProfile -ExecutionPolicy Bypass -File $CheckScript })
} else {
    Add-CodeBlock $lines @("missing: $CheckScript")
}
Add-Line $lines ""

Add-Line $lines "## Workflow State"
Add-CodeBlock $lines (Read-JsonSummary -Path $WorkflowStateFile) "json"
Add-Line $lines ""

Add-Line $lines "## Recent Buddy Events"
Add-CodeBlock $lines (Read-TextFileTail -Path $EventsLog)
Add-Line $lines ""

Add-Line $lines "## Recent Text Markers"
Add-CodeBlock $lines (Read-TextFileTail -Path $TextMarkersFile)
Add-Line $lines ""

Add-Line $lines "## Recent Workflow Events"
Add-CodeBlock $lines (Read-TextFileTail -Path $WorkflowEventsFile)
Add-Line $lines ""

Add-Line $lines "## Recent Session History"
if (Test-Path $SessionHistoryFile) {
    Add-CodeBlock $lines (Get-CommandOutput { Import-Csv -Path $SessionHistoryFile | Select-Object -Last 10 | Format-Table -AutoSize | Out-String })
} else {
    Add-CodeBlock $lines @("No session history file yet.")
}
Add-Line $lines ""

Add-Line $lines "## What To Screenshot"
Add-Line $lines "- This report top section: Quick Summary and Recommendations"
Add-Line $lines "- Arduino IDE Serial Monitor at 115200 baud"
Add-Line $lines "- ESP32 screen showing Wi-Fi/MQTT/IP/status"
Add-Line $lines "- If MQTT looks broken, also run '.\buddy_cli.bat snapshot'"

$lines | Set-Content -Path $ReportPath -Encoding utf8

Write-Host "Diagnostic report created:"
Write-Host $ReportPath

if ($Open) {
    Start-Process -FilePath $ReportPath
}
