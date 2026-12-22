# Chicken NPC – tính năng đã triển khai (MVP A – Stardew đơn giản)

Tài liệu này là spec chuẩn của Chicken MVP theo quyết định **A — Stardew Valley
đơn giản**: tương tác trực tiếp ngoài sân, không có bảng trạng thái và không quản
lý hệ thống chỉ số. Không có Needs, Condition, Bond points, Friendship hay
Personality.

Mock preview độc lập nằm ở `docs/previews/chicken_features/` và không tham chiếu
hệ thống thật.

## 1. Phạm vi đã làm

| Nhóm | Nội dung | Nơi chính |
| --- | --- | --- |
| Chăm sóc trực tiếp | **Pet** bằng `E` khi đứng gần gà; **Feed** bằng `F` cho con gần nhất trong tầm. Mỗi hành động đặt cờ `petted_today` / `fed_today`, một lần/ngày. Không có chỉ số, không phạt, không ảnh hưởng sản lượng | `scripts/systems/chicken_care_system.gd`, `scripts/systems/chicken_manager.gd` |
| Phản hồi ngoài sân | Nhãn `E:PET  F:FEED` hiện khi player tới gần gà; bong bóng chữ ngắn trên đầu gà hiện kết quả chăm sóc khoảng 1.8 giây | `scripts/npc/chicken.gd`, `scenes/npc/chicken.tscn` |
| Production & Nest | Mỗi gà một đồng hồ đẻ chu kỳ cố định theo cá thể (165–210 giây). Tổ chứa 3 trứng; tổ đầy thì gà giữ READY, không mất tiến độ | `scripts/systems/chicken_production.gd`, `scripts/systems/chicken_production_system.gd` |
| Nhặt trứng | Đứng gần tổ rồi **click chuột trái** lên quả trứng để nhặt vào Inventory. Tổ hiện icon `triangle_mouse_icon_2.png` khi có trứng trong tầm; `E` không nhặt trứng | `scripts/objects/collectable.gd`, `scripts/objects/chicken_nest.gd`, `scripts/player/player.gd` |
| Hành vi | Gà tự đi lại, nghỉ ngơi, lang thang trong khu vực như trước; không còn scale tốc độ/thời gian nghỉ theo tính cách | `scripts/npc/chicken.gd`, `scripts/npc/chicken_area.gd` |
| Điều phối | Tick đồng hồ đẻ, tìm gà gần nhất trong tầm chăm sóc, phát feedback, nối 12 gà với tổ | `scripts/systems/chicken_manager.gd` |
| Main | Chỉ gắn `ChickenManager`; **không có** `ChickenPanel` hay UI trạng thái gà | `scenes/world/main.tscn` |

## 2. Công thức và cân bằng

- **Đã bỏ khỏi MVP:** Needs (Fullness / Energy / Cleanliness), Condition,
  Friendship / Bond points, Personality, mọi hệ số sản xuất theo chăm sóc và panel
  trạng thái gà. `scripts/systems/chicken_needs_system.gd`,
  `scripts/ui/chicken_panel.gd`, `resources/ui/chicken_panel.tscn` đã bị xóa.
- **Pet** đặt `petted_today = true` một lần/ngày khi nhấn `E` gần gà.
- **Feed** đặt `fed_today = true` một lần/ngày khi nhấn `F` gần gà (con gần nhất
  trong tầm).
- Không chăm sóc **không** làm gà chậm đẻ, giảm sản lượng hay bị trừ điểm.
- 12 cá thể có tên/id cố định trong `ChickenRules.ROSTER`; bốn con đầu là
  Mo / Pip / Coco / Bean.
- Chu kỳ đẻ thật là **165–210 giây** cố định theo từng cá thể. Mỗi gà có
  `lay_interval` riêng, không có timer chung cho cả đàn.
  `ChickenProduction.advance(delta)` luôn cộng đúng `delta`.
