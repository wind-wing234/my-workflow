# `codex-dispatch` 宿主操作细则：Claude Code

当主 agent 运行在 Claude Code 时，按以下方式调用脚本与挂载等待：

## 1. 启动与续跑

- 直接通过 Bash 工具调用 `<本技能目录>/bin/launch.sh` 与 `<本技能目录>/bin/resume.sh`（脚本内部已通过 `nohup` 将 `codex exec` 放入后台并立即返回 pid，无需额外加 `&`）。

## 2. `wait.sh` 后台等待

- 调用 `<本技能目录>/bin/wait.sh <批次目录> <超时秒>` 时，**必须在 Bash 工具中开启 `run_in_background: true`**，避免阻塞当前前台回合。
- 收到后台命令结束通知后，根据退出码（`0` 表示已有任务结束，进入状态检查与验收；`124` 表示超时，查看其附带的 `status` 与日志末尾后可将超时翻倍再挂，上限 `1800` 秒）继续推进。
