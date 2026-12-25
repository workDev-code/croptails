# Chicken — WHAT & MVP spec

Tài liệu hợp nhất của hệ thống Chicken MVP: Phần A là WHAT (sản phẩm, trải nghiệm,
phạm vi MVP); Phần B là spec triển khai đang chạy trong code.

---

## Phần A — WHAT (MVP)

Product Vision v1.0 – phạm vi MVP đã chốt theo quyết định **A — Stardew Valley
đơn giản**. Tài liệu này là đầu vào thiết kế: nó xác định sản phẩm, trải nghiệm
và ranh giới MVP, không chứa giải pháp kỹ thuật. Spec triển khai hiện tại nằm ở Phần B bên dưới.

> **Một cá thể, một đời sống, một giá trị.**

Chicken là hệ thống vật nuôi mô phỏng từng cá thể trong Tiny Farm. Trong MVP,
mỗi con gà có tên riêng, tự đi lại và nghỉ ngơi, được người chơi cho ăn / vuốt
ve hằng ngày, và tự đẻ trứng theo chu kỳ cố định riêng để người chơi thu hoạch.
Không có hệ thống chỉ số cần quản lý: triết lý MVP là **nuôi gà tự nhiên**.

**Định hướng:** Individual Farming Simulation – Light Depth – Cozy Experience.

---

## 1. Chúng ta tạo ra điều gì?

Một đàn gà 12 cá thể sống trong khu chăn nuôi của nông trại (Mo, Pip, Coco,
Bean, …). Mỗi con là một cá thể riêng biệt với:

- tên riêng cố định;
- hành vi đi lang thang / dừng nghỉ riêng;
- chu kỳ đẻ trứng cố định riêng;
- trạng thái chăm sóc trong ngày (đã cho ăn / đã vuốt ve hay chưa).

Gà không chỉ là vật trang trí: chúng tạo ra trứng – nguồn sản phẩm và thu nhập
của hoạt động chăn nuôi.

## 2. Tại sao cần hệ thống này?

- **Sức sống:** Biến nông trại thành một thế giới có những sinh vật đang sống và
  sinh hoạt.
- **Trải nghiệm:** Mang đến hoạt động chăm sóc vật nuôi nhẹ nhàng, không áp lực.
- **Gắn kết:** Tên riêng và tương tác chăm sóc hằng ngày khiến người chơi quan
  tâm đến từng con thay vì chỉ xem chúng như tài sản.
- **Kinh tế:** Tạo ra nguồn sản phẩm (trứng) và thu nhập từ hoạt động chăn nuôi.

## 3. Người chơi trải nghiệm điều gì trong MVP?

**A. Quan sát đời sống.** Người chơi nhìn thấy gà tự do đi lại, đứng nghỉ, có
tốc độ và nhịp nghỉ khác nhau; gà tránh chồng lấn và không đi xuyên vật cản.

**B. Chăm sóc hằng ngày.** Người chơi đến gần gà và dùng **E** để vuốt ve hoặc
**F** để cho ăn trực tiếp ngoài sân. Mỗi hành động chỉ đặt một cờ "đã làm hôm
nay" – không có panel, không có chỉ số, không trừ điểm, không phạt khi bỏ ngày.

**C. Thu hoạch thành quả.** Mỗi con có chu kỳ đẻ cố định riêng (165–210 giây).
Khi chín, gà đẻ một quả trứng vào tổ (tối đa 3 quả). Người chơi đứng gần tổ rồi click chuột trái lên trứng để nhặt vào túi đồ. Tổ đầy thì gà chờ ở trạng thái READY và giữ nguyên tiến độ,
không mất trứng.

**D. Quản lý đàn.** Một đàn 12 con dùng chung một tổ có sức chứa hữu hạn, tạo
nhịp thu hoạch vừa phải.

Không có trong trải nghiệm MVP: Needs, Condition, Bond points, Friendship,
Personality, hạnh phúc hay mọi hình phạt/khen thưởng gắn với việc chăm sóc.

## 4. Các đặc điểm của mỗi cá thể (MVP)

| Thuộc tính   | Ý nghĩa trong MVP                                            |
| ------------ | ------------------------------------------------------------ |
| Name         | Tên riêng cố định (12 cái tên trong `ChickenRules.ROSTER`)  |
| Daily care   | Cờ `fed_today` / `petted_today`, mỗi cờ bật một lần mỗi ngày |
| Behavior     | Đi lang thang / nghỉ (MOVE / PAUSE), tốc độ & nhịp nghỉ riêng |
| Production   | Chu kỳ đẻ cố định riêng (165–210 giây), không phụ thuộc chăm sóc |
| Nest         | Tổ chung giữ tối đa 3 trứng; gà chờ khi tổ đầy             |