- Tổ mặc định giữ **3 trứng**, bắt đầu rỗng trong game thật. Khi tổ đầy, gà đã
  sẵn sàng giữ READY; nhặt bớt trứng thì tick kế tiếp gà chờ sẽ đẻ.
- **Ý nghĩa "Today's care":** dự án chưa có ngày/đêm trong gameplay, nên hiện tại
  "hôm nay" là phiên chơi hiện tại. `ChickenManager.reset_daily_care()` (và
  `ChickenState.reset_daily_care()`) đã có sẵn để nối vào chu kỳ ngày khi hệ thống
  ngày/đêm được làm.
- Tất cả hằng số cân bằng nằm tập trung ở `ChickenRules`.

## 3. Điều khiển trong game

| Thao tác | Tác dụng |
| --- | --- |
| `E` khi đứng gần gà | Vuốt ve gà trực tiếp (một lần/ngày) |
| `F` khi đứng gần gà | Cho gà gần nhất ăn (một lần/ngày) |
| Chuột trái lên trứng khi đứng gần | Nhặt trứng vào Inventory; tổ hiện icon `triangle_mouse_icon_2.png` |
| `1/2/3` | Chọn công cụ như cũ |

Đã xóa toàn bộ phím panel cũ: `C`, `Q`, `Esc` đóng panel, `P` pet riêng và
các action `care_pet`, `toggle_chicken_panel`, `chicken_panel_next_tab`,
`care_brush`, `care_rest` khỏi input map.

## 4. Ưu tiên tương tác và phản hồi

- `Interactable` có `interaction_priority`; `Player.try_interact()` chọn ưu tiên
  cao hơn trước, rồi mới tới khoảng cách gần nhất cho các tương tác phím `E`.
- Drop thường (gỗ) vẫn nhặt bằng `E`. Trứng trong tổ là mouse-only: không nằm
  trong group `interactable`, nên `E` đứng chồng lên trứng vẫn vuốt ve gà bình thường.
- Click chuột trái chỉ nhặt trứng khi player ở trong vùng `Interactable` của trứng
  và click trúng sprite; click trượt, click chuột phải hoặc đứng quá xa đều bỏ qua.
- Tổ hiện icon `triangle_mouse_icon_2.png` phía trên khi có trứng và player vào tầm.
- Gà có vùng `Interactable` riêng và nhãn `E:PET  F:FEED` khi player bước vào.
- Sau mỗi lần chăm sóc, một bong bóng chữ nhỏ ngay trên đầu gà hiện kết quả (ví dụ
  `Mo enjoyed the pet`, `Mo ate some grain` hoặc câu từ chối thân thiện khi đã
  chăm sóc hôm nay) rồi tự ẩn.
- Chăm sóc chỉ áp dụng khi gà cách player trong khoảng `ChickenRules.CARE_REACH`
  (30 px).

## 5. Kiểm thử

- `tests/test_chicken_features.gd`: rules đơn giản, Feed/Pet daily flags, không
  còn Needs/Condition/Friendship/Personality, production giữ READY khi tổ đầy,
  kiểm tra chăm sóc không đổi đồng hồ đẻ, nối Main không có panel, ưu tiên `E`
  trứng > gà, pet/feed trực tiếp, feedback bubble, input thật và glyph font.
- `tests/test_chicken_skeleton.gd`: state chỉ còn id/tên/cờ chăm sóc và serialize,
  production clock, nest, pickup, hook Main.
- `tests/test_chicken_mock_preview.gd`: mock preview kiểu sân vườn không panel,
  mô hình giả đơn giản, ảnh render 1280×720 và overview 1600×1000.
- Các suite hồi quy `test_chicken`, `test_chicken_yard`, `test_chicken_area`,
  `test_collectable`, `test_tools_panel`, `test_farm_scene`, `test_world`,
  `test_chicken_house` vẫn chạy riêng.

Chưa làm trong lượt này: nối `reset_daily_care()` vào chu kỳ ngày/đêm thật, lưu/tải
trạng thái, nhiều tổ, animation đẻ trứng riêng, âm thanh.
