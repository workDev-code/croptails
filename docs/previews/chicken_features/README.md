# Chicken NPC - bộ mock tính năng (chưa triển khai)

Bộ **preview-only** để duyệt 4 nhóm tính năng tiếp theo của Chicken NPC trước khi
viết code thật. Toàn bộ số liệu, nút bấm và phản hồi trong đây là dữ liệu giả lập;
không có scene, script hay system gameplay nào bị sửa hay được gọi tới.

## Xem nhanh

- `overview.png` - ảnh tổng hợp 4 trang.
- `01_needs_condition.png` - Nhu cầu & Tình trạng.
- `02_care_interaction.png` - Tương tác chăm sóc.
- `03_friendship_personality.png` - Thân thiết & Tính cách.
- `04_production_nest.png` - Sản xuất trứng & Tổ.

Mở bản tương tác (cửa sổ 1280x720, UI logic 640x360 giống game):

```bash
godot --path . docs/previews/chicken_features/chicken_features_mock.tscn
```

Trong cửa sổ preview:

| Thao tác | Tác dụng |
| --- | --- |
| Click một con gà | Chọn cá thể đó |
| `1` `2` `3` `4` | Chuyển giữa 4 trang tính năng |
| `F` / `B` / `R` / `P` | Feed / Brush / Rest / Pet (trang 2) |
| `E` | Chăm sóc nhanh con đang chọn (trang 1/2/3) hoặc nhặt trứng khi ở trang 4 / rê chuột lên tổ |
| `T` hoặc nút `T +30s` | Tua thời gian mô phỏng thêm 30 giây |
| `Space` hoặc nút `PAUSE` | Dừng / tiếp tục mô phỏng và animation |
| `X` hoặc nút `RESET` | Đưa mock về trạng thái ban đầu |
| Click tổ khi có trứng | Nhặt 1 trứng vào "Inventory" giả |
| Click ra nền ngoài | Không làm gì; `Esc` đóng cửa sổ |

Giao diện mock dùng chữ tiếng Anh để khớp font pixel `pixel_font_sproutlands.ttf`
của game (font chỉ có glyph ASCII). Tài liệu và ghi chú duyệt bằng tiếng Việt.

## Bốn đề xuất đang được mock

### 1. Needs & Condition

- Ba nhu cầu hiển thị theo mức thỏa mãn 0-100: **Fullness**, **Energy**, **Cleanliness**.
- Mỗi con có giá trị riêng; cả ba giảm dần theo thời gian khi mô phỏng chạy.
- **Condition** là điểm tổng hợp minh họa: `40% Fullness + 35% Energy + 25% Cleanliness`,
  xếp thành `Strong` / `Fair` / `Needs care`.
- Condition quy đổi thành hệ số sản xuất `x0.50..x1.00`.
- Mỗi con có badge tên + tính cách; con không `Strong` có dấu `!` trên bảng tên.

### 2. Player Interaction & Care

- Bốn hành động chăm sóc: **Feed** (`Fullness +32`), **Brush** (`Clean +38`),
  **Rest** (`Energy +36`), **Pet** (`Bond +4`, hồi 2 giây).
- Ba hành động đầu cũng cộng `+1` bond; hành động bị chặn khi chỉ số đã đầy.
- Nút bấm và phím tắt dùng chung một luồng; mỗi lần thành công có toast, hiệu ứng
  hạt trên đầu gà và thanh chỉ số thay đổi ngay.
- Trong yard có gợi ý `E: CARE` trên con đang chọn để hình dung prompt trong game.
- Đây là điểm cần chốt: có cần phí vật phẩm, thời gian hồi riêng hay không, và nên
  dùng menu chăm sóc hay phím ngữ cảnh như đang mô tả.

### 3. Friendship & Personality

- Friendship 0-100 với các mốc: `0 Shy`, `25 Friendly`, `60 Close`, `85+ Best friend`.
- Đề xuất thưởng tốc độ đẻ theo bond: `x1.00 / x1.05 / x1.10 / x1.15`.
- Ba tính cách: **Calm** (đi chậm, nghỉ lâu), **Curious** (thích khám phá, gần người),
  **Active** (đi nhanh, nghỉ ngắn).
- Trong mock, tính cách chỉ đổi nhịp animation để minh họa; thưởng sản lượng đến từ
  bond. Khi làm thật cần chốt tính cách ảnh hưởng hành vi nào và có ảnh hưởng sản lượng không.

### 4. Production & Nest

- Mỗi con có một đồng hồ đẻ riêng (chu kỳ gốc minh họa 44-56 giây).
- Tốc độ hiệu dụng = `Condition rate x Friendship rate`; panel hiển thị cả hai thành phần.
- Tổ có sức chứa 3 trứng. Khi tổ đầy, gà đã sẵn sàng **giữ nguyên trạng thái READY**,
  không mất tiến độ; nhặt bớt trứng thì con đang chờ sẽ đẻ vào chỗ trống.
- Panel có danh sách gà `READY` / thời gian còn lại, số trứng đã nhặt và nút
  `RESCAN +5s` để xem chu kỳ chạy mà không cần chờ lâu.
- Điểm cần chốt: chu kỳ thật, sức chứa tổ, một tổ hay nhiều tổ, và có cần animation
  riêng khi gà đẻ hay không.

## Thật hay mock?

**Dùng lại từ game (chỉ tài nguyên hình ảnh):**

- Sprite gà, player, chuồng, tổ, trứng, hàng rào, font pixel và bảng màu UI hiện có.
- Không load node/scene gameplay nào; `chicken_yard_view.gd` tự vẽ bằng các texture trên.

**Hoàn toàn là mock:**

- `chicken_mock_model.gd`: dữ liệu 4 con gà mẫu, công thức và đồng hồ giả.
- `chicken_features_mock.gd`: dựng UI, nhận chuột/phím, chuyển trang và hiệu ứng.
- `chicken_features_mock.tscn`: scene preview độc lập, không nằm trong Main.
- Không sửa `Chicken`, `ChickenState`, `ChickenProduction`, `ChickenNest`, `Main`
  hay test hiện có. Không có save/load, inventory thật hay âm thanh.
- `tests/test_chicken_mock_preview.gd` kiểm tra cả hợp đồng dữ liệu giả lẫn việc các file
  preview không tham chiếu đường dẫn system/scene thật.

## Render lại ảnh

```bash
godot --path . --rendering-driver opengl3 --script docs/previews/chicken_features/_render_previews.gd
python3 docs/previews/chicken_features/make_overview.py
```

Kiểm thử riêng bộ mock:

```bash
HOME=$(mktemp -d) godot --headless --path . --script tests/test_chicken_mock_preview.gd
```

Hoặc chạy toàn bộ suite của dự án bằng `bash tests/run_all.sh`.

## Cần bạn duyệt trước khi implement thật

1. Bộ nhu cầu và trọng số Condition ở trang 1 có đúng hướng không?
2. Bốn hành động chăm sóc, mức cộng và cooldown Pet ở trang 2 có ổn không?
3. Mốc Friendship, mức thưởng tốc độ đẻ và vai trò của Personality ở trang 3?
4. Chu kỳ đẻ, sức chứa tổ, quy tắc giữ READY khi tổ đầy ở trang 4?
5. Bố cục panel bên phải và mức độ thông tin trên bảng tên gà đã đủ gọn chưa?
6. Mock hiển thị mức thỏa mãn (càng cao càng tốt), còn khung `ChickenState` hiện lưu
   urgency (0 = đã đủ, 1 = gấp). Cần chốt giữ urgency hay đổi sang satisfaction khi làm thật.
