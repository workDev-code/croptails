# PROGRESS — croptails

> Nhật ký của Ralph Loop. Mỗi vòng ghi thêm một mục vào cuối file. Không sửa lại các mục cũ.

## Khởi tạo — 2026-12-25
- Đã thêm `CLAUDE.md` (hiến pháp dự án) và dựng Ralph Loop: `scripts/ralph.sh`, `PROMPT.md`, `specs/BACKLOG.md`, `PROGRESS.md`; ignore `.ralph/`.
- Baseline: `bash tests/run_all.sh` → 2224 passed, 0 failed, 2 known fail trên 25 suite (`ALL SUITES GREEN`, ~6 phút; các suite chicken mô phỏng 60 s thời gian thực).
- Ghi chú cho vòng sau: bắt đầu từ task đầu tiên còn `- [ ]` trong `specs/BACKLOG.md`. Working tree đang có thay đổi chưa commit của chủ dự án (`README.md`, `docs/specs/chicken.md`, `chicken/tests/test_chicken_room.gd` + fixture) — không revert hay ghi đè.
