param(
    [string]$Prefix = "http://127.0.0.1:8765/",
    [switch]$Once
)

$ErrorActionPreference = "Stop"

$Root = $PSScriptRoot
if (Test-Path "$PSScriptRoot\buddy_config.ps1") {
    . "$PSScriptRoot\buddy_config.ps1"
    if ($Prefix -eq "http://127.0.0.1:8765/") { $Prefix = $BuddyHttpPrefix }
}

$SetState = Join-Path $Root "set_buddy_state.ps1"
$EventScript = Join-Path $Root "buddy_event.ps1"
$SessionScript = Join-Path $Root "buddy_session.ps1"
$ReportScript = Join-Path $Root "buddy_session_report.ps1"
$TaskSubmitScript = Join-Path $Root "submit_buddy_task.ps1"
$HealthScript = Join-Path $Root "buddy_health.ps1"
$DoctorScript = Join-Path $Root "buddy_doctor.ps1"
$StateFile = if ($BuddyStateFile) { $BuddyStateFile } else { Join-Path $Root "buddy_state.txt" }
$TaskDir = if ($BuddyTaskDir) { $BuddyTaskDir } else { Join-Path $Root "buddy_tasks" }
$TaskDoneDir = if ($BuddyTaskDoneDir) { $BuddyTaskDoneDir } else { Join-Path $Root "buddy_tasks_done" }
$TaskFailedDir = if ($BuddyTaskFailedDir) { $BuddyTaskFailedDir } else { Join-Path $Root "buddy_tasks_failed" }
$ValidStates = @("idle", "thinking", "happy", "sad", "speaking", "error")
$ValidEvents = @("start", "thinking", "output", "speaking", "success", "done", "fail", "error", "idle")
$MutexName = "Global\ESP32DesktopBuddyHttpServer"
$createdNew = $false
$mutex = New-Object System.Threading.Mutex($true, $MutexName, [ref]$createdNew)

if (-not $createdNew) {
    Write-Host "Buddy HTTP server is already running."
    Write-Host "Open http://127.0.0.1:8765/ or use stop_buddy.bat to stop it."
    exit 0
}

function Send-Text {
    param(
        [System.Net.HttpListenerResponse]$Response,
        [int]$StatusCode,
        [string]$Text,
        [string]$ContentType = "text/plain; charset=utf-8"
    )

    $bytes = [System.Text.Encoding]::UTF8.GetBytes($Text)
    $Response.StatusCode = $StatusCode
    $Response.ContentType = $ContentType
    $Response.ContentLength64 = $bytes.Length
    $Response.OutputStream.Write($bytes, 0, $bytes.Length)
    $Response.OutputStream.Close()
}

function Get-RequestBody {
    param([System.Net.HttpListenerRequest]$Request)

    if (-not $Request.HasEntityBody) {
        return ""
    }

    $reader = New-Object System.IO.StreamReader($Request.InputStream, $Request.ContentEncoding)
    try {
        return $reader.ReadToEnd()
    } finally {
        $reader.Close()
    }
}

function Get-JsonBody {
    param([System.Net.HttpListenerRequest]$Request)

    $body = Get-RequestBody $Request
    if (-not $body.Trim()) {
        return $null
    }

    return ($body | ConvertFrom-Json)
}

function Set-State {
    param([string]$State)

    $stateValue = $State.Trim().ToLowerInvariant()
    if (-not $ValidStates.Contains($stateValue)) {
        throw "Invalid state '$State'. Valid states: $($ValidStates -join ', ')"
    }

    & powershell -NoProfile -ExecutionPolicy Bypass -File $SetState $stateValue | Out-Null
    return $stateValue
}

function Send-Event {
    param([string]$Event)

    $eventValue = $Event.Trim().ToLowerInvariant()
    if (-not $ValidEvents.Contains($eventValue)) {
        throw "Invalid event '$Event'. Valid events: $($ValidEvents -join ', ')"
    }

    & powershell -NoProfile -ExecutionPolicy Bypass -File $EventScript $eventValue | Out-Null
    return $eventValue
}

function Send-SessionAction {
    param(
        [string]$Action,
        [string]$Note = ""
    )

    $actionValue = $Action.Trim().ToLowerInvariant()
    if (-not @("start", "speaking", "touch", "success", "error", "idle", "status", "clear").Contains($actionValue)) {
        throw "Invalid session action '$Action'. Valid actions: start, speaking, touch, success, error, idle, status, clear"
    }

    if ($Note.Trim()) {
        $output = & powershell -NoProfile -ExecutionPolicy Bypass -File $SessionScript $actionValue $Note 2>&1
    } else {
        $output = & powershell -NoProfile -ExecutionPolicy Bypass -File $SessionScript $actionValue 2>&1
    }
    return ($output | Out-String)
}

