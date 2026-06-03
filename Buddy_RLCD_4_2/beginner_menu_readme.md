# Desktop Buddy Beginner Menu

Use this entry first:

```text
buddy_menu.bat
```

Double-click it and choose from the menu.

For the shortest daily workflow, read:

```text
daily_use_checklist.md
```

## Recommended Daily Flow

1. Choose `1. Ensure / start desktop services`
2. Choose `2. Health check`
3. Choose `5-10` to test a single screen state
4. Choose `3. Full diagnostic report` if something looks wrong

## Menu Items

- `Ensure / start desktop services`: starts MQTT, bridge, workflow helpers, text marker adapter, and auto-idle guard
- `Health check`: checks desktop service status
- `Full diagnostic report`: creates a report you can screenshot or send
- `Open web control panel`: opens the local browser control panel
- `Send state`: sends idle/thinking/happy/sad/speaking/error
- `Demo text markers`: tests plain text marker integration
- `Demo Python/PowerShell/bat tool template`: tests real-tool integration templates
- `Demo local AI workflow`: tests a realistic local AI-style flow without API keys
- `Demo local AI error path`: tests failure handling
- `Demo desktop AI adapter template`: tests the computer-side provider template for future Claude/Codex/OpenAI adapters
- `Check AI provider commands`: shows whether Claude/Codex/OpenAI computer-side commands are ready
- `Preview Claude/Codex command`: shows the command that would run without calling the AI provider
- `Real Claude/Codex smoke test`: really calls the computer-side AI command with one tiny prompt
- `Show last desktop AI result`: shows the last provider output and error details
- `Check computer IP vs Arduino MQTT_HOST`: checks whether the ESP32 firmware points to this computer
- `Update Arduino MQTT_HOST to current IP`: edits the Arduino sketch after the computer IP changes
- `Firmware upload preflight`: checks IP, MQTT, serial ports, and Arduino IDE settings before upload
- `Snapshot MQTT messages`: checks MQTT messages from the buddy topics
- `Full self-test`: runs a complete regression test
- `Cleanup logs and old reports`: trims large logs and keeps recent diagnostic reports
- `Stop desktop services`: stops desktop helper services

## When Something Breaks

Choose:

```text
3. Full diagnostic report
```

Then screenshot the `Quick Summary` and `Recommendations` sections.
