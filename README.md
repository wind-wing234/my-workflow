# my-workflow

多智能体研发编排与 Codex 派单工作流技能集（跨 Antigravity `agy` / Claude Code / Codex 通用）。

## 包含技能

- **[`orchestrate`](./skills/orchestrate/SKILL.md)**：主 Agent 担任研发总指挥（Orchestrator），管理 Handoff 交接文档、澄清模糊需求、拆解与编排任务依赖、调度会话级 Fork / Luna / GPT Sol，并严格把关验收与代码可维护性。
- **[`codex-dispatch`](./skills/codex-dispatch/SKILL.md)**：基于 `codex exec` 的后台批次派发、等待（`wait.sh`）、按轮状态追踪（`status.sh`）、`待裁定` 交互与同会话模型继承返工（`resume.sh`）。

宿主专属调用细则已按渐进式披露拆分至各技能下的 `references/` 目录（[`agy.md`](./skills/orchestrate/references/agy.md) 与 [`claude-code.md`](./skills/orchestrate/references/claude-code.md)）。

## 跨机器安装方式

### 方式一：通过 `skills` CLI 安装

```bash
npx skills add wind-wing234/my-workflow
```

### 方式二：单源共享目录（同时供 `agy` / Claude Code / Codex 使用）

1. 将 `skills/*` 放入 `~/.agents/skills/`（Codex 默认自动识别）：
   ```bash
   mkdir -p ~/.agents/skills
   cp -R skills/orchestrate skills/codex-dispatch ~/.agents/skills/
   ```
2. **Antigravity (`agy`) 全局挂载**：写入 `~/.gemini/config/skills.json`：
   ```json
   {
     "entries": [
       {
         "path": "~/.agents/skills"
       }
     ]
   }
   ```
3. **Claude Code 软链复用**：
   ```bash
   mkdir -p ~/.claude/skills
   ln -s ../../.agents/skills/orchestrate ~/.claude/skills/orchestrate
   ln -s ../../.agents/skills/codex-dispatch ~/.claude/skills/codex-dispatch
   ```
