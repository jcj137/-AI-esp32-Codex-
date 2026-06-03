# ESP32 Desktop Buddy Handoff Summary

This is the project handoff file. It explains what to use, what to edit, and what to avoid.

## Goal

Make the Waveshare ESP32-S3-RLCD-4.2 act as a desktop buddy / emotion display.

Computer side:

- Runs MQTT
- Sends states
- Bridges tools and AI workflows
- Stores API keys if future AI integrations need them

ESP32 side:

- Connects Wi-Fi
- Connects MQTT
- Subscribes to `buddy/state`
- Displays the current state

The ESP32 must not call OpenAI directly and must not contain OpenAI API keys.

## Current State

Project status:

```text
first phase: 99%
second phase: 99%
overall project: 97%
```

Regression test:

```text
17 passed
0 failed
```

## Daily Entry Points

Use:

```text
buddy_menu.bat
daily_use_checklist.md
```

The shortest path:

```text
1. Ensure / start desktop services
2. Health check
6. thinking
7. happy
```

## Main Commands

```powershell
.\buddy_cli.bat ensure
.\buddy_cli.bat health
.\buddy_cli.bat check
.\buddy_cli.bat report-full
.\buddy_cli.bat self-test
.\buddy_cli.bat ipcheck
.\buddy_cli.bat ipfix
.\buddy_cli.bat upload-preflight
.\buddy_cli.bat cleanup
.\buddy_cli.bat stop
```

## Integration Options

Simplest:

```powershell
.\append_text_marker.ps1 start "task started"
.\append_text_marker.ps1 speaking "output"
.\append_text_marker.ps1 success "done"
```

Python:

```python
import buddy_marker_client as buddy

buddy.start("task started")
buddy.speaking("output")
buddy.success("done")
```

Desktop AI adapter template:

```powershell
.\buddy_cli.bat ai-template
.\buddy_cli.bat ai-providers
.\buddy_cli.bat ai-claude-preview
.\buddy_cli.bat ai-codex-preview
.\buddy_cli.bat ai-claude-smoke
.\buddy_cli.bat ai-codex-smoke
.\buddy_cli.bat ai-last
.\desktop_ai_adapter_template.bat --provider command --run "echo hello" "demo task"
.\desktop_ai_adapter_template.bat --list-providers
```

Provider commands are computer-side only: `simulated`, `command`, `claude`, `codex`, and `openai`.
Defaults are `claude -p {prompt}` and `codex exec {prompt}`. OpenAI requires a computer-side command template such as `BUDDY_OPENAI_RUN`.
External provider commands default to a 120-second timeout.
Smoke tests really call Claude/Codex with one tiny prompt.
Last provider output is saved in `desktop_ai_last_result.json`.

IP repair:

```powershell
.\buddy_cli.bat ipcheck
.\buddy_cli.bat ipfix
```

After `ipfix`, upload `Buddy_RLCD_4_2.ino` again.

Upload preflight:

```powershell
.\buddy_cli.bat upload-preflight
```

Append-only event log:

```text
buddy_workflow_events.ndjson
```

Single state file:

```text
buddy_workflow_state.json
```

## Edit These Files

Arduino configuration:

```text
Buddy_RLCD_4_2.ino
```

Desktop configuration:

```text
buddy_config.ps1
```

Daily docs:

```text
daily_use_checklist.md
beginner_menu_readme.md
handoff_summary.md
```

## Do Not Edit These Unless Necessary

```text
display_bsp.cpp
display_bsp.h
adc_bsp.cpp
adc_bsp.h
src/app_bsp/lvgl_bsp.cpp
src/app_bsp/lvgl_bsp.h
```

They are Waveshare/LVGL board support files.

## If It Breaks

Run:

```powershell
.\buddy_cli.bat report-full
```

Then inspect:

```text
Quick Summary
Recommendations
```

Also check Arduino IDE Serial Monitor:

```text
115200 baud
WiFi connected
MQTT connected
MQTT message
MQTT connect failed
```

## Next Logical Work

Good next steps:

- Test the `claude` or `codex` provider with a small prompt after confirming login
- Improve ESP32 UI visuals
- Add proper Chinese font support
- Add richer expressions and lightweight animations
- Package a cleaner release folder
