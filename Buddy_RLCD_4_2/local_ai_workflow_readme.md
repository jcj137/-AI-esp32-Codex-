# Local AI Workflow Demo

This demo behaves like a real desktop AI workflow without using any API key.

It sends Buddy markers through:

```text
buddy_marker_client.py -> buddy_agent_log.txt -> text marker adapter -> workflow events -> ESP32 state
```

During short streaming it sends `speaking` once and does not emit a marker for every output chunk. For real long-running work, send `touch` on a timer such as every 30-60 seconds instead of every token.

## Run

From the project folder:

```powershell
.\buddy_cli.bat ai-demo
```

Or:

```powershell
.\local_ai_workflow_demo.bat "write a short answer"
```

## Expected Buddy States

```text
thinking -> speaking -> happy -> idle
```

For an error-path test:

```powershell
.\buddy_cli.bat ai-demo-fail
```

Expected:

```text
thinking -> error -> idle
```

## Where Real AI Goes Later

Replace the body of `stream_reply()` in:

```text
local_ai_workflow_demo.py
```

Keep calls like:

```python
buddy.start("task started")
buddy.touch("still working")
buddy.speaking("streaming output")
buddy.success("done")
buddy.error("failed")
```

Do not put API keys in ESP32 firmware.
