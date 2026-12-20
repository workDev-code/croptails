# Chicken – Trạng thái & khung tính năng tiếp theo

Tài liệu này chốt hiện trạng hệ thống gà sau phần Life Behavior và mô tả khung
triển khai cho các tính năng còn lại trong `docs/chicken_what.md`.

## 1. Đã làm xong

| Hạng mục | Trạng thái | Nơi triển khai |
| --- | --- | --- |
| Gà đi lang thang / đứng nghỉ (MOVE / PAUSE) | Xong | `scripts/npc/chicken.gd` |
| Tốc độ riêng, thời gian nghỉ riêng từng con | Xong | `scripts/npc/chicken.gd` |
| Leash mềm + clamp cứng trong khu vực | Xong | `scripts/npc/chicken.gd`, `scripts/npc/chicken_area.gd` |
| Hạn chế chồng lấn khi chọn hướng | Xong | `scripts/npc/chicken.gd` |
| Va chạm cây, đá, chuồng, hàng rào | Xong | Physics layer Ground + collision của fence/coop |
| Một đàn 12 con tái sử dụng scene | Xong | `scenes/npc/chicken_flock.tscn`, `chicken_yard_flock.tscn` |
| Chuồng gà ngoài trời + sân có hàng rào trong Main | Xong | `scenes/farm/farmstead.tscn` |
| Vật phẩm trứng + nhặt bằng E vào Inventory | Hạ tầng có sẵn | `resources/items/egg.tres`, `Collectable`, `Inventory` |

## 2. Khung vừa tạo

Các file dưới đây là khung chạy được, **chưa thay đổi hành vi hiện tại của đàn
gà trong Main** và **chưa tự động đẻ trứng**.

| File | Vai trò | Phần đã thật / phần còn để trống |
| --- | --- | --- |
| `scripts/npc/chicken_state.gd` | Dữ liệu một cá thể: id, tên, tính cách, needs, condition, friendship | Lưu/clamp/serialize hoạt động; chưa có công thức tăng/giảm needs hay điều kiện |
| `scripts/systems/chicken_production.gd` | Đồng hồ sản xuất thuần cho một con | `advance`, `is_ready`, `take_egg`, serialize hoạt động; khoảng `120s` chỉ là placeholder; chưa được tick |
| `scripts/objects/chicken_nest.gd` | Tổ đẻ giữ trứng dạng `Collectable` | `lay_egg` tạo trứng thật, giới hạn sức chứa, nhặt bằng E vào Inventory; chưa có ai gọi `lay_egg` tự động |
| `scenes/objects/chicken_nest.tscn` | Scene tổ gà, dùng lại atlas `egg_and_nest.png` | `Farmstead/Nest` đã đổi sang instance của scene này, giữ nguyên vị trí/hình ảnh |
| `scripts/npc/chicken.gd` | Mỗi con có `state` và `production` riêng | Mới tạo dữ liệu và fallback id/tên; chưa đổi di chuyển hay animation |
| `tests/test_chicken_skeleton.gd` | Test hợp đồng dữ liệu, đồng hồ đẻ, tổ, nhặt trứng, hook trong Main | 80 assertion |

## 3. Luồng dữ liệu dự kiến

```
Chicken.state (ChickenState)
  └─ Needs / Care / Friendship systems đọc-ghi needs, condition, friendship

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

### Bước 2: Needs & Condition

- Chốt danh sách nhu cầu MVP (ví dụ đói / mệt / bẩn — hiện `needs` để dạng
  dictionary để chưa khóa cứng).
- Viết hệ thống tick nhu cầu theo thời gian và quy tắc suy ra `condition`.
- Condition ảnh hưởng tốc độ sản xuất qua tham số `rate` của
  `ChickenProduction.advance()`.
- Thêm phản hồi nhìn thấy được (debug overlay trước, animation/sprite sau).

### Bước 3: Player Interaction & Care

- Chốt hành động chăm sóc (cho ăn, vuốt ve, dọn dẹp...).
- Dùng lại `Interactable`; gắn vùng tương tác cho gà hoặc điểm chăm sóc khi đã
  có thiết kế UI/prompt.
- Lưu ý: `Player.try_interact()` hiện chọn Interactable đầu tiên chồng lấn. Khi
  thêm tương tác cho gà, cần kiểm tra để trứng/tổ vẫn nhặt được ổn định.
- Hành động chăm sóc cập nhật `state.adjust_need()`, `state.set_condition()`,
  `state.add_friendship()`.

### Bước 4: Friendship & Personality

- Chốt hiệu ứng của friendship và các tính cách `CALM / CURIOUS / ACTIVE`.
- Công thức hiệu ứng nằm ở system/care, không nhét vào `Chicken`.
- Có thể tác động tốc độ đẻ, khoảng nghỉ, phản ứng khi người chơi lại gần.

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
- Làm panel trạng thái từng con sau khi các giá trị và hành động đã chốt.

## 5. Kiểm thử

Chạy riêng khung mới:

```bash
HOME=$(mktemp -d) godot --headless --path . --script tests/test_chicken_skeleton.gd
```

Kết quả hiện tại: `80 passed, 0 failed, 0 known fail`.

Các bộ test hiện có cần tiếp tục xanh sau mỗi bước:
`test_chicken.gd`, `test_chicken_area.gd`, `test_chicken_yard.gd`,
`test_chicken_house.gd`, `test_world.gd`, `test_collectable.gd`.
