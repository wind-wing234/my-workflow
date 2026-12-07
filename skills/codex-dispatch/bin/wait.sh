#!/usr/bin/env bash
# 用法：wait.sh <批次目录> <超时秒数>
# 等到开始时在跑的任务里任一个结束（退出 0），或超时（退出 124）；退出前打印 status，
# 超时时再打印仍在运行任务的日志末尾。通过宿主后台命令机制调用。用 pid + kill -0，不用 pgrep -f。

SCRIPT_SOURCE="${BASH_SOURCE[0]}"
while [ -L "$SCRIPT_SOURCE" ]; do
  SCRIPT_DIR="$(cd -P "$(dirname "$SCRIPT_SOURCE")" && pwd)"
  SCRIPT_SOURCE="$(readlink "$SCRIPT_SOURCE")"
  [[ "$SCRIPT_SOURCE" != /* ]] && SCRIPT_SOURCE="$SCRIPT_DIR/$SCRIPT_SOURCE"
done
BIN_DIR="$(cd -P "$(dirname "$SCRIPT_SOURCE")" && pwd)"

source "$BIN_DIR/_common.sh"

[ $# -ge 2 ] || { sed -n '2,4p' "$0"; exit 2; }
d="$(batch_dir "$1")"; limit="$2"
running=()
for p in "$d"/*.pid; do
  [ -e "$p" ] || continue
  t="$(basename "$p" .pid)"
  is_running "$d" "$t" && running+=("$t")
done

if [ ${#running[@]} -eq 0 ]; then
  echo "没有运行中的任务"
  "$BIN_DIR/status.sh" "$d"
  exit 0
fi

echo "等待：${running[*]}（超时 ${limit}s）"
step=5
[ "$limit" -lt 5 ] && step=1
end=$((SECONDS+limit))
while [ $SECONDS -lt $end ]; do
  for t in "${running[@]}"; do
    if ! is_running "$d" "$t"; then
      echo "$t 已结束"
      "$BIN_DIR/status.sh" "$d"
      exit 0
    fi
  done
  sleep "$step"
done

echo "超时 ${limit}s，仍在运行："
"$BIN_DIR/status.sh" "$d"
for t in "${running[@]}"; do
  [ -f "$d/$t.log" ] && { echo "--- $t.log 末尾"; tail -n 5 "$d/$t.log"; }
done
exit 124
