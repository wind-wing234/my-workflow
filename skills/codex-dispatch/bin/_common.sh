# 各脚本共用：路径解析、批次目录、仓库根、日志头部提取、状态判定与后台启动。被 source，不单独运行。
set -u

abs_dir() {
  (cd "$1" 2>/dev/null && pwd -P) || { echo "目录不存在：$1" >&2; exit 2; }
}

abs_file() {
  local dir base
  dir="$(cd "$(dirname "$1")" 2>/dev/null && pwd -P)" || { echo "路径不存在：$1" >&2; exit 2; }
  base="$(basename "$1")"
  echo "$dir/$base"
}

batch_dir() { abs_dir "$1"; }

# 仓库根：批次目录向上找 .git
repo_root() {
  git -C "$1" rev-parse --show-toplevel 2>/dev/null || { echo "找不到仓库根：$1" >&2; exit 2; }
}

# 跨平台（Linux / macOS）获取文件修改时间戳（秒）
file_mtime() {
  stat -c %Y "$1" 2>/dev/null || stat -f %m "$1" 2>/dev/null || date +%s
}

# 从日志中提取最后一轮 Codex 启动横幅里的字段（model / effort / sid）
log_last_banner_field() {
  local log="$1" want="$2"
  [ -f "$log" ] || return 0
  awk -v want="$want" '
    /^OpenAI Codex / { armed = 1; next }
    armed && /^--------$/ { in_hdr = 1; armed = 0; m = ""; e = ""; sid = ""; next }
    in_hdr && /^--------$/ {
      if (sid != "") {
        if (m != "") last_m = m
        if (e != "") last_e = e
        last_sid = sid
      }
      in_hdr = 0
      next
    }
    in_hdr && /^model: / { m = substr($0, 8) }
    in_hdr && /^reasoning effort: / { e = substr($0, 19) }
    in_hdr && /^session id: / { sid = substr($0, 13) }
    END {
      if (want == "model") print last_m
      else if (want == "effort") print last_e
      else if (want == "sid") print last_sid
    }
  ' "$log"
}

# 提取 session id（兼容横幅与旧日志兜底）
extract_session_id() {
  local log="$1" sid
  sid="$(log_last_banner_field "$log" sid)"
  if [ -z "$sid" ] && [ -f "$log" ]; then
    sid="$(grep -m1 -o 'session id: [0-9a-f-]*' "$log" 2>/dev/null | cut -d' ' -f3)"
  fi
  echo "$sid"
}

# 最新一份已存在的报告：T.report.md、T.report.2.md … 中编号最大的（供旧批次无 .expect 时兜底）
latest_report() {
  local d="$1" t="$2" n=1 f="$1/$2.report.md"
  [ -f "$f" ] || { echo ""; return; }
  while [ -f "$d/$t.report.$((n+1)).md" ]; do n=$((n+1)); f="$d/$t.report.$n.md"; done
  echo "$f"
}

# 下一轮应写入的报告路径（不覆盖已有报告）
next_report() {
  local d="$1" t="$2" n=2
  [ -f "$d/$t.report.md" ] || { echo "$d/$t.report.md"; return; }
  while [ -f "$d/$t.report.$n.md" ]; do n=$((n+1)); done
  echo "$d/$t.report.$n.md"
}

# 本轮报告路径：若有 .expect 则严格返回本轮预期报告，否则退回 latest_report（兼容旧批次）
current_round_report() {
  local d="$1" t="$2" exp
  if [ -f "$d/$t.expect" ]; then
    exp="$(cat "$d/$t.expect")"
    [ -n "$exp" ] && echo "$d/$exp" || echo ""
  else
    latest_report "$d" "$t"
  fi
}

is_running() {
  [ -f "$1/$2.exit" ] && return 1
  local p
  p="$(cat "$1/$2.pid" 2>/dev/null)" && [ -n "$p" ] && kill -0 "$p" 2>/dev/null
}

# 状态判定（严格以本轮为准）：
# 运行中 / 失败(退出码) / 缺报告 / 待回答（本轮报告首非空行为「## 待裁定」） / 完成 / 已结束(无退出码旧任务) / 未启动
task_state() {
  local d="$1" t="$2" r c
  if is_running "$d" "$t"; then echo 运行中; return; fi
  if [ -f "$d/$t.exit" ]; then
    c="$(cat "$d/$t.exit")"
    if [ "$c" != "0" ]; then echo "失败($c)"; return; fi
    r="$(current_round_report "$d" "$t")"
    if [ -z "$r" ] || [ ! -s "$r" ]; then echo 缺报告; return; fi
    if grep -m1 -v '^[[:space:]]*$' "$r" | grep -q '^#*[[:space:]]*待裁定'; then
      echo 待回答
    else
      echo 完成
    fi
  elif [ -f "$d/$t.log" ]; then
    r="$(latest_report "$d" "$t")"
    if [ -n "$r" ] && grep -m1 -v '^[[:space:]]*$' "$r" | grep -q '^#*[[:space:]]*待裁定'; then
      echo 待回答
    else
      echo 已结束
    fi
  else
    echo 未启动
  fi
}

# 后台启动 codex，本轮预期报告写 .expect，结束时间写 .end，退出码写 .exit，pid 写 .pid。
# 参数：批次目录 任务 日志重定向符(>或>>) 本轮报告路径 codex参数...
spawn_codex() {
  local d="$1" t="$2" redir="$3" out="$4"
  shift 4
  local codex_bin
  codex_bin="$(command -v codex 2>/dev/null)" || {
    echo "找不到 codex 命令，请确认已安装并在当前 PATH 中" >&2
    exit 2
  }
  rm -f "$d/$t.exit" "$d/$t.end" "$out"
  basename "$out" > "$d/$t.expect"
  date +%s > "$d/$t.start"
  local q="" a
  for a in "$@"; do q+=" $(printf '%q' "$a")"; done
  nohup bash -c "$(printf '%q' "$codex_bin")$q < /dev/null $redir $(printf '%q' "$d/$t.log") 2>&1; ec=\$?; date +%s > $(printf '%q' "$d/$t.end"); echo \$ec > $(printf '%q' "$d/$t.exit")" >/dev/null 2>&1 &
  echo $! > "$d/$t.pid"
}
