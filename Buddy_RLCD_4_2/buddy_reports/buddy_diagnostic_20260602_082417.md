# ESP32 Desktop Buddy Diagnostic Report

- Generated: 2026-06-02T08:24:20
- Project: 'C:\Users\86136\Documents\开发板AI小智项目\Buddy_RLCD_4_2'
- Report: 'C:\Users\86136\Documents\开发板AI小智项目\Buddy_RLCD_4_2\buddy_reports\buddy_diagnostic_20260602_082417.md'

## Quick Summary
- State: 'idle'
- MQTT 1884 listening: 'True'
- Bridge: 'True'
- Workflow: 'True'
- Workflow log: 'True'
- Text markers: 'True'
- State guard: 'True'
- Session guard: 'True'
- Text marker pending: '0'
- Workflow event pending: '0'

## Recommendations
- Desktop services look healthy. If ESP32 screen is not changing, check Arduino IDE Serial Monitor at 115200 and run '.\buddy_cli.bat snapshot'.

## Network
```text

InterfaceAlias IPv4          Gateway    
-------------- ----          -------    
Meta           198.18.0.1    198.18.0.2 
WLAN           192.168.2.162 192.168.2.1



```

## Config Snapshot
```text
BuddyMqttHost=127.0.0.1
BuddyMqttPort=1884
BuddyMqttTopicState=buddy/state
BuddyHttpPrefix=http://127.0.0.1:8765/
StateFile=C:\Users\86136\Documents\开发板AI小智项目\Buddy_RLCD_4_2\buddy_state.txt
WorkflowStateFile=C:\Users\86136\Documents\开发板AI小智项目\Buddy_RLCD_4_2\buddy_workflow_state.json
WorkflowEventsFile=C:\Users\86136\Documents\开发板AI小智项目\Buddy_RLCD_4_2\buddy_workflow_events.ndjson
TextMarkersFile=C:\Users\86136\Documents\开发板AI小智项目\Buddy_RLCD_4_2\buddy_agent_log.txt
HappyReturnToIdleSeconds=8
ErrorReturnToIdleSeconds=15
SadReturnToIdleSeconds=12
```

## Health JSON
```json
{
    "project":  "C:\\Users\\86136\\Documents\\开发板AI小智项目\\Buddy_RLCD_4_2",
    "generated_at":  "2026-06-02T08:24:20",
    "state":  "idle",
    "mqtt":  {
                 "port":  1884,
                 "listening":  true,
                 "pid":  24408
             },
    "services":  {
                     "daemon":  true,
                     "bridge":  true,
                     "http":  false,
                     "inbox":  true,
                     "workflow_adapter":  true,
                     "workflow_events":  true,
                     "text_markers":  true,
                     "state_guard":  true,
                     "task_runner":  false,
                     "draft_runner":  false,
                     "session_guard":  true
                 },
    "queues":  {
                   "inbox":  0,
                   "tasks":  0,
                   "drafts":  0
               },
    "workflow_file":  {
                          "path":  "C:\\Users\\86136\\Documents\\开发板AI小智项目\\Buddy_RLCD_4_2\\buddy_workflow_state.json",
                          "exists":  true,
                          "phase":  "success",
                          "task_id":  "3341ae56-464e-4304-b493-db2fd95ae9d5",
                          "updated_at":  "2026-06-02T08:23:48",
                          "note":  "regression success"
                      },
    "workflow_events_file":  {
                                 "path":  "C:\\Users\\86136\\Documents\\开发板AI小智项目\\Buddy_RLCD_4_2\\buddy_workflow_events.ndjson",
                                 "exists":  true,
                                 "lines":  26,
                                 "processed_lines":  26,
                                 "pending_lines":  0,
                                 "last_phase":  "success",
                                 "last_task_id":  "3341ae56-464e-4304-b493-db2fd95ae9d5",
                                 "last_result":  "ok"
                             },
    "text_markers_file":  {
                              "path":  "C:\\Users\\86136\\Documents\\开发板AI小智项目\\Buddy_RLCD_4_2\\buddy_agent_log.txt",
                              "exists":  true,
                              "lines":  23,
                              "processed_lines":  23,
                              "pending_lines":  0,
                              "last_marker":  "success",
                              "last_phase":  "success",
                              "last_result":  "no-change"
                          },
    "active_session":  null
}
```