**Mức mô phỏng: Light.** Đủ chiều sâu để mỗi con có danh tính và nhịp riêng,
không bắt buộc mô phỏng nhu cầu, sức khỏe, quan hệ hay di truyền.

## 5. Vòng lặp trải nghiệm MVP

**Quan sát → Chăm sóc → Chờ đẻ → Thu hoạch**

1. Người chơi sở hữu đàn gà 12 con trong khu chăn nuôi.
2. Quan sát gà đi lại, nghỉ ngơi; lại gần để thấy prompt **E: PET / F: FEED**.
3. Vuốt ve (E) / cho ăn (F) mỗi con một lần trong ngày; gà hiện bong bóng phản hồi ngắn.
4. Theo chu kỳ riêng, gà đẻ trứng vào tổ (nếu tổ còn chỗ).
5. Người chơi click chuột trái lên trứng để nhặt vào túi đồ.
6. (Sau MVP) Bán trứng, mở rộng đàn và nối chăm sóc với hiệu quả sản xuất.

## 6. Phạm vi sản phẩm

| Trong MVP Chicken                              | Không thuộc MVP (bỏ khỏi code / để sau)    |
| ---------------------------------------------- | ------------------------------------------- |
| Tên riêng từng con                             | Needs (Fullness / Energy / Cleanliness)     |
| Đi lang thang / nghỉ, tốc độ riêng             | Condition (tình trạng sức khỏe)             |
| Feed / Pet = cờ chăm sóc hằng ngày             | Bond points / Friendship tiers              |
| Chu kỳ đẻ cố định riêng từng con               | Personality                                 |
| Tổ chung chứa tối đa 3 trứng, click chuột trái để nhặt | Sản lượng phụ thuộc mức chăm sóc            |
| Nối 12 gà vào `Main`, nhặt trứng vào túi đồ   | Hệ thống ngày/đêm, lưu/tải, nhiều tổ, âm thanh |

## 7. Tiêu chí thành công của MVP

Chicken MVP được xem là đạt mục tiêu khi:

1. Người chơi cảm nhận nông trại có sự sống: gà đi lại, nghỉ và đẻ trứng tự
   nhiên trong sân.
2. Mỗi con gà có danh tính riêng: tên, nhịp đi/nghỉ và chu kỳ đẻ riêng.
3. Người chơi có lý do quan tâm và chăm sóc từng con qua thao tác Feed / Pet và
   bảng thông tin một trang.
4. Hành vi của gà tạo trải nghiệm quan sát thú vị (tránh chồng lấn, không xuyên
   vật cản).
5. Vòng thu hoạch trọn vẹn: trứng sinh ra trong tổ → click chuột trái để nhặt → vào túi đồ;
   tổ đầy không làm mất tiến độ đẻ.
6. Người chơi có động lực tiếp tục nuôi đàn gà (thể hiện qua trứng/kinh tế).

> **Hoãn ngoài MVP:** tiêu chí gắn chăm sóc với sản lượng (Needs, Condition,
> Bond, Friendship, Personality) là định hướng dài hạn, không phải điều kiện
> nghiệm thu MVP.

## 8. Định hướng dài hạn (sau MVP)

Các chủ đề sau được giữ trong tầm nhìn sản phẩm nhưng tạm hoãn, chỉ mở lại khi
có dữ liệu trải nghiệm người chơi:

1. **Needs & Condition:** gà có nhu cầu (đói, mệt, bẩn) và tình trạng sức khỏe.
2. **Friendship & Personality:** thân thiết nhiều mức, tính cách ảnh hưởng hành vi
   và sản lượng.
3. **Production nâng cao:** sản lượng phụ thuộc mức chăm sóc, nhiều loại sản phẩm.
4. **Nhịp ngày/đêm & Save/Load:** reset chăm sóc theo ngày thật, lưu trạng thái
   đàn và tổ.

## 9. Tài liệu liên quan

- `docs/architecture.md` – kiến trúc tổng thể và cấu trúc thư mục theo feature.
- `docs/archive/chicken_life_behavior_mvp.md` – phạm vi sinh hoạt (MOVE / PAUSE).
- `docs/archive/chicken_next_features_skeleton.md` – khung dữ liệu và các bước tiếp theo.

---

## Phần B — Spec triển khai (MVP A — Stardew đơn giản)

