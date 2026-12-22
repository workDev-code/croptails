# Chicken – Trạng thái & khung tính năng tiếp theo

> **Trạng thái:** tài liệu này là ghi chú thiết kế ban đầu của khung skeleton.
> Chicken MVP hiện tại đã chuyển sang quyết định **A — Stardew Valley đơn giản**:
> đã bỏ Needs, Condition, Friendship/Bond và Personality; chỉ giữ Feed/Pet
> (cờ Today's care), Production và Nest. Spec chuẩn nằm ở
> `docs/specs/chicken.md`.

Tài liệu này chốt hiện trạng hệ thống gà sau phần Life Behavior và mô tả khung
triển khai cho các tính năng còn lại trong `docs/specs/chicken.md`.

## 1. Đã làm xong

| Hạng mục | Trạng thái | Nơi triển khai |
| --- | --- | --- |
| Gà đi lang thang / đứng nghỉ (MOVE / PAUSE) | Xong | `chicken/scripts/chicken.gd` |
| Tốc độ riêng, thời gian nghỉ riêng từng con | Xong | `chicken/scripts/chicken.gd` |
| Leash mềm + clamp cứng trong khu vực | Xong | `chicken/scripts/chicken.gd`, `chicken/scripts/chicken_area.gd` |
| Hạn chế chồng lấn khi chọn hướng | Xong | `chicken/scripts/chicken.gd` |
| Va chạm cây, đá, chuồng, hàng rào | Xong | Physics layer Ground + collision của fence/coop |
| Một đàn 12 con tái sử dụng scene | Xong | `chicken/scenes/chicken_flock.tscn`, `chicken_yard_flock.tscn` |
| Chuồng gà ngoài trời + sân có hàng rào trong Main | Xong | `farm/scenes/farmstead.tscn` |
| Vật phẩm trứng + nhặt bằng chuột trái vào Inventory | Hạ tầng có sẵn | `common/items/egg.tres`, `Collectable`, `Inventory` |

## 2. Khung vừa tạo

Các file dưới đây là khung chạy được, **chưa thay đổi hành vi hiện tại của đàn
gà trong Main** và **chưa tự động đẻ trứng**.

| File | Vai trò | Phần đã thật / phần còn để trống |
| --- | --- | --- |
| `chicken/scripts/chicken_state.gd` | Dữ liệu một cá thể: id, tên, cờ `fed_today` / `petted_today` | Lưu/serialize hoạt động; Needs/Condition/Friendship/Personality đã bỏ |
| `chicken/scripts/chicken_production.gd` | Đồng hồ sản xuất thuần cho một con | `advance`, `is_ready`, `take_egg`, serialize hoạt động; khoảng `120s` chỉ là placeholder; chưa được tick |
| `chicken/scripts/chicken_nest.gd` | Tổ đẻ giữ trứng dạng `Collectable` | `lay_egg` tạo trứng thật, giới hạn sức chứa, trứng mouse-only, click chuột trái khi đứng gần để nhặt vào Inventory; chưa có ai gọi `lay_egg` tự động |
| `chicken/scenes/chicken_nest.tscn` | Scene tổ gà, dùng lại atlas `egg_and_nest.png` | `Farmstead/Nest` đã đổi sang instance của scene này, giữ nguyên vị trí/hình ảnh |
| `chicken/scripts/chicken.gd` | Mỗi con có `state` và `production` riêng | Mới tạo dữ liệu và fallback id/tên; chưa đổi di chuyển hay animation |
| `chicken/tests/test_chicken_skeleton.gd` | Test hợp đồng dữ liệu, đồng hồ đẻ, tổ, nhặt trứng, hook trong Main | 80 assertion |

## 3. Luồng dữ liệu dự kiến

```
Chicken.state (ChickenState)
  └─ Care system đặt cờ fed_today / petted_today (không có chỉ số)

Chicken.production (ChickenProduction)
  └─ controller kiểm tra is_ready()
       ├─ tổ còn chỗ? -> ChickenNest.lay_egg()
       │                    ├─ Collectable (egg.tres)
       │                    └─ Player nhấn E -> Player.inventory
       └─ đặt trứng thành công -> production.take_egg()
```

Nguyên tắc:

- `ChickenState` và `ChickenProduction` là `RefCounted`, mỗi con một instance,
  không dùng autoload và không lưu state runtime trong Resource dùng chung.
- `ChickenNest` chỉ là nơi chứa trứng; nó không quyết định lúc nào gà đẻ.
- `Chicken` không tự biết công thức nhu cầu, thân thiết hay sản lượng. Hệ thống
  tương ứng sẽ điều khiển state/clock để dễ test và dễ cân bằng.
- Tái sử dụng tối đa: `egg.tres`, `Collectable`, `Interactable`, `Inventory`.

## 4. Thứ tự tính năng cần làm tiếp

### Bước 1 (ưu tiên): Nối Production với Nest

- Tạo controller (ví dụ `ChickenProductionSystem` hoặc đặt trong một node quản
  lý chuồng) tick `production.advance(delta)` cho từng gà.
- Khi `is_ready()` và tổ còn chỗ: gọi `nest.lay_egg()`; chỉ gọi
  `production.take_egg()` nếu `lay_egg()` trả về trứng.
- Khi tổ đầy: giữ trạng thái ready, chưa reset đồng hồ.
- Chốt khoảng đẻ, sức chứa tổ và cách gà chọn tổ (một tổ hay nhiều tổ).
- Test: mô phỏng thời gian, tổ đầy không mất trứng, nhặt trứng xong gà tiếp tục
  đẻ, chạy 12 con không lỗi.

### Bước 2: Needs & Condition (đã bỏ khỏi MVP)

- Quyết định A đã loại bỏ Needs (Fullness / Energy / Cleanliness), Condition và
  mọi hệ số sản xuất theo chăm sóc.
- `chicken_needs_system.gd` đã bị xóa; `ChickenState` chỉ còn id, tên và cờ
  chăm sóc đơn giản.
- Production chỉ cộng thời gian thực vào đồng hồ đẻ cố định của từng gà.

### Bước 3: Player Interaction & Care (đã triển khai dạng đơn giản)

- Chỉ còn hai hành động: **Feed** và **Pet**.
- Mỗi hành động đặt cờ `fed_today` / `petted_today`, một lần mỗi ngày; không có
  chỉ số, không phạt, không ảnh hưởng sản lượng.
- Trứng dùng chuột trái, không dùng `E`; tổ hiện icon `triangle_mouse_icon_2.png` khi có trứng trong tầm.
- Chăm sóc trực tiếp ngoài sân: E vuốt ve, F cho ăn gà gần nhất trong tầm `CARE_REACH`; không có panel.

### Bước 4: Friendship & Personality (đã bỏ khỏi MVP)

- Quyết định A đã loại bỏ Bond points, Friendship tiers và Personality.
- Hành vi đi lại/nghỉ ngơi của gà giữ nguyên với tốc độ/thời gian nghỉ ngẫu nhiên,
  không còn scale theo tính cách.

### Bước 5: Hành vi quanh chuồng

- Gắn chuồng với danh sách tổ và điểm vào/ra.
- Lịch ngủ / về chuồng phụ thuộc thiết kế ngày-đêm (roadmap hiện đang hoãn
  day/night), nên chỉ làm khi quyết định đó được mở lại.
- Không cần làm pathfinding phức tạp trước khi có nhu cầu thực tế.

### Bước 6: Save/Load & UI

- Gán id cố định cho từng con khi đặt vào world/save; fallback theo node name
  hiện chỉ đảm bảo duy nhất trong một đàn.
- Lưu `state.to_dictionary()`, `production.to_dictionary()` và danh sách trứng
  trong tổ.
- Không làm panel trạng thái: phong cách Stardew dùng prompt và bong bóng ngắn ngoài sân.

## 5. Kiểm thử

Chạy riêng khung mới:

```bash
HOME=$(mktemp -d) godot --headless --path . --script chicken/tests/test_chicken_skeleton.gd
```

Kết quả hiện tại: `80 passed, 0 failed, 0 known fail`.

Các bộ test hiện có cần tiếp tục xanh sau mỗi bước:
`test_chicken.gd`, `test_chicken_area.gd`, `test_chicken_yard.gd`,
`test_chicken_house.gd`, `test_world.gd`, `test_collectable.gd`.