## Project Check
```text
Buddy project check
Project: C:\Users\86136\Documents\开发板AI小智项目\Buddy_RLCD_4_2

[OK ] File Buddy_RLCD_4_2.ino
[OK ] File ui_buddy.cpp
[OK ] File ui_buddy.h
[OK ] File buddy_config.ps1
[OK ] File mosquitto_buddy.conf
[OK ] File start_buddy.bat
[OK ] File start_web_buddy.bat
[OK ] File stop_buddy.bat
[OK ] File stop_buddy.ps1
[OK ] File restart_buddy.bat
[OK ] File ensure_buddy.bat
[OK ] File ensure_buddy.ps1
[OK ] File buddy_daemon.bat
[OK ] File send_state.bat
[OK ] File buddy_state.txt
[OK ] File buddy_cli.bat
[OK ] File buddy_cli.ps1
[OK ] File buddy_menu.bat
[OK ] File buddy_event.bat
[OK ] File buddy_event.ps1
[OK ] File buddy_inbox.bat
[OK ] File buddy_inbox.ps1
[OK ] File buddy_workflow_adapter.bat
[OK ] File buddy_workflow_adapter.ps1
[OK ] File buddy_workflow_events.bat
[OK ] File buddy_workflow_events.ps1
[OK ] File append_workflow_event.bat
[OK ] File append_workflow_event.ps1
[OK ] File buddy_text_markers.bat
[OK ] File buddy_text_markers.ps1
[OK ] File append_text_marker.bat
[OK ] File append_text_marker.ps1
[OK ] File buddy_state_guard.bat
[OK ] File buddy_state_guard.ps1
[OK ] File buddy_marker_client.py
[OK ] File demo_python_tool_with_buddy.py
[OK ] File demo_python_tool_with_buddy.bat
[OK ] File buddy_tool_template.ps1
[OK ] File buddy_tool_template.bat
[OK ] File set_workflow_state.bat
[OK ] File set_workflow_state.ps1
[OK ] File demo_ai_events.bat
[OK ] File buddy_session.bat
[OK ] File buddy_session.ps1
[OK ] File buddy_session_report.bat
[OK ] File buddy_session_report.ps1
[OK ] File demo_session.bat
[OK ] File buddy_http_server.bat
[OK ] File buddy_http_server.ps1
[OK ] File send_http_state.bat
[OK ] File open_control_panel.bat
[OK ] File run_with_buddy.bat
[OK ] File run_with_buddy.ps1
[OK ] File demo_command_session.bat
[OK ] File buddy_task_runner.bat
[OK ] File buddy_task_runner.ps1
[OK ] File demo_task_runner.bat
[OK ] File submit_buddy_task.bat
[OK ] File submit_buddy_task.ps1
[OK ] File demo_workflow_adapter.bat
[OK ] File demo_workflow_events.bat
[OK ] File demo_text_markers.bat
[OK ] File buddy_task_drafts.bat
[OK ] File buddy_task_drafts.ps1
[OK ] File buddy_session_guard.bat
[OK ] File buddy_session_guard.ps1
[OK ] File buddy_status.bat
[OK ] File monitor_buddy.bat
[OK ] File buddy_health.bat
[OK ] File buddy_health.ps1
[OK ] File buddy_cleanup.bat
[OK ] File buddy_cleanup.ps1
[OK ] File buddy_regression_test.bat
[OK ] File buddy_regression_test.ps1
[OK ] File buddy_diagnostic_report.bat
[OK ] File buddy_diagnostic_report.ps1
[OK ] File buddy_doctor.bat
[OK ] File buddy_doctor.ps1
[OK ] File buddy_snapshot.bat
[OK ] File buddy_snapshot.ps1
[OK ] File check_ip_config.bat
[OK ] File check_ip_config.ps1
[OK ] File update_mqtt_host_to_current_ip.bat
[OK ] File update_mqtt_host_to_current_ip.ps1
[OK ] File install_startup_shortcut.bat
[OK ] File install_startup_shortcut.ps1
[OK ] File uninstall_startup_shortcut.bat
[OK ] File uninstall_startup_shortcut.ps1
[OK ] File beginner_menu_readme.md
[OK ] File daily_use_checklist.md
[OK ] File idle.bat
[OK ] File thinking.bat
[OK ] File happy.bat
[OK ] File sad.bat
[OK ] File speaking.bat
[OK ] File error.bat

[OK ] Mosquitto broker - C:\Program Files\mosquitto\mosquitto.exe
[OK ] Mosquitto publisher - C:\Program Files\mosquitto\mosquitto_pub.exe
[OK ] Mosquitto subscriber - C:\Program Files\mosquitto\mosquitto_sub.exe
[OK ] MQTT port 1884 listening - PID 24408
[OK ] Wi-Fi adapter has IPv4 - 192.168.2.162
[INFO] Windows startup shortcut installed - optional: run install_startup_shortcut.bat
[INFO] Buddy inbox pending files - 0 in C:\Users\86136\Documents\开发板AI小智项目\Buddy_RLCD_4_2\buddy_inbox
[INFO] Buddy workflow state file - C:\Users\86136\Documents\开发板AI小智项目\Buddy_RLCD_4_2\buddy_workflow_state.json
[INFO] Buddy workflow event log - C:\Users\86136\Documents\开发板AI小智项目\Buddy_RLCD_4_2\buddy_workflow_events.ndjson
[INFO] Buddy text marker log - C:\Users\86136\Documents\开发板AI小智项目\Buddy_RLCD_4_2\buddy_agent_log.txt
[INFO] Buddy task pending files - 0 in C:\Users\86136\Documents\开发板AI小智项目\Buddy_RLCD_4_2\buddy_tasks
[INFO] Buddy task draft pending files - 0 in C:\Users\86136\Documents\开发板AI小智项目\Buddy_RLCD_4_2\buddy_task_drafts
[OK ] Buddy session guard running - PID 5756
[OK ] Buddy workflow adapter running - PID 8124
[OK ] Buddy workflow event adapter running - PID 30680
[OK ] Buddy text marker adapter running - PID 8172
[OK ] Buddy state guard running - PID 7228
[OK ] Arduino MQTT_HOST matches Wi-Fi IP - MQTT_HOST=192.168.2.162 CurrentIP=192.168.2.162

Quick state test:
  .\send_state.bat happy
  .\send_state.bat thinking

Auto repair:
  .\ensure_buddy.bat
```

