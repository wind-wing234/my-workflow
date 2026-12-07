#!/usr/bin/env bash
# 用法：status.sh <批次目录> —— 每个任务一行：状态、本轮耗时、本轮报告、累计 token。

SCRIPT_SOURCE="${BASH_SOURCE[0]}"
while [ -L "$SCRIPT_SOURCE" ]; do
  SCRIPT_DIR="$(cd -P "$(dirname "$SCRIPT_SOURCE")" && pwd)"
  SCRIPT_SOURCE="$(readlink "$SCRIPT_SOURCE")"
  [[ "$SCRIPT_SOURCE" != /* ]] && SCRIPT_SOURCE="$SCRIPT_DIR/$SCRIPT_SOURCE"
done
BIN_DIR="$(cd -P "$(dirname "$SCRIPT_SOURCE")" && pwd)"

source "$BIN_DIR/_common.sh"

[ $# -ge 1 ] || { sed -n '2p' "$0"; exit 2; }
d="$(batch_dir "$1")"; now=$(date +%s)
printf '%-28s %-10s %-8s %-24s %s\n' 任务 状态 耗时 本轮报告 token
for card in "$d"/*.md; do
  [ -e "$card" ] || continue
  t="$(basename "$card" .md)"
  case "$t" in COMMON|*.report|*.report.*|*-fb*) continue;; esac
  [ -f "$d/$t.log" ] || [ -f "$d/$t.pid" ] || { printf '%-28s %s\n' "$t" 未启动; continue; }
  st="$(task_state "$d" "$t")"
  el=-
  if [ -f "$d/$t.start" ]; then
    if [ "$st" = 运行中 ]; then
      end_ts="$now"
    elif [ -f "$d/$t.end" ]; then
      end_ts="$(cat "$d/$t.end")"
    else
      end_ts="$(file_mtime "$d/$t.log")"
    fi
    e=$(( end_ts - $(cat "$d/$t.start") ))
    [ "$e" -lt 0 ] && e=0
    el="$((e/60))m$((e%60))s"
  fi
  r="$(current_round_report "$d" "$t")"
  if [ -n "$r" ] && [ -s "$r" ]; then
    r="$(basename "$r")"
  else
    r="-"
  fi
  tok="$(grep -A1 -x 'tokens used' "$d/$t.log" 2>/dev/null | grep -v -x -e 'tokens used' -e '--' | tr -d , | awk '{s+=$1} END{print s+0}')"
  printf '%-28s %-10s %-8s %-24s %s\n' "$t" "$st" "$el" "$r" "$tok"
done
