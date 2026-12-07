#!/usr/bin/env bash
# 用法：resume.sh <批次目录> <任务名> <反馈文件> [-m 模型] [-e effort]
# 在原会话中后台续跑；默认继承该任务上一轮实际使用的模型与 effort（显式传参才覆盖）。
# 日志追加，报告另存为下一个编号（<任务>.report.N.md），旧报告保留。

SCRIPT_SOURCE="${BASH_SOURCE[0]}"
while [ -L "$SCRIPT_SOURCE" ]; do
  SCRIPT_DIR="$(cd -P "$(dirname "$SCRIPT_SOURCE")" && pwd)"
  SCRIPT_SOURCE="$(readlink "$SCRIPT_SOURCE")"
  [[ "$SCRIPT_SOURCE" != /* ]] && SCRIPT_SOURCE="$SCRIPT_DIR/$SCRIPT_SOURCE"
done
BIN_DIR="$(cd -P "$(dirname "$SCRIPT_SOURCE")" && pwd)"

source "$BIN_DIR/_common.sh"

[ $# -ge 3 ] || { sed -n '2,4p' "$0"; exit 2; }
d="$(batch_dir "$1")"; t="$2"; fb="$(abs_file "$3")"; shift 3
model=""; effort=""
while [ $# -gt 0 ]; do
  case "$1" in
    -m) [ $# -ge 2 ] || { echo "-m 需要参数" >&2; exit 2; }; model="$2"; shift 2;;
    -e) [ $# -ge 2 ] || { echo "-e 需要参数" >&2; exit 2; }; effort="$2"; shift 2;;
    *) echo "未知参数 $1" >&2; exit 2;;
  esac
done

[ -f "$fb" ] || { echo "反馈文件不存在：$fb" >&2; exit 2; }
if is_running "$d" "$t"; then echo "$t 还在运行（pid $(cat "$d/$t.pid")）" >&2; exit 1; fi

sid="$(extract_session_id "$d/$t.log")"
[ -n "$sid" ] || { echo "日志里找不到 session id：$d/$t.log" >&2; exit 2; }

# 继承上一轮模型与 effort：命令行显式参数 > 已记录的 .model/.effort > 日志最后一轮横幅
if [ -z "$model" ]; then
  if [ -f "$d/$t.model" ]; then
    model="$(cat "$d/$t.model")"
  else
    model="$(log_last_banner_field "$d/$t.log" model)"
  fi
fi
if [ -z "$effort" ]; then
  if [ -f "$d/$t.effort" ]; then
    effort="$(cat "$d/$t.effort")"
  else
    effort="$(log_last_banner_field "$d/$t.log" effort)"
  fi
fi

[ -n "$model" ] && printf '%s\n' "$model" > "$d/$t.model"
[ -n "$effort" ] && printf '%s\n' "$effort" > "$d/$t.effort"

out="$(next_report "$d" "$t")"
repo="$(repo_root "$d")"
printf '\n===== resume %s 反馈 %s → %s =====\n' "$(date '+%F %T')" "$(basename "$fb")" "$(basename "$out")" >> "$d/$t.log"

args=(exec resume)
[ -n "$model" ] && args+=(-m "$model")
[ -n "$effort" ] && args+=(-c "model_reasoning_effort=$effort")
args+=(--dangerously-bypass-approvals-and-sandbox -o "$out" "$sid" "$(cat "$fb")")

cd "$repo" || exit 2
spawn_codex "$d" "$t" ">>" "$out" "${args[@]}"
echo "$t 已续跑：pid $(cat "$d/$t.pid")，${model:-本机默认模型}/${effort:-本机默认effort}，报告将写到 $(basename "$out")"
