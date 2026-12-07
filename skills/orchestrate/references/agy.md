# `orchestrate` 宿主操作细则：Antigravity (`agy`)

当主 agent 运行在 Antigravity (`agy`) 时，按以下方式执行轻量 Explore 与会话级 Fork：

## 1. 日常简单 Explore（Hydrogen 轻量模型）

- 调用内置只读子代理：
  ```json
  invoke_subagent(TypeName="research", Model="flash", Role="Codebase Explorer", Prompt="...")
  ```
- **参数注意**：`invoke_subagent` 的 `Model` 参数只接受固定枚举（`"inherit"` / `"flash"` / `"flash_lite"` / `"pro"`）。在 `agy` 中传 **`Model="flash"`** 底层即映射到 **Hydrogen** 模型；切勿直接传 `"hydrogen"` 字符串，否则会触发参数校验报错。

## 2. 会话级 Fork（`swarm` 分支克隆 + 回收销毁）

本技能明确指示调用内置 `swarm` 工具从当前主会话（`coordinator`）克隆完整上下文与当前主模型：

1. **派生审查分支**：
   ```json
   swarm(action="add", name="fork-rev-<N>", fork="coordinator", brief="...")
   ```
   - 不传 `model` 参数（默认自动继承主线程当前选定的模型），保持默认 `workspace="inherit"`。
   - 编号 `<N>` 每次递增（`fork-rev-1`、`fork-rev-2` …），因为被销毁过的成员名不可在同一会话复用。
   - **`brief` 通信写法（必带）**：首次调用 `swarm(action="add")` 的下一轮主线程可能尚未完成 `read_board` 动态挂载，因此必须在 `brief` 中明确指示该子分支：
     > 「本次为只读深度核查，不要修改业务代码。核查完成后，直接调用 `send_message` 工具将结论、证据位置（`文件:行` 或样本 ID）与剩余风险发回父会话 ID（可从启动系统消息的 `sender` 字段获取，或使用主线程在 `brief` 中附上的主会话 ID），发完直接结束本轮，不要调用 `swarm_wait`。」
     *(注：若子分支同时或仅发到了留言板，待主线程挂载 `read_board` 后调用 `read_board` 读取即可。)*
2. **回收并立即销毁**：
   - 主线程收到回传的核查结论后，**立即调用**：
     ```json
     swarm(action="kill", name="fork-rev-<N>")
     ```
     将其永久销毁，避免常驻在成员名单中被后续消息意外唤醒。
3. **异常环境兜底**：
   - 仅当特殊受限环境导致 `swarm` 工具不可用时，才降级使用无历史上下文的 `invoke_subagent(TypeName="self", Model="inherit")`。
