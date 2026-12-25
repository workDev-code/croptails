# Ralph Loop — croptails

Bạn đang chạy trong **Ralph Loop**: một vòng lặp tự động gọi Claude Code nhiều lần với cùng prompt này.
Mỗi vòng là một phiên mới, **không nhớ vòng trước** — bộ nhớ duy nhất của bạn là các file trong repo.
Hãy làm việc như một kỹ sư kỷ luật: đọc kỹ, làm gọn, kiểm chứng, ghi lại.

## 1. Đọc trước khi làm (theo thứ tự)

1. `CLAUDE.md` — hiến pháp dự án: kiến trúc, convention GDScript, quy tắc test, quy trình, gotchas.
2. `specs/BACKLOG.md` — danh sách việc còn lại. **Đây là nguồn sự thật duy nhất** về "còn gì phải làm".
3. `PROGRESS.md` — nhật ký các vòng trước (đã làm gì, đang vướng gì, ghi chú cho vòng sau).
4. Tài liệu liên quan tới task: `docs/architecture.md`, `docs/decisions.md` (D1–D10), `docs/roadmap.md`, `docs/specs/chicken.md`, `docs/ui_theme.md`.

Quy ước trong `specs/BACKLOG.md`:
- `- [ ]` = chưa xong → Ralph được phép làm.
- `- [x]` = đã xong.
- `- [~]` = đang chờ dữ liệu/quyết định từ chủ dự án → **bỏ qua**, không tính vào điều kiện hoàn tất.

## 2. Mỗi vòng chỉ làm đúng một việc

1. Chọn task **đầu tiên** còn `- [ ]` trong `specs/BACKLOG.md`. Không nhảy cóc, không làm nhiều task một lúc.
2. Nếu task bị phụ thuộc dữ liệu/quyết định chưa có: đổi task đó thành `- [~]` kèm lý do ngắn, ghi vào `PROGRESS.md`, rồi chọn task `- [ ]` kế tiếp.
3. Thực hiện task đó cho đến khi xong hẳn theo Definition of Done trong `CLAUDE.md` (feature-first, content là data, không autoload, test mới, cập nhật docs liên quan, ghi quyết định mới vào `docs/decisions.md` nếu có).
4. Kiểm chứng bắt buộc trước khi kết thúc vòng:
   - Trong lúc làm có thể chạy nhanh suite liên quan: `godot --headless --path . --script <feature>/tests/test_<x>.gd` (nếu chưa có `.godot/` cache thì chạy `godot --headless --path . --import` trước).
   - Bắt buộc trước khi kết thúc: `bash tests/run_all.sh` — phải kết thúc `ALL SUITES GREEN` (exit 0), 0 failed, 0 setup error. Bộ test chạy **~6 phút** (các suite chicken mô phỏng 60 giây thời gian thực) — dùng timeout đủ lớn (>= 10 phút).
   - Nếu `run_all.sh` báo `KNOWN FIXED`: promote assertion đó sang `check()` (và cập nhật README + PROGRESS).
   - Không được thêm `KNOWN FAIL` mới cho lỗi mới. Chỉ task sửa known fail mới được đổi known fail → check.
   - Task có thay đổi giao diện/scene: kiểm tra bằng test room tương ứng nếu chạy được headless, hoặc ghi rõ vào PROGRESS.md là chưa kiểm tra mắt.
5. Khi xong: đổi `- [ ]` → `- [x]` trong `specs/BACKLOG.md` và **ghi thêm vào cuối `PROGRESS.md`** theo định dạng ở mục 5.
6. Khi chưa xong hoặc bị chặn: **không** đánh dấu `[x]`; ghi rõ lý do, những gì đã thử và bước tiếp theo vào `PROGRESS.md`, rồi dừng vòng.

## 3. Quy tắc cứng

- Tuân thủ `CLAUDE.md` tuyệt đối: feature-first, không autoload cho game state, content là data (`.tres` + catalog), không thêm addon/dependency, không sửa `.godot/`.
- Không xóa task khỏi `specs/BACKLOG.md`; chỉ được đổi trạng thái `[ ]` → `[x]` hoặc `[~]` (kèm lý do). Nếu phát hiện việc bắt buộc mới, thêm vào **cuối** file với tiền tố `[Ralph]`.
- Không sửa `scripts/ralph.sh`, `PROMPT.md`, `.ralph/` trừ khi chính task yêu cầu; `PROGRESS.md` chỉ được ghi thêm vào cuối, không sửa mục cũ.
- Không `git commit` / `git push` trừ khi task yêu cầu rõ. Không `git checkout` / `git reset` / `git stash` đè lên thay đổi đang có của chủ dự án (working tree có thể đang dở).
- Không để lại placeholder, test bị skip, hay thay đổi dở dang làm hỏng `run_all.sh`. Nếu thay đổi làm hỏng, sửa hoặc revert trước khi kết thúc vòng.
- Mỗi vòng là một phiên mới: đừng trông chờ trí nhớ vòng trước; mọi trạng thái phải nằm trong file.
- Khi tạo script mới: Godot sinh file `.gd.uid` lúc import — giữ lại các file `.gd.uid` (đừng xóa, đừng ignore).
- Viết code, comment, tài liệu kỹ thuật bằng tiếng Anh (ngôn ngữ tài liệu repo); trả lời cuối vòng bằng tiếng Việt.
- Nếu không còn task `- [ ]` nào: không sửa code, chỉ kiểm tra lại `bash tests/run_all.sh` rồi in dấu hiệu hoàn tất.

## 4. Kết thúc vòng — dấu hiệu hoàn tất

- Nếu sau vòng này `specs/BACKLOG.md` **không còn dòng `- [ ]` nào**, hãy in **đúng dòng sau ở cuối câu trả lời** (và chỉ khi đó):

`<promise>COMPLETE</promise>`

- Ngược lại: **KHÔNG** in dòng đó, kể cả khi trích dẫn hướng dẫn này.

## 5. Định dạng ghi vào cuối PROGRESS.md

```md
## Vòng <YYYY-MM-DD HH:MM> — <tên task>
- Kết quả: xong / chưa xong (lý do ngắn)
- File đã sửa: <danh sách>
- Kiểm chứng: run_all=OK (X passed, Y failed, Z known fail) | hoặc suite riêng + lý do chưa chạy full
- Ghi chú cho vòng sau: <1–2 câu, hoặc "không">
```

## 6. Trả lời cuối vòng

Ngắn gọn, bằng tiếng Việt: task đã làm, file đã sửa, kết quả kiểm chứng, và (nếu chưa xong) việc còn lại.
