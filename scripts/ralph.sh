#!/usr/bin/env bash
# =============================================================================
# Ralph Loop — croptails
# Chạy Claude Code lặp lại với cùng một prompt (PROMPT.md) cho tới khi xong.
# Bộ nhớ giữa các vòng nằm trong repo: specs/BACKLOG.md + PROGRESS.md + CLAUDE.md.
#
# Cách dùng:
#   ./scripts/ralph.sh                      # tối đa 10 vòng, phiên mới mỗi vòng
#   ./scripts/ralph.sh --max 5              # giới hạn số vòng
#   ./scripts/ralph.sh --continue           # nối tiếp phiên Claude gần nhất
#   ./scripts/ralph.sh --budget 0.50        # giới hạn ngân sách mỗi vòng (USD)
#   ./scripts/ralph.sh --model sonnet       # chọn model
#   ./scripts/ralph.sh --dry-run            # chỉ in lệnh, không chạy Claude
#   ./scripts/ralph.sh --yolo               # bỏ mọi kiểm tra quyền (chỉ trong sandbox!)
# =============================================================================
set -euo pipefail

cd "$(dirname "${BASH_SOURCE[0]}")/.."

MAX_ITER=10
MODE="fresh"
PERM="acceptEdits"
BUDGET=""
MODEL=""
DRY_RUN=0
YOLO=0
PROMPT_FILE="PROMPT.md"
BACKLOG_FILE="specs/BACKLOG.md"
PROGRESS_FILE="PROGRESS.md"
DONE_MARK="<promise>COMPLETE</promise>"
RALPH_DIR=".ralph"
LOG_DIR="$RALPH_DIR/logs"
LOCK_DIR="$RALPH_DIR/lock"
CLAUDE_BIN="${RALPH_CLAUDE_BIN:-claude}"
ALLOWED_TOOLS="${RALPH_ALLOWED_TOOLS:-Edit,Write,Read,Glob,Grep,Bash(godot:*),Bash(bash tests/run_all.sh:*),Bash(git:*),Bash(ls:*),Bash(cat:*),Bash(find:*),Bash(grep:*),Bash(head:*),Bash(tail:*),Bash(wc:*),Bash(sed:*),Bash(diff:*),Bash(mkdir:*),Bash(cp:*),Bash(mv:*),Bash(touch:*)}"

usage() {
  cat <<'EOF'
Ralph Loop — croptails

  ./scripts/ralph.sh                      tối đa 10 vòng, phiên mới mỗi vòng
  ./scripts/ralph.sh --max 5              giới hạn số vòng
  ./scripts/ralph.sh --continue           nối tiếp phiên Claude gần nhất
  ./scripts/ralph.sh --budget 0.50        giới hạn ngân sách mỗi vòng (USD)
  ./scripts/ralph.sh --model sonnet       chọn model
  ./scripts/ralph.sh --permission-mode X  acceptEdits (mặc định) | default | plan | ...
  ./scripts/ralph.sh --allow-tools "..."  ghi đè danh sách tool được phép
  ./scripts/ralph.sh --dry-run            chỉ in lệnh, không chạy Claude
  ./scripts/ralph.sh --yolo               bỏ mọi kiểm tra quyền (chỉ trong sandbox!)

Biến môi trường:
  RALPH_CLAUDE_BIN   binary claude (mặc định: claude)
  RALPH_SLEEP        giây nghỉ giữa các vòng (mặc định: 2)
EOF
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --max|-n) MAX_ITER="${2:?Thiếu giá trị cho --max}"; shift 2 ;;
    --continue|-c) MODE="continue"; shift ;;
    --permission-mode) PERM="${2:?Thiếu giá trị cho --permission-mode}"; shift 2 ;;
    --budget) BUDGET="${2:?Thiếu giá trị cho --budget}"; shift 2 ;;
    --model) MODEL="${2:?Thiếu giá trị cho --model}"; shift 2 ;;
    --allow-tools) ALLOWED_TOOLS="${2:?Thiếu giá trị cho --allow-tools}"; shift 2 ;;
    --yolo) YOLO=1; shift ;;
    --dry-run) DRY_RUN=1; shift ;;
    --help|-h) usage; exit 0 ;;
    *) echo "❌ Tùy chọn không hợp lệ: $1"; usage; exit 1 ;;
  esac
done

if ! [[ "$MAX_ITER" =~ ^[0-9]+$ ]] || [[ "$MAX_ITER" -lt 1 ]]; then
  echo "❌ --max phải là số nguyên ≥ 1"; exit 1
