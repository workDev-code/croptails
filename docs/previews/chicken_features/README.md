# Chicken NPC - bộ mock Stardew-style (preview-only)

Bộ **preview-only** minh họa Chicken MVP theo phong cách Stardew Valley: sân gà là
giao diện chính, không có bảng trạng thái bên phải. Toàn bộ là dữ liệu giả lập,
không nằm trong Main, không preload scene/system gameplay thật. Spec chuẩn nằm ở
`docs/specs/chicken.md`.

## Xem nhanh

- `overview.png` - ảnh tổng hợp 4 trạng thái.
- `01_stardew_yard.png` - Sân gà mặc định, không panel.
- `02_pet_chicken.png` - Vuốt ve gà trực tiếp bằng E/click.
- `03_feed_chicken.png` - Cho ăn trực tiếp bằng F.
- `04_nest_collect.png` - Nhặt trứng ở tổ.

Mở bản tương tác (cửa sổ 1280x720):

```bash
godot --path . tools/previews/chicken_features/chicken_features_mock.tscn
```

Trong cửa sổ preview:

| Thao tác | Tác dụng |
| --- | --- |
| Click một con gà | Chọn và vuốt ve trực tiếp |
| `E` | Vuốt ve con đang chọn |
| `F` | Cho con đang rê chuột hoặc đang chọn ăn |
| Click quả trứng (hoặc vùng tổ) khi có trứng | Nhặt 1 trứng vào "Inventory" giả; icon `triangle_mouse_icon_2.png` hiện phía trên tổ |
| `T` | Tua thời gian mô phỏng thêm 30 giây |
| `Space` | Dừng / tiếp tục mô phỏng và animation |
| `X` | Đưa mock về trạng thái ban đầu |
| `Esc` | Đóng cửa sổ |

Giao diện mock dùng chữ tiếng Anh để khớp font pixel `pixel_font_sproutlands.ttf`
của game (font chỉ có glyph ASCII). Tài liệu và ghi chú duyệt bằng tiếng Việt.

## Nội dung MVP A (Stardew-style)

- **Không có panel**, không có Needs, Condition, Bond points, Friendship hay
  Personality.
- **Pet** bằng E hoặc click gà; **Feed** bằng F; **nhặt trứng** bằng click chuột trái
  với icon `triangle_mouse_icon_2.png`; mỗi hành động chăm sóc một lần/ngày và chỉ
  hiện bong bóng chữ ngắn trên đầu gà.
- Không chăm sóc không phạt, không đổi tốc độ đẻ.
- **Production:** mỗi gà có đồng hồ đẻ cố định riêng (mock 44-56 giây; game thật
  165-210 giây tùy cá thể).
- **Nest:** sức chứa 3 trứng; tổ đầy thì gà đã sẵn sàng giữ READY, không mất tiến độ.

## Thật hay mock?

**Dùng lại từ game (chỉ tài nguyên hình ảnh):**

- Sprite gà, player, chuồng, tổ, trứng, hàng rào, font pixel và bảng màu UI hiện có.
- Không load node/scene gameplay nào; `chicken_yard_view.gd` tự vẽ bằng các texture trên.

**Hoàn toàn là mock:**

- `chicken_mock_model.gd`: dữ liệu 4 con gà mẫu, cờ chăm sóc và đồng hồ giả.
- `chicken_features_mock.gd`: sân tương tác, nhận chuột/phím và hiệu ứng.
- `chicken_features_mock.tscn`: scene preview độc lập, không nằm trong Main.
- `chicken/tests/test_chicken_mock_preview.gd` kiểm tra hợp đồng dữ liệu giả lẫn việc các
  file preview không tham chiếu đường dẫn system/scene thật.

## Render lại ảnh

```bash
godot --path . --rendering-driver opengl3 --script tools/previews/chicken_features/_render_previews.gd
python3 tools/previews/chicken_features/make_overview.py
```

Kiểm thử riêng bộ mock:

```bash
HOME=$(mktemp -d) godot --headless --path . --script chicken/tests/test_chicken_mock_preview.gd
```

Hoặc chạy toàn bộ suite của dự án bằng `bash tests/run_all.sh`.