Tài liệu này là spec chuẩn của Chicken MVP theo quyết định **A — Stardew Valley
đơn giản**: tương tác trực tiếp ngoài sân, không có bảng trạng thái và không quản
lý hệ thống chỉ số. Không có Needs, Condition, Bond points, Friendship hay
Personality.

Mock preview độc lập nằm ở `docs/previews/chicken_features/` và không tham chiếu
hệ thống thật.

## 1. Phạm vi đã làm

| Nhóm | Nội dung | Nơi chính |
| --- | --- | --- |
| Chăm sóc trực tiếp | **Pet** bằng `E` khi đứng gần gà; **Feed** bằng `F` cho con gần nhất trong tầm. Mỗi hành động đặt cờ `petted_today` / `fed_today`, một lần/ngày. Không có chỉ số, không phạt, không ảnh hưởng sản lượng | `chicken/scripts/chicken_care_system.gd`, `chicken/scripts/chicken_manager.gd` |
| Phản hồi ngoài sân | Nhãn `E:PET  F:FEED` hiện khi player tới gần gà; bong bóng chữ ngắn trên đầu gà hiện kết quả chăm sóc khoảng 1.8 giây | `chicken/scripts/chicken.gd`, `chicken/scenes/chicken.tscn` |
| Production & Nest | Mỗi gà một đồng hồ đẻ chu kỳ cố định theo cá thể (165–210 giây). Tổ chứa 3 trứng; tổ đầy thì gà giữ READY, không mất tiến độ | `chicken/scripts/chicken_production.gd`, `chicken/scripts/chicken_production_system.gd` |
| Nhặt trứng | Đứng gần tổ rồi **click chuột trái** lên quả trứng để nhặt vào Inventory. Tổ hiện icon `triangle_mouse_icon_2.png` khi có trứng trong tầm; `E` không nhặt trứng | `world/scripts/collectable.gd`, `chicken/scripts/chicken_nest.gd`, `player/scripts/player.gd` |
| Hành vi | Gà tự đi lại, nghỉ ngơi, lang thang trong khu vực như trước; không còn scale tốc độ/thời gian nghỉ theo tính cách | `chicken/scripts/chicken.gd`, `chicken/scripts/chicken_area.gd` |
| Điều phối | Tick đồng hồ đẻ, tìm gà gần nhất trong tầm chăm sóc, phát feedback, nối 12 gà với tổ | `chicken/scripts/chicken_manager.gd` |
| Main | Chỉ gắn `ChickenManager`; **không có** `ChickenPanel` hay UI trạng thái gà | `world/scenes/main.tscn` |

## 2. Công thức và cân bằng

- **Đã bỏ khỏi MVP:** Needs (Fullness / Energy / Cleanliness), Condition,
  Friendship / Bond points, Personality, mọi hệ số sản xuất theo chăm sóc và panel
  trạng thái gà. `chicken/scripts/chicken_needs_system.gd`,
  `ui/scripts/chicken_panel.gd`, `ui/scenes/chicken_panel.tscn` đã bị xóa.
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

- `chicken/tests/test_chicken_room.gd`: test room tương tác `chicken/tests/fixtures/test_scene_chicken_features.tscn` — HUD đàn 12 con, thời gian x1/x5/x20/x60, pause, Reset care, Ready all/Reset all, pet/feed bằng input thật và nhặt trứng bằng chuột.
- `chicken/tests/test_chicken_features.gd`: rules đơn giản, Feed/Pet daily flags, không
  còn Needs/Condition/Friendship/Personality, production giữ READY khi tổ đầy,
  kiểm tra chăm sóc không đổi đồng hồ đẻ, nối Main không có panel, ưu tiên `E`
  trứng > gà, pet/feed trực tiếp, feedback bubble, input thật và glyph font.
- `chicken/tests/test_chicken_skeleton.gd`: state chỉ còn id/tên/cờ chăm sóc và serialize,
  production clock, nest, pickup, hook Main.
- `chicken/tests/test_chicken_mock_preview.gd`: mock preview kiểu sân vườn không panel,
  mô hình giả đơn giản, ảnh render 1280×720 và overview 1600×1000.
- Các suite hồi quy `test_chicken`, `test_chicken_yard`, `test_chicken_area`,
  `test_collectable`, `test_tools_panel`, `test_farm_scene`, `test_world`,
  `test_chicken_house` vẫn chạy riêng.

Chưa làm trong lượt này: nối `reset_daily_care()` vào chu kỳ ngày/đêm thật, lưu/tải
trạng thái, nhiều tổ, animation đẻ trứng riêng, âm thanh.
