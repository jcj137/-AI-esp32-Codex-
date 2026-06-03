把 JSON 文件放到这个文件夹，小伙伴后台适配器会自动处理。

支持这三种最常用格式：

{"state":"happy"}
{"event":"start","note":"开始任务"}
{"session":"success","note":"构建通过"}

也支持这种通用格式：

{"type":"session","value":"start","note":"开始修复 bug"}

处理成功后，文件会被移动到：
buddy_inbox_done

处理失败后，文件会被移动到：
buddy_inbox_failed

建议外部程序这样写文件：
1. 先写到 .tmp 文件
2. 写完后再重命名为 .json

这样可以避免适配器读到半截内容。
