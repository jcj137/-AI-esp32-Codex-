# ESP32 Desktop Buddy

This project turns a Waveshare ESP32-S3-RLCD-4.2 into a desktop buddy / emotion display.

The computer sends state updates. The ESP32 only displays the state.

Important:

- Do not put OpenAI API keys on the ESP32.
- Do not make the ESP32 call OpenAI directly.
- Keep AI/API integrations on the computer side.

## Daily Use

Start here:

```text
daily_use_checklist.md
buddy_menu.bat
```

Most days, double-click `buddy_menu.bat` and choose:

```text
1. Ensure / start desktop services
2. Health check
6. thinking or 7. happy for a quick screen test
```

## Current Progress

Current estimate:

```text
first phase: 99%
second phase: 99%
overall project: 97%
```

The project currently supports:

- ESP32 screen UI
- Wi-Fi connection
- MQTT connection
- Computer-to-ESP32 state updates
- States: `idle`, `thinking`, `happy`, `sad`, `speaking`, `error`
- Desktop service startup and health checks
- Text marker integration
- Python / PowerShell / bat tool templates
- Local AI workflow demo without API keys
- Desktop AI adapter template with simulated, command, Claude, Codex, and OpenAI provider command support
- Auto return to `idle`
- Diagnostic report generation
- Full regression self-test

## Arduino IDE

Open:

```text
Buddy_RLCD_4_2.ino
```

Board settings:

```text
Board: ESP32S3 Dev Module
USB CDC On Boot: Enabled
CPU Frequency: 240MHz (WiFi)
Flash Size: 16MB
PSRAM: OPI PSRAM
Partition Scheme: 16M Flash (3MB APP/9.9MB FATFS)
USB Mode: Hardware CDC and JTAG
Serial Monitor: 115200
```

Libraries:

```text
LVGL v9
PubSubClient
ArduinoJson
ESP32 board package
```

Edit Wi-Fi and MQTT only near the top of:

```text
Buddy_RLCD_4_2.ino
```

Current MQTT topic:

```text
buddy/state
```

## Files You Usually Open

Daily:

```text
buddy_menu.bat
daily_use_checklist.md
```

Troubleshooting:

```text
buddy_cli.bat report-full
buddy_cli.bat health
buddy_cli.bat check
buddy_cli.bat self-test
buddy_cli.bat ipcheck
buddy_cli.bat ipfix
buddy_cli.bat upload-preflight
```

Configuration:

```text
Buddy_RLCD_4_2.ino
buddy_config.ps1
```

Tool integration:

```text
buddy_marker_client.py
append_text_marker.ps1
local_ai_workflow_demo.py
desktop_ai_adapter_template.py
buddy_tool_template.ps1
buddy_tool_template.bat
```

Check desktop AI provider readiness:

```powershell
.\desktop_ai_adapter_template.bat --list-providers
.\desktop_ai_adapter_template.bat --provider claude --preview-command "task"
.\desktop_ai_adapter_template.bat --provider codex --preview-command "task"
.\desktop_ai_claude_smoke.bat
.\desktop_ai_codex_smoke.bat
.\desktop_ai_last_result.bat
```

The smoke-test scripts really call the computer-side AI command. The ESP32 still only receives MQTT state updates.
The last adapter output is saved in `desktop_ai_last_result.json`.

## Files To Avoid Editing

These are board/display support files copied from Waveshare examples. Do not edit them unless the display driver itself is broken:

```text
display_bsp.cpp
display_bsp.h
adc_bsp.cpp
adc_bsp.h
src/app_bsp/lvgl_bsp.cpp
src/app_bsp/lvgl_bsp.h
```

## Supported State Flow

Basic state control:

```text
idle
thinking
happy
sad
speaking
error
```

Typical AI/tool flow:

```text
start/thinking -> speaking -> success/happy -> idle
error -> idle
```

`happy`, `sad`, and `error` return to `idle` automatically.

## Diagnostics

Generate a report:

```powershell
.\buddy_cli.bat report-full
```

Reports are saved in:

```text
buddy_reports
```

If something breaks, send the `Quick Summary` and `Recommendations` sections.

If the computer IP changes, run:

```powershell
.\buddy_cli.bat ipcheck
.\buddy_cli.bat ipfix
```

Then upload `Buddy_RLCD_4_2.ino` again in Arduino IDE.

Before uploading firmware, run:

```powershell
.\buddy_cli.bat upload-preflight
```

## Regression Test

Run a complete self-test:

```powershell
.\buddy_cli.bat self-test
```

It checks:

- Core services
- Direct state switching
- Text marker chain
- Auto idle
- Diagnostic report generation
- Queue drain status

The latest verified self-test passed 17 checks with 0 failures.
