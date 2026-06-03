把任务 JSON 文件放到这个文件夹，buddy_task_runner 会自动执行命令。

示例：

{"command":"echo hello","note":"demo task"}

支持字段：

command  要执行的命令
note     任务备注，会进入会话历史
return_to_idle_seconds  完成后几秒回到 idle，默认 3

处理成功后，文件会移动到：
buddy_tasks_done

处理失败后，文件会移动到：
buddy_tasks_failed

安全提醒：
这里面的 command 会在你的电脑上执行。只把你信任的任务文件放进来。