## Workflow State
```json
{
    "phase":  "success",
    "note":  "regression success",
    "updated_at":  "2026-06-02T08:23:48",
    "source":  "text-marker",
    "task_id":  "3341ae56-464e-4304-b493-db2fd95ae9d5"
}
```

## Recent Buddy Events
```text
2026-06-01 20:39:10 event=success mapped_state=happy note=ensure smoke success source=buddy_event.ps1
2026-06-01 20:53:09 state=thinking source=set_buddy_state.ps1
2026-06-01 20:53:09 event=start mapped_state=thinking note=Python demo started source=buddy_event.ps1
2026-06-01 20:53:17 state=speaking source=set_buddy_state.ps1
2026-06-01 20:53:17 event=speaking mapped_state=speaking note=Python demo is preparing output source=buddy_event.ps1
2026-06-01 20:53:20 state=happy source=set_buddy_state.ps1
2026-06-01 20:53:20 event=success mapped_state=happy note=Python demo finished source=buddy_event.ps1
2026-06-01 20:54:34 state=thinking source=set_buddy_state.ps1
2026-06-01 20:54:34 event=start mapped_state=thinking note=Python demo started source=buddy_event.ps1
2026-06-01 20:54:42 state=speaking source=set_buddy_state.ps1
2026-06-01 20:54:42 event=speaking mapped_state=speaking note=Python demo is preparing output source=buddy_event.ps1
2026-06-01 20:54:44 state=happy source=set_buddy_state.ps1
2026-06-01 20:54:44 event=success mapped_state=happy note=Python demo finished source=buddy_event.ps1
2026-06-01 22:24:09 state=idle source=set_buddy_state.ps1
2026-06-01 22:24:10 state=happy source=set_buddy_state.ps1
2026-06-01 22:24:19 state=idle source=set_buddy_state.ps1
2026-06-02 08:22:41 state=idle source=set_buddy_state.ps1
2026-06-02 08:22:45 state=idle source=set_buddy_state.ps1
2026-06-02 08:22:51 state=thinking source=set_buddy_state.ps1
2026-06-02 08:22:58 state=happy source=set_buddy_state.ps1
2026-06-02 08:23:04 state=sad source=set_buddy_state.ps1
2026-06-02 08:23:11 state=speaking source=set_buddy_state.ps1
2026-06-02 08:23:17 state=error source=set_buddy_state.ps1
2026-06-02 08:23:28 state=thinking source=set_buddy_state.ps1
2026-06-02 08:23:28 event=start mapped_state=thinking note=regression thinking source=buddy_event.ps1
2026-06-02 08:23:39 state=speaking source=set_buddy_state.ps1
2026-06-02 08:23:39 event=speaking mapped_state=speaking note=regression speaking source=buddy_event.ps1
2026-06-02 08:23:51 state=happy source=set_buddy_state.ps1
2026-06-02 08:23:51 event=success mapped_state=happy note=regression success source=buddy_event.ps1
2026-06-02 08:23:59 state=idle source=set_buddy_state.ps1
```

