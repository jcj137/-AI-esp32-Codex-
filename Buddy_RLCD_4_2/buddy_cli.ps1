param(
    [Parameter(Position = 0)]
    [string]$Command = "help",

    [Parameter(Position = 1)]
    [string]$Value = "",

    [Parameter(ValueFromRemainingArguments = $true)]
    [string[]]$Rest = @()
)

$ErrorActionPreference = "Stop"
$Root = $PSScriptRoot
$ValidStates = @("idle", "thinking", "happy", "sad", "speaking", "error")

function Show-Help {
    Write-Host "ESP32 Desktop Buddy CLI"
    Write-Host ""
    Write-Host "Usage:"
    Write-Host "  buddy_cli.bat state happy"
    Write-Host "  buddy_cli.bat event start"
    Write-Host "  buddy_cli.bat event success"
    Write-Host "  buddy_cli.bat session start `"task note`""
    Write-Host "  buddy_cli.bat session touch `"heartbeat`""
    Write-Host "  buddy_cli.bat session status"
    Write-Host "  buddy_cli.bat exec `"echo hello`""
    Write-Host "  buddy_cli.bat task-submit `"echo hello`" `"demo note`""
    Write-Host "  buddy_cli.bat report"
    Write-Host "  buddy_cli.bat report-full"
    Write-Host "  buddy_cli.bat status"
    Write-Host "  buddy_cli.bat health"
    Write-Host "  buddy_cli.bat health-json"
    Write-Host "  buddy_cli.bat doctor"
    Write-Host "  buddy_cli.bat doctor-json"
    Write-Host "  buddy_cli.bat check"
    Write-Host "  buddy_cli.bat upload-preflight"
    Write-Host "  buddy_cli.bat self-test"
    Write-Host "  buddy_cli.bat cleanup"
    Write-Host "  buddy_cli.bat cleanup-dry"
    Write-Host "  buddy_cli.bat demo"
    Write-Host "  buddy_cli.bat events"
    Write-Host "  buddy_cli.bat session-demo"
    Write-Host "  buddy_cli.bat snapshot"
    Write-Host "  buddy_cli.bat monitor"
    Write-Host "  buddy_cli.bat inbox"
    Write-Host "  buddy_cli.bat inbox-once"
    Write-Host "  buddy_cli.bat inbox-status"
    Write-Host "  buddy_cli.bat flow-watch"
    Write-Host "  buddy_cli.bat flow-once"
    Write-Host "  buddy_cli.bat flow-status"
    Write-Host "  buddy_cli.bat flow-set thinking `"task note`""
    Write-Host "  buddy_cli.bat flow-demo"
    Write-Host "  buddy_cli.bat flowlog-watch"
    Write-Host "  buddy_cli.bat flowlog-once"
    Write-Host "  buddy_cli.bat flowlog-status"
    Write-Host "  buddy_cli.bat flowlog-append thinking `"task note`""
    Write-Host "  buddy_cli.bat flowlog-demo"
    Write-Host "  buddy_cli.bat mark-watch"
    Write-Host "  buddy_cli.bat mark-once"
    Write-Host "  buddy_cli.bat mark-status"
    Write-Host "  buddy_cli.bat mark-append thinking `"task note`""
    Write-Host "  buddy_cli.bat mark-demo"
    Write-Host "  buddy_cli.bat py-demo"
    Write-Host "  buddy_cli.bat ai-demo"
    Write-Host "  buddy_cli.bat ai-demo-fail"
    Write-Host "  buddy_cli.bat ai-template"
    Write-Host "  buddy_cli.bat ai-providers"
    Write-Host "  buddy_cli.bat ai-claude-preview"
    Write-Host "  buddy_cli.bat ai-codex-preview"
    Write-Host "  buddy_cli.bat ai-claude-smoke"
    Write-Host "  buddy_cli.bat ai-codex-smoke"
    Write-Host "  buddy_cli.bat ai-last"
    Write-Host "  buddy_cli.bat ps-template"
    Write-Host "  buddy_cli.bat bat-template"
    Write-Host "  buddy_cli.bat task-watch"
    Write-Host "  buddy_cli.bat task-once"
    Write-Host "  buddy_cli.bat task-status"
    Write-Host "  buddy_cli.bat draft-watch"
    Write-Host "  buddy_cli.bat draft-once"
    Write-Host "  buddy_cli.bat draft-status"
    Write-Host "  buddy_cli.bat guard-watch"
    Write-Host "  buddy_cli.bat guard-once"
    Write-Host "  buddy_cli.bat guard-status"
    Write-Host "  buddy_cli.bat stateguard-watch"
    Write-Host "  buddy_cli.bat stateguard-once"
    Write-Host "  buddy_cli.bat stateguard-status"
    Write-Host "  buddy_cli.bat http"
    Write-Host "  buddy_cli.bat panel"
    Write-Host "  buddy_cli.bat web"
    Write-Host "  buddy_cli.bat ensure"
    Write-Host "  buddy_cli.bat start"
    Write-Host "  buddy_cli.bat stop"
    Write-Host "  buddy_cli.bat restart"
    Write-Host ""
    Write-Host "States: $($ValidStates -join ', ')"
}

function Get-Note {
    if ($Rest.Count -eq 0) {
        return ""
    }

    return ($Rest -join " ")
}

function Invoke-Bat {
    param(
        [string]$Name,
        [string[]]$ArgumentList = @()
    )

    $path = Join-Path $Root $Name
    if (-not (Test-Path $path)) {
        throw "Cannot find $Name"
    }

    & $path @ArgumentList
    exit $LASTEXITCODE
}

function Invoke-PowerShellFile {
    param(
        [string]$Name,
        [string[]]$ArgumentList = @()
    )

    $path = Join-Path $Root $Name
    if (-not (Test-Path $path)) {
        throw "Cannot find $Name"
    }

    & powershell -NoProfile -ExecutionPolicy Bypass -File $path @ArgumentList
    exit $LASTEXITCODE
}

$cmd = $Command.Trim().ToLowerInvariant()

switch ($cmd) {
    { $_ -in @("help", "-h", "--help", "/?") } {
        Show-Help
        exit 0
    }

    "state" {
        $state = $Value.Trim().ToLowerInvariant()
        if (-not $ValidStates.Contains($state)) {
            Write-Host "Invalid state: $Value"
            Write-Host "Valid states: $($ValidStates -join ', ')"
            exit 1
        }
        Invoke-PowerShellFile "set_buddy_state.ps1" @($state)
    }

    "event" {
        $event = $Value.Trim().ToLowerInvariant()
        if (-not $event) {
            Write-Host "Missing event. Use: start, speaking, success, error, idle"
            exit 1
        }
        $note = Get-Note
        if ($note) {
            Invoke-PowerShellFile "buddy_event.ps1" @($event, $note)
        } else {
            Invoke-PowerShellFile "buddy_event.ps1" @($event)
        }
    }

    "session" {
        $action = $Value.Trim().ToLowerInvariant()
        if (-not $action) {
            Write-Host "Missing session action. Use: start, speaking, touch, success, error, status, clear"
            exit 1
        }
        $note = Get-Note
        if ($note) {
            Invoke-PowerShellFile "buddy_session.ps1" @($action, $note)
        } else {
            Invoke-PowerShellFile "buddy_session.ps1" @($action)
        }
    }

    "report" {
        Invoke-PowerShellFile "buddy_session_report.ps1"
    }

    "report-full" {
        Invoke-PowerShellFile "buddy_diagnostic_report.ps1"
    }

    { $_ -in @("exec", "run") } {
        $commandText = $Value
        $restText = Get-Note
        if ($restText) {
            if ($commandText) {
                $commandText = "$commandText $restText"
            } else {
                $commandText = $restText
            }
        }

        if (-not $commandText.Trim()) {
            Write-Host "Missing command. Example:"
            Write-Host "  buddy_cli.bat exec `"echo hello`""
            exit 1
        }

        Invoke-PowerShellFile "run_with_buddy.ps1" @($commandText)
    }

    "status" {
        Invoke-PowerShellFile "buddy_status.ps1"
    }

    "health" {
        Invoke-PowerShellFile "buddy_health.ps1"
    }

    "health-json" {
        Invoke-PowerShellFile "buddy_health.ps1" @("-Json")
    }

    "doctor" {
        Invoke-PowerShellFile "buddy_doctor.ps1"
    }

    "doctor-json" {
        Invoke-PowerShellFile "buddy_doctor.ps1" @("-Json")
    }

    "check" {
        Invoke-PowerShellFile "check_buddy.ps1"
    }

    "upload-preflight" {
        Invoke-PowerShellFile "firmware_upload_preflight.ps1"
    }

    "self-test" {
        Invoke-PowerShellFile "buddy_regression_test.ps1"
    }

    "cleanup" {
        Invoke-PowerShellFile "buddy_cleanup.ps1"
    }

    "cleanup-dry" {
        Invoke-PowerShellFile "buddy_cleanup.ps1" @("-DryRun")
    }

    "ipcheck" {
        Invoke-PowerShellFile "check_ip_config.ps1"
    }

    "ipfix" {
        Invoke-PowerShellFile "update_mqtt_host_to_current_ip.ps1"
    }

    "demo" {
        Invoke-Bat "demo_states.bat"
    }

    "events" {
        Invoke-Bat "demo_ai_events.bat"
    }

    "session-demo" {
        Invoke-Bat "demo_session.bat"
    }

    "workflow" {
        Invoke-Bat "simulate_ai_workflow.bat"
    }

    "task" {
        Invoke-Bat "ai_task.bat"
    }

    "snapshot" {
        Invoke-PowerShellFile "buddy_snapshot.ps1"
    }

    "monitor" {
        Invoke-Bat "monitor_buddy.bat"
    }

    "inbox" {
        Invoke-Bat "buddy_inbox.bat"
    }

    "inbox-once" {
        Invoke-PowerShellFile "buddy_inbox.ps1" @("-Mode", "once")
    }

    "inbox-status" {
        Invoke-PowerShellFile "buddy_inbox.ps1" @("-Mode", "status")
    }

    "flow-watch" {
        Invoke-Bat "buddy_workflow_adapter.bat"
    }

    "flow-once" {
        Invoke-PowerShellFile "buddy_workflow_adapter.ps1" @("-Mode", "once")
    }

    "flow-status" {
        Invoke-PowerShellFile "buddy_workflow_adapter.ps1" @("-Mode", "status")
    }

    "flow-set" {
        $phase = $Value.Trim().ToLowerInvariant()
        if (-not $phase) {
            Write-Host "Missing workflow phase. Example:"
            Write-Host "  buddy_cli.bat flow-set thinking `"task note`""
            exit 1
        }
        $note = Get-Note
        if ($note) {
            Invoke-PowerShellFile "set_workflow_state.ps1" @($phase, $note)
        } else {
            Invoke-PowerShellFile "set_workflow_state.ps1" @($phase)
        }
    }

    "flow-demo" {
        Invoke-Bat "demo_workflow_adapter.bat"
    }

    "flowlog-watch" {
        Invoke-Bat "buddy_workflow_events.bat"
    }

    "flowlog-once" {
        Invoke-PowerShellFile "buddy_workflow_events.ps1" @("-Mode", "once")
    }

    "flowlog-status" {
        Invoke-PowerShellFile "buddy_workflow_events.ps1" @("-Mode", "status")
    }

    "flowlog-append" {
        $phase = $Value.Trim().ToLowerInvariant()
        if (-not $phase) {
            Write-Host "Missing workflow log phase. Example:"
            Write-Host "  buddy_cli.bat flowlog-append thinking `"task note`""
            exit 1
        }
        $note = Get-Note
        if ($note) {
            Invoke-PowerShellFile "append_workflow_event.ps1" @($phase, $note)
        } else {
            Invoke-PowerShellFile "append_workflow_event.ps1" @($phase)
        }
    }

    "flowlog-demo" {
        Invoke-Bat "demo_workflow_events.bat"
    }

    "mark-watch" {
        Invoke-Bat "buddy_text_markers.bat"
    }

    "mark-once" {
        Invoke-PowerShellFile "buddy_text_markers.ps1" @("-Mode", "once")
    }

    "mark-status" {
        Invoke-PowerShellFile "buddy_text_markers.ps1" @("-Mode", "status")
    }

    "mark-append" {
        $marker = $Value.Trim().ToLowerInvariant()
        if (-not $marker) {
            Write-Host "Missing marker. Example:"
            Write-Host "  buddy_cli.bat mark-append thinking `"task note`""
            exit 1
        }
        $note = Get-Note
        if ($note) {
            Invoke-PowerShellFile "append_text_marker.ps1" @($marker, $note)
        } else {
            Invoke-PowerShellFile "append_text_marker.ps1" @($marker)
        }
    }

    "mark-demo" {
        Invoke-Bat "demo_text_markers.bat"
    }

    "py-demo" {
        Invoke-Bat "demo_python_tool_with_buddy.bat"
    }

    "ai-demo" {
        Invoke-Bat "local_ai_workflow_demo.bat"
    }

    "ai-demo-fail" {
        Invoke-Bat "local_ai_workflow_fail_demo.bat"
    }

    "ai-template" {
        $argumentList = @()
        if ($Value) {
            $argumentList += $Value
        }
        if ($Rest.Count -gt 0) {
            $argumentList += $Rest
        }
        Invoke-Bat "desktop_ai_adapter_template.bat" $argumentList
    }

    "ai-providers" {
        Invoke-Bat "desktop_ai_provider_status.bat"
    }

    "ai-claude-preview" {
        Invoke-Bat "desktop_ai_claude_preview.bat"
    }

    "ai-codex-preview" {
        Invoke-Bat "desktop_ai_codex_preview.bat"
    }

    "ai-claude-smoke" {
        Invoke-Bat "desktop_ai_claude_smoke.bat"
    }

    "ai-codex-smoke" {
        Invoke-Bat "desktop_ai_codex_smoke.bat"
    }

    "ai-last" {
        Invoke-PowerShellFile "desktop_ai_last_result.ps1"
    }

    "ps-template" {
        Invoke-PowerShellFile "buddy_tool_template.ps1"
    }

    "bat-template" {
        Invoke-Bat "buddy_tool_template.bat"
    }

    "task-watch" {
        Invoke-Bat "buddy_task_runner.bat"
    }

    "task-once" {
        Invoke-PowerShellFile "buddy_task_runner.ps1" @("-Mode", "once")
    }

    "task-status" {
        Invoke-PowerShellFile "buddy_task_runner.ps1" @("-Mode", "status")
    }

    "task-submit" {
        $commandText = $Value
        if (-not $commandText.Trim()) {
            Write-Host "Missing task command. Example:"
            Write-Host "  buddy_cli.bat task-submit `"echo hello`" `"demo note`""
            exit 1
        }

        $note = Get-Note
        if ($note) {
            Invoke-PowerShellFile "submit_buddy_task.ps1" @($commandText, $note)
        } else {
            Invoke-PowerShellFile "submit_buddy_task.ps1" @($commandText)
        }
    }

    "draft-watch" {
        Invoke-Bat "buddy_task_drafts.bat"
    }

    "draft-once" {
        Invoke-PowerShellFile "buddy_task_drafts.ps1" @("-Mode", "once")
    }

    "draft-status" {
        Invoke-PowerShellFile "buddy_task_drafts.ps1" @("-Mode", "status")
    }

    "guard-watch" {
        Invoke-Bat "buddy_session_guard.bat"
    }

    "guard-once" {
        Invoke-PowerShellFile "buddy_session_guard.ps1" @("-Mode", "once")
    }

    "guard-status" {
        Invoke-PowerShellFile "buddy_session_guard.ps1" @("-Mode", "status")
    }

    "stateguard-watch" {
        Invoke-Bat "buddy_state_guard.bat"
    }

    "stateguard-once" {
        Invoke-PowerShellFile "buddy_state_guard.ps1" @("-Mode", "once")
    }

    "stateguard-status" {
        Invoke-PowerShellFile "buddy_state_guard.ps1" @("-Mode", "status")
    }

    "http" {
        Invoke-Bat "buddy_http_server.bat"
    }

    "panel" {
        Invoke-Bat "open_control_panel.bat"
    }

    "web" {
        Invoke-Bat "start_web_buddy.bat"
    }

    "ensure" {
        Invoke-Bat "ensure_buddy.bat"
    }

    "start" {
        Invoke-Bat "start_buddy.bat"
    }

    "stop" {
        Invoke-Bat "stop_buddy.bat"
    }

    "restart" {
        Invoke-Bat "restart_buddy.bat"
    }

    default {
        if ($ValidStates.Contains($cmd)) {
            Invoke-PowerShellFile "set_buddy_state.ps1" @($cmd)
        }

        Write-Host "Unknown command: $Command"
        Write-Host ""
        Show-Help
        exit 1
    }
}
