# `codex-dispatch` 宿主操作细则：Antigravity (`agy`)

当主 agent 运行在 Antigravity (`agy`) 时，执行本技能脚本须遵守以下沙箱与后台规范：

## 1. `launch.sh` 与 `resume.sh` 必须绕过禁网沙箱

- `agy` 的 `run_command` 默认运行在无网络沙箱（`BypassSandbox: false`）中。若在默认沙箱内启动 `bin/launch.sh` 或 `bin/resume.sh`，派生出的后台 `codex exec` 进程会继承禁网限制导致无法访问 API 直接报错失败。
- **规则**：
  - 执行 **`bin/launch.sh`** 和 **`bin/resume.sh`** 时，`run_command` **必须设置 `BypassSandbox: true`**（单独执行该启动命令，不要把写文件等本地前置操作用 `&&` 串在同一条命令里）。
  - 其余所有本地操作（`bin/status.sh`、`bin/wait.sh`、读写任务卡与反馈文件、读取 `.report.md` 报告）均无需联网，一律保持默认沙箱（`BypassSandbox: false`）自动免审运行。

## 2. `wait.sh` 后台挂载与自动唤醒

- 运行 `bin/wait.sh <批次目录> <超时秒>` 时，使用默认沙箱下的 `run_command` 并将其转入后台（例如设置较短的 `WaitMsBeforeAsync: 500`~`2000`，可按需配合 `NotificationTimeoutSeconds`）。
- 挂载后台任务后直接结束当前回合（或并行处理其他无依赖工作）：当任一在跑 worker 结束（退出码 `0`）或到达超时阈值（退出码 `124`）时，系统会自动唤醒主 agent，**严禁循环轮询状态或用 shell `sleep` 阻塞**。
