# Desktop AI Adapter Template

This is the template for future Claude / Codex / OpenAI / local model integration.

It is computer-side only.

Do not put API keys into ESP32 firmware.

## Check Provider Status

Run:

```powershell
.\desktop_ai_adapter_template.bat --list-providers
```

You should see which computer-side commands are ready.

From the beginner menu:

```text
19. Check AI provider commands
20. Preview Claude command
21. Preview Codex command
22. Real Claude smoke test
23. Real Codex smoke test
24. Show last desktop AI result
```

Items `22` and `23` really call the computer-side AI command.

Item `24` shows the last provider output and error details.

## Run Simulated Provider

```powershell
.\buddy_cli.bat ai-template
```

Or:

```powershell
.\desktop_ai_adapter_template.bat --provider simulated "summarize my task"
```

Expected Buddy flow:

```text
thinking -> speaking -> happy -> idle
```

## Dry Run

Dry run prints markers without writing to `buddy_agent_log.txt`:

```powershell
.\desktop_ai_adapter_template.bat --dry-run --provider simulated "test"
```

## Command Provider

You can wrap a local command:

```powershell
.\desktop_ai_adapter_template.bat --provider command --run "echo hello" "local command demo"
```

## Claude Provider

If Claude Code is installed and logged in on the computer, run:

```powershell
.\desktop_ai_adapter_template.bat --provider claude "task"
```

Safer preview first:

```powershell
.\desktop_ai_adapter_template.bat --provider claude --preview-command "task"
```

Limit runtime:

```powershell
.\desktop_ai_adapter_template.bat --provider claude --timeout-seconds 60 "task"
```

Default command template:

```text
claude -p {prompt}
```

Tiny smoke test:

```powershell
.\desktop_ai_claude_smoke.bat
```

## Codex Provider

If Codex CLI is installed and logged in on the computer, run:

```powershell
.\desktop_ai_adapter_template.bat --provider codex "task"
```

Safer preview first:

```powershell
.\desktop_ai_adapter_template.bat --provider codex --preview-command "task"
```

Limit runtime:

```powershell
.\desktop_ai_adapter_template.bat --provider codex --timeout-seconds 60 "task"
```

Default command template:

```text
codex exec --ask-for-approval never --sandbox read-only {prompt}
```

Tiny smoke test:

```powershell
.\desktop_ai_codex_smoke.bat
```

## OpenAI Provider

The OpenAI provider intentionally has no default command yet. Configure a computer-side command template first:

```powershell
$env:BUDDY_OPENAI_RUN = "your-openai-command {prompt}"
.\desktop_ai_adapter_template.bat --provider openai "task"
```

Do not put API keys into ESP32 firmware.

## Custom Provider Command Template

You can override a provider command for one run:

```powershell
.\desktop_ai_adapter_template.bat --provider claude --provider-run "claude -p {prompt}" "task"
```

Supported placeholders:

```text
{prompt}       quoted prompt text
{prompt_file}  quoted path to a temporary prompt file
{prompt_text}  raw prompt text
```

You can also set environment variables on the computer:

```powershell
$env:BUDDY_CLAUDE_RUN = "claude -p {prompt}"
$env:BUDDY_CODEX_RUN = "codex exec {prompt}"
$env:BUDDY_OPENAI_RUN = "your-openai-command {prompt}"
```

The ESP32 still only receives MQTT state messages.

## Timeout Safety

External provider commands have a default timeout:

```text
120 seconds
```

Change it for one run:

```powershell
.\desktop_ai_adapter_template.bat --provider claude --timeout-seconds 60 "task"
```

Use `0` only if you deliberately want no timeout.

## Last Result File

Every real or simulated adapter run updates:

```text
desktop_ai_last_result.json
```

Beginner menu item `24` displays it.

## Edit Provider Logic

Provider logic lives in:

```text
desktop_ai_adapter_template.py
```

Keep the Buddy marker calls:

```python
mark("start", "task started")
mark("touch", "still working")
mark("speaking", "output started")
mark("success", "done")
mark("error", "failed")
```