function Get-SessionReportText {
    $output = & powershell -NoProfile -ExecutionPolicy Bypass -File $ReportScript 2>&1
    return ($output | Out-String)
}

function Get-HealthJson {
    $output = & powershell -NoProfile -ExecutionPolicy Bypass -File $HealthScript -Json 2>&1
    return ($output | Out-String)
}

function Get-DoctorJson {
    $output = & powershell -NoProfile -ExecutionPolicy Bypass -File $DoctorScript -Json -CheckOnly 2>&1
    return ($output | Out-String)
}

function Submit-Task {
    param(
        [string]$Command,
        [string]$Note = "",
        [int]$ReturnToIdleSeconds = 3
    )

    $commandValue = $Command.Trim()
    if (-not $commandValue) {
        throw "Task command is required."
    }

    $args = @($commandValue)
    if ($Note.Trim()) {
        $args += $Note.Trim()
    }
    if ($ReturnToIdleSeconds -ne 3) {
        $args += @("-ReturnToIdleSeconds", "$ReturnToIdleSeconds")
    }

    $output = & powershell -NoProfile -ExecutionPolicy Bypass -File $TaskSubmitScript @args 2>&1
    return ($output | Out-String)
}

function Get-TaskStatusJson {
    $pending = if (Test-Path $TaskDir) { @(Get-ChildItem -Path $TaskDir -File -Filter *.json -ErrorAction SilentlyContinue).Count } else { 0 }
    $done = if (Test-Path $TaskDoneDir) { @(Get-ChildItem -Path $TaskDoneDir -File -Filter *.json -ErrorAction SilentlyContinue).Count } else { 0 }
    $failed = if (Test-Path $TaskFailedDir) { @(Get-ChildItem -Path $TaskFailedDir -File -Filter *.json -ErrorAction SilentlyContinue).Count } else { 0 }

    return (@{
        pending = $pending
        done = $done
        failed = $failed
        task_dir = $TaskDir
    } | ConvertTo-Json -Compress)
}

function Get-CurrentState {
    if (Test-Path $StateFile) {
        return (Get-Content -Path $StateFile -Raw).Trim()
    }
    return "unknown"
}

