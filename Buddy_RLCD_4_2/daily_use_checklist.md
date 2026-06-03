# ESP32 Desktop Buddy Daily Checklist

Use this file when you just want to run the project, not develop it.

## 1. Start

Double-click:

```text
buddy_menu.bat
```

Choose:

```text
1. Ensure / start desktop services
```

Wait until it says the core services are ready.

## 2. Check

In the same menu, choose:

```text
2. Health check
```

Healthy desktop output should show:

```text
MQTT 1884: listening
bridge: True
workflow: True
workflow log: True
text markers: True
state guard: True
session guard: True
```

The ESP32 screen should show:

```text
WiFi: OK
MQTT: OK
IP: 192.168.2.xxx
```

## 3. Quick Screen Test

In the menu, test one or two states:

```text
6. thinking
7. happy
```

Success means the ESP32 screen changes quickly.

`happy`, `sad`, and `error` will return to `idle` automatically after a short delay.

## 4. Use Tool Demos

For plain text marker integration:

```text
12. Demo text markers
```

For real tool templates:

```text
13. Demo Python tool template
14. Demo PowerShell tool template
15. Demo bat tool template
16. Demo local AI workflow
17. Demo local AI error path
18. Demo desktop AI adapter template
19. Check AI provider commands
20. Preview Claude command
21. Preview Codex command
22. Real Claude smoke test
23. Real Codex smoke test
24. Show last desktop AI result
```

Items `22` and `23` really call the computer-side AI command. Use them only when you are ready to spend a small real test call.

## 5. If Something Breaks

In the menu, choose:

```text
3. Full diagnostic report
```

Then send or screenshot:

```text
Quick Summary
Recommendations
```

Also screenshot Arduino IDE:

```text
Tools / Serial Monitor
Baud: 115200
```

Important serial clues:

```text
WiFi connected
MQTT connected
MQTT message
MQTT connect failed
```

## 6. If Computer IP Changes

In the menu, choose:

```text
25. Check computer IP vs Arduino MQTT_HOST
```

If it says BAD, choose:

```text
26. Update Arduino MQTT_HOST to current IP
```

Then open Arduino IDE and upload `Buddy_RLCD_4_2.ino` again.

Before uploading firmware, choose:

```text
27. Firmware upload preflight
```

It checks IP, MQTT, serial ports, and prints the Arduino IDE board settings.

## 7. Cleanup

Every few days, choose:

```text
31. Cleanup logs and old reports
```

This keeps recent logs and reports, and skips files that are currently busy.

## 8. Stop

When you are done, choose:

```text
32. Stop desktop services
```

The ESP32 can stay powered, but MQTT will show disconnected until you start the desktop services again.

## Optional Full Self-Test

After changing project files, choose:

```text
30. Full self-test
```

It checks desktop services, direct states, text markers, auto-idle, and diagnostic report generation.