## Recent Text Markers
```text

[buddy:start] text marker chain test
[buddy:speaking] text marker speaking test
[buddy:success] text marker success test
[buddy:idle] text marker adapter no-change check
[buddy:thinking] ensure smoke thinking
[buddy:speaking] ensure smoke speaking
[buddy:success] ensure smoke success
[buddy:start] Python demo started
[buddy:touch] Python demo step 1/3
[buddy:touch] Python demo step 2/3
[buddy:touch] Python demo step 3/3
[buddy:speaking] Python demo is preparing output
[buddy:success] Python demo finished
[buddy:start] Python demo started
[buddy:touch] Python demo step 1/3
[buddy:touch] Python demo step 2/3
[buddy:touch] Python demo step 3/3
[buddy:speaking] Python demo is preparing output
[buddy:success] Python demo finished
[buddy:thinking] regression thinking
[buddy:speaking] regression speaking
[buddy:success] regression success
```

## Recent Workflow Events
```text
{"phase":"thinking","note":"flowlog start test 5","updated_at":"2026-06-01T20:09:04","source":"manual-event-log","task_id":"8195f755-cb74-49cf-8f60-9314e5a55753"}
{"phase":"touch","note":"flowlog heartbeat test 5","updated_at":"2026-06-01T20:09:04","source":"manual-event-log","task_id":"8195f755-cb74-49cf-8f60-9314e5a55753"}
{"phase":"speaking","note":"flowlog speaking test 5","updated_at":"2026-06-01T20:09:04","source":"manual-event-log","task_id":"8195f755-cb74-49cf-8f60-9314e5a55753"}
{"phase":"success","note":"flowlog success test 5","updated_at":"2026-06-01T20:09:04","source":"manual-event-log","task_id":"8195f755-cb74-49cf-8f60-9314e5a55753"}
{"phase":"thinking","note":"text marker chain test","updated_at":"2026-06-01T20:31:34","source":"text-marker","task_id":"55047ba6-0347-46e3-a8af-fe520acef904"}
{"phase":"speaking","note":"text marker speaking test","updated_at":"2026-06-01T20:31:38","source":"text-marker","task_id":"55047ba6-0347-46e3-a8af-fe520acef904"}
{"phase":"success","note":"text marker success test","updated_at":"2026-06-01T20:31:40","source":"text-marker","task_id":"55047ba6-0347-46e3-a8af-fe520acef904"}
{"phase":"idle","note":"text marker adapter no-change check","updated_at":"2026-06-01T20:32:15","source":"text-marker"}
{"phase":"thinking","note":"ensure smoke thinking","updated_at":"2026-06-01T20:38:57","source":"text-marker","task_id":"45760da7-2b2e-436f-977e-5dacf3b0b5c1"}
{"phase":"speaking","note":"ensure smoke speaking","updated_at":"2026-06-01T20:39:02","source":"text-marker","task_id":"45760da7-2b2e-436f-977e-5dacf3b0b5c1"}
{"phase":"success","note":"ensure smoke success","updated_at":"2026-06-01T20:39:07","source":"text-marker","task_id":"45760da7-2b2e-436f-977e-5dacf3b0b5c1"}
{"phase":"thinking","note":"Python demo started","updated_at":"2026-06-01T20:53:06","source":"text-marker","task_id":"d0ecbfe0-1718-4b2b-8df2-71966d2a444c"}
{"phase":"touch","note":"Python demo step 1/3","updated_at":"2026-06-01T20:53:08","source":"text-marker","task_id":"d0ecbfe0-1718-4b2b-8df2-71966d2a444c"}
{"phase":"touch","note":"Python demo step 2/3","updated_at":"2026-06-01T20:53:09","source":"text-marker","task_id":"d0ecbfe0-1718-4b2b-8df2-71966d2a444c"}
{"phase":"touch","note":"Python demo step 3/3","updated_at":"2026-06-01T20:53:09","source":"text-marker","task_id":"d0ecbfe0-1718-4b2b-8df2-71966d2a444c"}
{"phase":"speaking","note":"Python demo is preparing output","updated_at":"2026-06-01T20:53:10","source":"text-marker","task_id":"d0ecbfe0-1718-4b2b-8df2-71966d2a444c"}
{"phase":"success","note":"Python demo finished","updated_at":"2026-06-01T20:53:12","source":"text-marker","task_id":"d0ecbfe0-1718-4b2b-8df2-71966d2a444c"}
{"phase":"thinking","note":"Python demo started","updated_at":"2026-06-01T20:54:31","source":"text-marker","task_id":"7f3de5f1-f913-4040-996b-3a9ee594631e"}
{"phase":"touch","note":"Python demo step 1/3","updated_at":"2026-06-01T20:54:32","source":"text-marker","task_id":"7f3de5f1-f913-4040-996b-3a9ee594631e"}
{"phase":"touch","note":"Python demo step 2/3","updated_at":"2026-06-01T20:54:34","source":"text-marker","task_id":"7f3de5f1-f913-4040-996b-3a9ee594631e"}
{"phase":"touch","note":"Python demo step 3/3","updated_at":"2026-06-01T20:54:35","source":"text-marker","task_id":"7f3de5f1-f913-4040-996b-3a9ee594631e"}
{"phase":"speaking","note":"Python demo is preparing output","updated_at":"2026-06-01T20:54:35","source":"text-marker","task_id":"7f3de5f1-f913-4040-996b-3a9ee594631e"}
{"phase":"success","note":"Python demo finished","updated_at":"2026-06-01T20:54:37","source":"text-marker","task_id":"7f3de5f1-f913-4040-996b-3a9ee594631e"}
{"phase":"thinking","note":"regression thinking","updated_at":"2026-06-02T08:23:26","source":"text-marker","task_id":"3341ae56-464e-4304-b493-db2fd95ae9d5"}
{"phase":"speaking","note":"regression speaking","updated_at":"2026-06-02T08:23:36","source":"text-marker","task_id":"3341ae56-464e-4304-b493-db2fd95ae9d5"}
{"phase":"success","note":"regression success","updated_at":"2026-06-02T08:23:48","source":"text-marker","task_id":"3341ae56-464e-4304-b493-db2fd95ae9d5"}
```