fi
[[ -f "$PROMPT_FILE" ]] || { echo "❌ Thiếu $PROMPT_FILE"; exit 1; }
[[ -f "$BACKLOG_FILE" ]] || { echo "❌ Thiếu $BACKLOG_FILE"; exit 1; }
if [[ "$DRY_RUN" -eq 0 ]] && ! command -v "$CLAUDE_BIN" >/dev/null 2>&1; then
  echo "❌ Không tìm thấy '$CLAUDE_BIN'. Cài Claude Code CLI hoặc đặt RALPH_CLAUDE_BIN=/duong/dan/claude"; exit 1
fi

mkdir -p "$LOG_DIR"

if [[ "$DRY_RUN" -eq 0 ]]; then
  if ! mkdir "$LOCK_DIR" 2>/dev/null; then
    echo "❌ Có vẻ một Ralph Loop khác đang chạy ($LOCK_DIR tồn tại)."
    echo "   Nếu chắc chắn không còn tiến trình nào, xóa thư mục $LOCK_DIR rồi chạy lại."
    exit 1
  fi
  trap 'rmdir "$LOCK_DIR" 2>/dev/null || true' EXIT INT TERM
fi

remaining() { grep -cE '^- \[ \]' "$BACKLOG_FILE" 2>/dev/null || true; }
is_git() { git rev-parse --is-inside-work-tree >/dev/null 2>&1; }
# Bỏ qua PROGRESS.md và .ralph để phát hiện vòng không tạo ra thay đổi thực sự
tree_hash() { git status --porcelain -- . ':(exclude)PROGRESS.md' ':(exclude).ralph' 2>/dev/null | sha1sum | cut -d' ' -f1; }

build_args() {
  if [[ "$YOLO" -eq 1 ]]; then
    ARGS=(--dangerously-skip-permissions --print --output-format text)
  else
    ARGS=(-p --output-format text --permission-mode "$PERM" --allowedTools "$ALLOWED_TOOLS")
  fi
  if [[ "$MODE" == "continue" ]]; then
    ARGS+=(--continue)
  else
    ARGS+=(--no-session-persistence)
  fi
  if [[ -n "$BUDGET" ]]; then ARGS+=(--max-budget-usd "$BUDGET"); fi
  if [[ -n "$MODEL" ]]; then ARGS+=(--model "$MODEL"); fi
}

echo "🐢 Ralph Loop — croptails"
echo "   max=$MAX_ITER  mode=$MODE  permission=$([[ "$YOLO" -eq 1 ]] && echo bypassPermissions || echo "$PERM")"
echo "   prompt=$PROMPT_FILE  backlog=$BACKLOG_FILE  còn $(remaining) task '- [ ]'"

stuck=0
prev_hash=""
for ((i=1; i<=MAX_ITER; i++)); do
  ts="$(date +%Y%m%d-%H%M%S)"
  log="$LOG_DIR/iter-$(printf '%03d' "$i")-$ts.log"
  build_args

  echo
  echo "▶ Vòng $i/$MAX_ITER — $ts  (còn $(remaining) task)"

  if [[ "$DRY_RUN" -eq 1 ]]; then
    echo "   [dry-run] $CLAUDE_BIN ${ARGS[*]} < $PROMPT_FILE > $log"
    continue
  fi

  set +e
  "$CLAUDE_BIN" "${ARGS[@]}" < "$PROMPT_FILE" 2>&1 | tee "$log"
  status=${PIPESTATUS[0]}
  set -e

  if grep -qF "$DONE_MARK" "$log"; then
    echo
    echo "✅ Ralph hoàn tất sau $i vòng (thấy dấu hiệu hoàn tất trong output)."
    echo "   Log: $log"
    exit 0
  fi

  if [[ "$status" -ne 0 ]]; then
    echo "⚠️  Claude thoát với mã $status — vẫn tiếp tục vòng kế tiếp (log: $log)"
  fi

  if [[ "$(remaining)" -eq 0 ]]; then
    echo
    echo "✅ Backlog không còn task '- [ ]' nào — Ralph dừng sau $i vòng."
    exit 0
  fi

  if is_git; then
    cur_hash="$(tree_hash)"
    if [[ -n "$prev_hash" && "$cur_hash" == "$prev_hash" ]]; then
      stuck=$((stuck + 1))
    else
      stuck=0
    fi
    prev_hash="$cur_hash"
    if [[ "$stuck" -ge 2 ]]; then
      echo
      echo "⏸  Không có thay đổi thực sự nào trong 2 vòng liên tiếp — dừng để tránh lặp vô ích."
      echo "   Xem $PROGRESS_FILE và log gần nhất: $log"
      exit 3
    fi
  fi

  sleep "${RALPH_SLEEP:-2}"
done

echo
echo "⏸  Đã chạy $MAX_ITER vòng, còn $(remaining) task '- [ ]'. Chạy lại để tiếp tục."
exit 2
