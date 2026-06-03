# Buddy Session Guard

The session guard prevents the buddy from staying in `thinking` or `speaking` forever when an external AI workflow starts a session but never sends success or error.

Default behavior:

```text
timeout: 1800 seconds
action: error
```

`buddy_daemon.bat` starts the guard automatically. The commands below are still useful for manual checks and standalone runs.

Commands:

```powershell
.\buddy_cli.bat guard-status
.\buddy_cli.bat guard-once
.\buddy_cli.bat guard-watch
```

The guard only touches active session state. It does not run external commands.

## Heartbeat / touch

As of 2026-06-01, the guard timeout is based on inactivity, not total session runtime.

Useful commands:

```powershell
.\buddy_cli.bat session start "long task"
.\buddy_cli.bat session touch "still running"
.\buddy_cli.bat session success "done"
```

If a long-running tool sends `touch` periodically, the guard will keep the session alive.
`run_with_buddy.ps1` now sends heartbeat touches automatically while a command is still running.