## Recent Session History
```text

id                                   started_at          ended_at            duration_seconds result  note             
--                                   ----------          --------            ---------------- ------  ----             
82507b2b-7ccb-4efd-86e4-6e63a907b2af 2026-06-01T20:09:06 2026-06-01T20:09:12 7                success flowlog start ...
3473d515-3726-4a09-95ac-966a45a433e6 2026-06-01T20:31:36 2026-06-01T20:31:43 7.6              success text marker ch...
17e418ec-5803-4b2e-91b0-4d4fbdf54025 2026-06-01T20:38:58 2026-06-01T20:39:10 12.4             success ensure smoke t...
7fdd7f43-a6ba-42bb-95cf-ad91bfd49f38 2026-06-01T20:53:08 2026-06-01T20:53:20 12.5             success Python demo st...
79e17691-7390-4e94-8c19-5104c8e93e05 2026-06-01T20:54:33 2026-06-01T20:54:45 12.1             success Python demo st...
55309635-af35-43c8-adb0-f15affd32d3d 2026-06-02T08:23:27 2026-06-02T08:23:51 24.4             success regression thi...



```

## What To Screenshot
- This report top section: Quick Summary and Recommendations
- Arduino IDE Serial Monitor at 115200 baud
- ESP32 screen showing Wi-Fi/MQTT/IP/status
- If MQTT looks broken, also run '.\buddy_cli.bat snapshot'