function Get-ControlPage {
    return @"
<!doctype html>
<html lang="en">
<head>
  <meta charset="utf-8">
  <meta name="viewport" content="width=device-width, initial-scale=1">
  <title>ESP32 Desktop Buddy</title>
  <style>
    :root {
      color-scheme: light;
      font-family: "Segoe UI", Arial, sans-serif;
      background: #f4f1ea;
      color: #1f2933;
    }
    body {
      margin: 0;
      min-height: 100vh;
      display: grid;
      place-items: center;
    }
    main {
      width: min(720px, calc(100vw - 32px));
      padding: 28px;
    }
    h1 {
      margin: 0 0 8px;
      font-size: 32px;
      letter-spacing: 0;
    }
    .status {
      margin: 0 0 24px;
      font-size: 18px;
      color: #52606d;
    }
    .grid {
      display: grid;
      grid-template-columns: repeat(3, minmax(0, 1fr));
      gap: 12px;
    }
    h2 {
      margin: 28px 0 12px;
      font-size: 20px;
      letter-spacing: 0;
    }
    .task-panel {
      display: grid;
      gap: 10px;
      margin-top: 12px;
    }
    .task-row {
      display: grid;
      grid-template-columns: minmax(0, 1fr) 180px 90px;
      gap: 10px;
    }
    input {
      min-height: 52px;
      border: 2px solid #1f2933;
      border-radius: 8px;
      padding: 0 14px;
      font-size: 16px;
      background: #fff;
      color: #1f2933;
    }
    .task-actions {
      display: grid;
      grid-template-columns: minmax(0, 1fr) 180px;
      gap: 10px;
    }
    button {
      min-height: 74px;
      border: 2px solid #1f2933;
      background: #fffaf0;
      color: #1f2933;
      font-size: 20px;
      font-weight: 700;
      border-radius: 8px;
      cursor: pointer;
    }
    button:hover {
      background: #f7d488;
    }
    button:active {
      transform: translateY(1px);
    }
    pre {
      margin: 24px 0 0;
      padding: 16px;
      min-height: 44px;
      border: 1px solid #bcccdc;
      border-radius: 8px;
      background: #fff;
      white-space: pre-wrap;
    }
    @media (max-width: 560px) {
      main {
        padding: 18px;
      }
      .grid {
        grid-template-columns: repeat(2, minmax(0, 1fr));
      }
      button {
        font-size: 18px;
      }
    }
  </style>
</head>
<body>
  <main>
    <h1>ESP32 Desktop Buddy</h1>
    <p class="status">Current state: <strong id="state">loading</strong></p>
    <section class="grid" aria-label="Buddy states">
      <button data-state="idle">idle</button>
      <button data-state="thinking">thinking</button>
      <button data-state="happy">happy</button>
      <button data-state="sad">sad</button>
      <button data-state="speaking">speaking</button>
      <button data-state="error">error</button>
    </section>
    <h2>AI session</h2>
    <section class="grid" aria-label="AI session">
      <button data-session="start">start</button>
      <button data-session="speaking">speaking</button>
      <button data-session="touch">touch</button>
      <button data-session="success">success</button>
      <button data-session="error">error</button>
      <button data-session="idle">idle</button>
      <button id="reportButton">report</button>
    </section>
    <h2>Task queue</h2>
    <section class="task-panel" aria-label="Task queue">
      <div class="task-row">
        <input id="taskCommand" type="text" placeholder="command">
        <input id="taskNote" type="text" placeholder="note">
        <input id="taskIdle" type="number" min="0" value="3" placeholder="idle s">
      </div>
      <div class="task-actions">
        <button id="taskSubmitButton">queue task</button>
        <button id="taskStatusButton">task status</button>
      </div>
      <button id="healthButton">health</button>
    </section>
    <pre id="log">Ready.</pre>
  </main>
  <script>
    const stateEl = document.getElementById('state');
    const logEl = document.getElementById('log');
    const taskCommandEl = document.getElementById('taskCommand');
    const taskNoteEl = document.getElementById('taskNote');
    const taskIdleEl = document.getElementById('taskIdle');

    async function refresh() {
      const response = await fetch('/status');
      const data = await response.json();
      stateEl.textContent = data.state || 'unknown';
    }

    async function setState(state) {
      logEl.textContent = 'Sending ' + state + '...';
      const response = await fetch('/state/' + encodeURIComponent(state));
      const text = await response.text();
      logEl.textContent = text.trim();
      await refresh();
    }

    async function sendEvent(eventName) {
      logEl.textContent = 'Sending event ' + eventName + '...';
      const response = await fetch('/event/' + encodeURIComponent(eventName));
      const text = await response.text();
      logEl.textContent = text.trim();
      await refresh();
    }

    async function sendSession(action) {
      logEl.textContent = 'Sending session action ' + action + '...';
      const response = await fetch('/session/' + encodeURIComponent(action));
      logEl.textContent = (await response.text()).trim();
      await refresh();
    }

    async function loadReport() {
      logEl.textContent = 'Loading report...';
      const response = await fetch('/report');
      logEl.textContent = await response.text();
      await refresh();
    }

    async function loadTaskStatus() {
      logEl.textContent = 'Loading task status...';
      const response = await fetch('/task/status');
      const data = await response.json();
      logEl.textContent = JSON.stringify(data, null, 2);
    }

    async function loadHealth() {
      logEl.textContent = 'Loading health...';
      const response = await fetch('/health');
      const data = await response.json();
      logEl.textContent = JSON.stringify(data, null, 2);
      await refresh();
    }

    async function submitTask() {
      const command = taskCommandEl.value.trim();
      const note = taskNoteEl.value.trim();
      const idleSeconds = Number(taskIdleEl.value || '3');

      if (!command) {
        logEl.textContent = 'Task command is required.';
        taskCommandEl.focus();
        return;
      }

      logEl.textContent = 'Queueing task...';
      const response = await fetch('/task', {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({
          command,
          note,
          return_to_idle_seconds: idleSeconds
        })
      });
      logEl.textContent = (await response.text()).trim();
      taskCommandEl.value = '';
      taskNoteEl.value = '';
      await refresh();
    }

    document.querySelectorAll('button[data-state]').forEach((button) => {
      button.addEventListener('click', () => setState(button.dataset.state));
    });
    document.querySelectorAll('button[data-event]').forEach((button) => {
      button.addEventListener('click', () => sendEvent(button.dataset.event));
    });
    document.querySelectorAll('button[data-session]').forEach((button) => {
      button.addEventListener('click', () => sendSession(button.dataset.session));
    });
    document.getElementById('reportButton').addEventListener('click', loadReport);
    document.getElementById('taskSubmitButton').addEventListener('click', submitTask);
    document.getElementById('taskStatusButton').addEventListener('click', loadTaskStatus);
    document.getElementById('healthButton').addEventListener('click', loadHealth);

    refresh().catch((error) => {
      stateEl.textContent = 'error';
      logEl.textContent = String(error);
    });
  </script>
</body>
</html>
"@
}

