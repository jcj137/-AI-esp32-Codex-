param(
    [switch]$Json,

    [switch]$CheckOnly
)

$ErrorActionPreference = "Stop"

$Root = $PSScriptRoot
$HealthScript = Join-Path $Root "buddy_health.ps1"
$EnsureScript = Join-Path $Root "ensure_buddy.ps1"
$SetState = Join-Path $Root "set_buddy_state.ps1"

function Get-Health {
    if (-not (Test-Path $HealthScript)) {
        throw "Cannot find buddy_health.ps1: $HealthScript"
    }

    $raw = & powershell -NoProfile -ExecutionPolicy Bypass -File $HealthScript -Json
    return ($raw | Out-String | ConvertFrom-Json)
}

function Add-Action {
    param(
        [System.Collections.Generic.List[object]]$Actions,
        [string]$Name,
        [string]$Result,
        [string]$Detail = ""
    )

    $Actions.Add([pscustomobject]@{
        name = $Name
        result = $Result
        detail = $Detail
    }) | Out-Null
}

$actions = New-Object System.Collections.Generic.List[object]
$before = Get-Health

if (-not $before.mqtt.listening -or -not $before.services.bridge -or -not $before.services.inbox -or -not $before.services.workflow_adapter -or -not $before.services.workflow_events -or -not $before.services.text_markers -or -not $before.services.state_guard -or -not $before.services.session_guard) {
    if ($CheckOnly) {
        Add-Action -Actions $actions -Name "ensure" -Result "needed" -Detail "Core services are not all running."
    } else {
        Add-Action -Actions $actions -Name "ensure" -Result "started" -Detail "Starting Buddy desktop services."
        & powershell -NoProfile -ExecutionPolicy Bypass -File $EnsureScript | Out-Host
    }
} else {
    Add-Action -Actions $actions -Name "ensure" -Result "skipped" -Detail "Core services already look ready."
}

$afterEnsure = Get-Health

if ($afterEnsure.queues.inbox -gt 0) {
    Add-Action -Actions $actions -Name "inbox" -Result "pending" -Detail "$($afterEnsure.queues.inbox) file(s) waiting."
} else {
    Add-Action -Actions $actions -Name "inbox" -Result "ok" -Detail "No pending inbox files."
}

if ($afterEnsure.queues.tasks -gt 0) {
    Add-Action -Actions $actions -Name "tasks" -Result "pending" -Detail "$($afterEnsure.queues.tasks) task file(s) waiting."
} else {
    Add-Action -Actions $actions -Name "tasks" -Result "ok" -Detail "No pending task files."
}

if ($afterEnsure.queues.drafts -gt 0) {
    Add-Action -Actions $actions -Name "drafts" -Result "pending" -Detail "$($afterEnsure.queues.drafts) draft file(s) waiting."
} else {
    Add-Action -Actions $actions -Name "drafts" -Result "ok" -Detail "No pending draft files."
}

if ($CheckOnly) {
    Add-Action -Actions $actions -Name "state-test" -Result "skipped" -Detail "CheckOnly mode does not write state."
} elseif (Test-Path $SetState) {
    & powershell -NoProfile -ExecutionPolicy Bypass -File $SetState idle | Out-Host
    Add-Action -Actions $actions -Name "state-test" -Result "sent" -Detail "Wrote idle test state."
} else {
    Add-Action -Actions $actions -Name "state-test" -Result "failed" -Detail "Cannot find set_buddy_state.ps1."
}

$after = Get-Health
$ok = [bool]($after.mqtt.listening -and $after.services.bridge -and $after.services.inbox -and $after.services.workflow_adapter -and $after.services.workflow_events -and $after.services.text_markers -and $after.services.state_guard -and $after.services.session_guard)
$checkOnlyValue = [bool]$CheckOnly
$actionArray = @($actions.ToArray())

$result = New-Object psobject -Property ([ordered]@{
    ok = $ok
    check_only = $checkOnlyValue
    before = $before
    after = $after
    actions = $actionArray
})

if ($Json) {
    $result | ConvertTo-Json -Depth 8
    exit $(if ($ok) { 0 } else { 1 })
}

Write-Host ""
Write-Host "Buddy doctor"
Write-Host "OK: $ok"
Write-Host "CheckOnly: $checkOnlyValue"
Write-Host ""
Write-Host "Actions:"
foreach ($action in $actions) {
    Write-Host "  $($action.name): $($action.result) - $($action.detail)"
}
Write-Host ""
Write-Host "After:"
Write-Host "  state:         $($after.state)"
Write-Host "  mqtt:          $($after.mqtt.listening)"
Write-Host "  bridge:        $($after.services.bridge)"
Write-Host "  inbox:         $($after.services.inbox)"
Write-Host "  workflow:      $($after.services.workflow_adapter)"
Write-Host "  workflow log:  $($after.services.workflow_events)"
Write-Host "  text markers:  $($after.services.text_markers)"
Write-Host "  state guard:   $($after.services.state_guard)"
Write-Host "  session guard: $($after.services.session_guard)"
Write-Host "  queues:        inbox=$($after.queues.inbox), tasks=$($after.queues.tasks), drafts=$($after.queues.drafts)"

exit $(if ($ok) { 0 } else { 1 })
