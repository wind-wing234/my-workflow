#!/usr/bin/env bash
# 用法：launch.sh <批次目录> <任务名> [-m 模型] [-e effort]
# 提示词 = skill 的 worker.md + 批次 COMMON.md（可无）+ <任务名>.md；在仓库根后台运行。
# 未显式传 -m / -e 时跟随本机 Codex 配置（~/.codex/config.toml）。
# 产物：<任务>.log  <任务>.report.md  <任务>.pid  <任务>.exit  <任务>.expect  <任务>.start  <任务>.end

SCRIPT_SOURCE="${BASH_SOURCE[0]}"
while [ -L "$SCRIPT_SOURCE" ]; do
  SCRIPT_DIR="$(cd -P "$(dirname "$SCRIPT_SOURCE")" && pwd)"
  SCRIPT_SOURCE="$(readlink "$SCRIPT_SOURCE")"
  [[ "$SCRIPT_SOURCE" != /* ]] && SCRIPT_SOURCE="$SCRIPT_DIR/$SCRIPT_SOURCE"
done
BIN_DIR="$(cd -P "$(dirname "$SCRIPT_SOURCE")" && pwd)"
SKILL="$(cd -P "$BIN_DIR/.." && pwd)"

source "$BIN_DIR/_common.sh"

[ $# -ge 2 ] || { sed -n '2,5p' "$0"; exit 2; }
d="$(batch_dir "$1")"; t="$2"; shift 2
model=""; effort=""
while [ $# -gt 0 ]; do
  case "$1" in
    -m) [ $# -ge 2 ] || { echo "-m 需要参数" >&2; exit 2; }; model="$2"; shift 2;;
    -e) [ $# -ge 2 ] || { echo "-e 需要参数" >&2; exit 2; }; effort="$2"; shift 2;;
    *) echo "未知参数 $1" >&2; exit 2;;
  esac
done

[ -f "$d/$t.md" ] || { echo "任务卡不存在：$d/$t.md" >&2; exit 2; }
if is_running "$d" "$t"; then echo "$t 还在运行（pid $(cat "$d/$t.pid")）" >&2; exit 1; fi
if [ -f "$d/$t.log" ]; then echo "$t 已经启动过；续跑用 resume.sh" >&2; exit 1; fi

rm -f "$d/$t.model" "$d/$t.effort"
[ -n "$model" ] && printf '%s\n' "$model" > "$d/$t.model"
[ -n "$effort" ] && printf '%s\n' "$effort" > "$d/$t.effort"

repo="$(repo_root "$d")"
prompt="$(cat "$SKILL/worker.md")"
[ -f "$d/COMMON.md" ] && prompt+=$'\n\n'"$(cat "$d/COMMON.md")"
prompt+=$'\n\n'"$(cat "$d/$t.md")"

out="$d/$t.report.md"
args=(exec)
[ -n "$model" ] && args+=(-m "$model")
[ -n "$effort" ] && args+=(-c "model_reasoning_effort=$effort")
args+=(--dangerously-bypass-approvals-and-sandbox -o "$out" "$prompt")

cd "$repo" || exit 2
spawn_codex "$d" "$t" ">" "$out" "${args[@]}"
echo "$t 已启动：pid $(cat "$d/$t.pid")，${model:-本机默认模型}/${effort:-本机默认effort}，报告将写到 $(basename "$out")"