if (-not (Test-Path $SetState)) {
    throw "Cannot find set_buddy_state.ps1: $SetState"
}

if (-not (Test-Path $EventScript)) {
    throw "Cannot find buddy_event.ps1: $EventScript"
}

if (-not (Test-Path $SessionScript)) {
    throw "Cannot find buddy_session.ps1: $SessionScript"
}

if (-not (Test-Path $ReportScript)) {
    throw "Cannot find buddy_session_report.ps1: $ReportScript"
}

if (-not (Test-Path $TaskSubmitScript)) {
    throw "Cannot find submit_buddy_task.ps1: $TaskSubmitScript"
}

if (-not (Test-Path $HealthScript)) {
    throw "Cannot find buddy_health.ps1: $HealthScript"
}

if (-not (Test-Path $DoctorScript)) {
    throw "Cannot find buddy_doctor.ps1: $DoctorScript"
}

$listener = New-Object System.Net.HttpListener
$listener.Prefixes.Add($Prefix)

try {
    $listener.Start()

    Write-Host "Buddy HTTP server"
    Write-Host "Listening: $Prefix"
    Write-Host ""
    Write-Host "Examples:"
    Write-Host "  $($Prefix)state/happy"
    Write-Host "  $($Prefix)event/start"
    Write-Host "  $($Prefix)session/start"
    Write-Host "  $($Prefix)session/touch"
    Write-Host "  $($Prefix)task/status"
    Write-Host "  $($Prefix)state?value=thinking"
    Write-Host "  $($Prefix)status"
    Write-Host "  $($Prefix)health"
    Write-Host "  $($Prefix)doctor"
    Write-Host "  $($Prefix)report"
    Write-Host ""
    Write-Host "Press Ctrl+C to stop."
    Write-Host ""

    while ($listener.IsListening) {
        $context = $listener.GetContext()
        $request = $context.Request
        $response = $context.Response

        try {
            $path = $request.Url.AbsolutePath.Trim("/")
            $method = $request.HttpMethod.ToUpperInvariant()

            if ($path -eq "") {
                Send-Text $response 200 (Get-ControlPage) "text/html; charset=utf-8"
            } elseif ($path -eq "help") {
                Send-Text $response 200 "ESP32 Desktop Buddy HTTP API`nGET /state/happy`nGET /event/start`nGET /session/start`nGET /session/touch`nGET /session/success`nGET /task/status`nPOST /task body={...}`nGET /state?value=thinking`nPOST /state body=happy`nGET /status`nGET /health`nGET /doctor`nGET /report`n"
            } elseif ($path -eq "status") {
                $state = Get-CurrentState
                $json = "{`"state`":`"$state`",`"valid_states`":[`"$($ValidStates -join '","')`"]}"
                Send-Text $response 200 $json "application/json; charset=utf-8"
            } elseif ($path -eq "health") {
                Send-Text $response 200 (Get-HealthJson) "application/json; charset=utf-8"
            } elseif ($path -eq "doctor") {
                Send-Text $response 200 (Get-DoctorJson) "application/json; charset=utf-8"
            } elseif ($path -eq "task/status") {
                Send-Text $response 200 (Get-TaskStatusJson) "application/json; charset=utf-8"
            } elseif ($path -eq "task" -and $method -eq "GET") {
                $commandValue = $request.QueryString["command"]
                $noteValue = $request.QueryString["note"]
                $idleValue = $request.QueryString["idle"]
                if ([string]::IsNullOrWhiteSpace($commandValue)) {
                    throw "Missing query parameter: command"
                }
                $idleSeconds = if ($idleValue -match '^\d+$') { [int]$idleValue } else { 3 }
                Send-Text $response 200 (Submit-Task -Command $commandValue -Note $noteValue -ReturnToIdleSeconds $idleSeconds)
            } elseif ($path -eq "task" -and $method -eq "POST") {
                $payload = Get-JsonBody $request
                if ($null -eq $payload) {
                    throw "Missing JSON body."
                }
                $commandValue = "$($payload.command)".Trim()
                $noteValue = "$($payload.note)".Trim()
                $idleRaw = "$($payload.return_to_idle_seconds)".Trim()
                $idleSeconds = if ($idleRaw -match '^\d+$') { [int]$idleRaw } else { 3 }
                Send-Text $response 200 (Submit-Task -Command $commandValue -Note $noteValue -ReturnToIdleSeconds $idleSeconds)
            } elseif ($path -eq "task/submit" -and $method -eq "GET") {
                $commandValue = $request.QueryString["command"]
                $noteValue = $request.QueryString["note"]
                $idleValue = $request.QueryString["idle"]
                if ([string]::IsNullOrWhiteSpace($commandValue)) {
                    throw "Missing query parameter: command"
                }
                $idleSeconds = if ($idleValue -match '^\d+$') { [int]$idleValue } else { 3 }
                Send-Text $response 200 (Submit-Task -Command $commandValue -Note $noteValue -ReturnToIdleSeconds $idleSeconds)
            } elseif ($path -eq "report") {
                Send-Text $response 200 (Get-SessionReportText)
            } elseif ($path -eq "session" -and $method -eq "GET") {
                $actionValue = $request.QueryString["value"]
                $noteValue = $request.QueryString["note"]
                if ([string]::IsNullOrWhiteSpace($actionValue)) {
                    throw "Missing query parameter: value"
                }
                Send-Text $response 200 (Send-SessionAction -Action $actionValue -Note $noteValue)
            } elseif ($path -eq "session" -and $method -eq "POST") {
                $body = Get-RequestBody $request
                $actionValue = ""
                $noteValue = ""
                if ($body.Trim().StartsWith("{")) {
                    $payload = $body | ConvertFrom-Json
                    $actionValue = "$($payload.action)".Trim()
                    if (-not $actionValue) {
                        $actionValue = "$($payload.value)".Trim()
                    }
                    $noteValue = "$($payload.note)".Trim()
                } else {
                    $actionValue = $body
                }
                Send-Text $response 200 (Send-SessionAction -Action $actionValue -Note $noteValue)
            } elseif ($path.StartsWith("session/") -and $method -eq "GET") {
                $actionValue = $path.Substring("session/".Length)
                $noteValue = $request.QueryString["note"]
                Send-Text $response 200 (Send-SessionAction -Action $actionValue -Note $noteValue)
            } elseif ($path -eq "event" -and $method -eq "GET") {
                $eventValue = $request.QueryString["value"]
                if ([string]::IsNullOrWhiteSpace($eventValue)) {
                    throw "Missing query parameter: value"
                }
                $eventValue = Send-Event $eventValue
                Send-Text $response 200 "event=$eventValue`n"
            } elseif ($path -eq "event" -and $method -eq "POST") {
                $eventValue = Get-RequestBody $request
                $eventValue = Send-Event $eventValue
                Send-Text $response 200 "event=$eventValue`n"
            } elseif ($path.StartsWith("event/") -and $method -eq "GET") {
                $eventValue = $path.Substring("event/".Length)
                $eventValue = Send-Event $eventValue
                Send-Text $response 200 "event=$eventValue`n"
            } elseif ($path -eq "state" -and $method -eq "GET") {
                $state = $request.QueryString["value"]
                if ([string]::IsNullOrWhiteSpace($state)) {
                    throw "Missing query parameter: value"
                }
                $state = Set-State $state
                Send-Text $response 200 "state=$state`n"
            } elseif ($path -eq "state" -and $method -eq "POST") {
                $state = Get-RequestBody $request
                $state = Set-State $state
                Send-Text $response 200 "state=$state`n"
            } elseif ($path.StartsWith("state/") -and $method -eq "GET") {
                $state = $path.Substring("state/".Length)
                $state = Set-State $state
                Send-Text $response 200 "state=$state`n"
            } else {
                Send-Text $response 404 "Not found. Try /help`n"
            }
        } catch {
            Send-Text $response 400 "$($_.Exception.Message)`n"
        }

        if ($Once) {
            break
        }
    }
} finally {
    if ($listener.IsListening) {
        $listener.Stop()
    }
    $listener.Close()
    $mutex.ReleaseMutex() | Out-Null
    $mutex.Dispose()
}
