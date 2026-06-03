Put .txt or .md draft files here.

Supported examples:

command: echo hello
note: demo task
return_to_idle_seconds: 3

session: start
note: AI task started

event: success
note: work finished

state: happy

Successful draft files move to:
buddy_task_drafts_done

Failed draft files move to:
buddy_task_drafts_failed
