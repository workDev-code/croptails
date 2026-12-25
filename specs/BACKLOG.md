# BACKLOG — croptails

> Nguồn sự thật duy nhất cho Ralph Loop. Mỗi vòng chọn task **đầu tiên** còn `- [ ]`.
> Quy ước: `- [ ]` chưa xong · `- [x]` xong · `- [~]` chờ dữ liệu/quyết định từ chủ dự án (Ralph bỏ qua).
> Không xóa task; thêm task mới vào **cuối** file, việc do Ralph tự phát hiện thêm tiền tố `[Ralph]`.
> Chi tiết kiến trúc & Definition of Done: `CLAUDE.md`, `docs/architecture.md`, `docs/decisions.md`, `docs/roadmap.md`.

## Đang chờ chủ dự án (không tự làm khi chưa có dữ liệu/quyết định)

- [~] [Chờ quyết định] Thiết kế nguồn cung hạt giống & giá bán nông sản (shop? số hạt khởi đầu?) trước khi cho `plant` trừ hạt giống trong Inventory — README hiện ghi "seed cost not charged".
- [~] [Chờ asset] Âm thanh cơ bản (chop/till/water/harvest): `assets/` chưa có file âm thanh nào.
- [~] [Chờ môi trường] Export build Windows/Linux: cần export templates của Godot 4.6 trên máy build.
- [~] [Chờ dữ liệu chơi thử] Cân bằng lại thời gian sinh trưởng / chu kỳ đẻ (giá trị prototype).

## Việc Ralph có thể tự làm (theo thứ tự ưu tiên)

- [ ] **Harvest → Inventory** (Phase 1 acceptance): khi thu hoạch ở Main và test room gameplay, cộng `harvest_id` × `yield_amount` vào `Player.inventory`; thêm test; cập nhật README, `docs/architecture.md`, `docs/roadmap.md` (đánh dấu mục Harvest xong, bỏ câu "does not ... add harvested crops to Inventory").
- [ ] **Đồng bộ tài liệu với thực tế**: `docs/roadmap.md` còn đánh dấu `[ ]` cho những việc đã xong (B1 door fixed D5, chickens/eggs/coop, fences, HUD tools panel v2, `tool.gd` refactor đã thay bằng `Choppable` + `ToolHitbox`) — rà code + tests, đánh dấu `[x]` kèm ghi chú; cập nhật con số test trong README (hiện ghi 2095 passed / 24 suites → thực tế 2224 passed / 25 suites, 2 known fail).
- [ ] **Sửa 2 KNOWN FAIL ở `chicken/tests/test_chicken_yard.gd`**: (1) overlap frames < target trong sân 128×48, (2) gà thoát khỏi coop nook — sửa hành vi trong `chicken/` (không nới test), promote `check_known_fail` → `check`, cập nhật README (0 known fail).
- [ ] **Physics cho water** (`world/tilesets/game_tile_set.tres`): thêm physics layer, tách `Solid` khỏi `Water` để player không đi trên nước; không phá map/collision hiện có (D10), thêm test vào `world/tests/test_world.gd`; cập nhật bảng Physics layers trong `docs/architecture.md` và roadmap Phase 3.
- [ ] **Interaction prompt gần cửa**: hiện gợi ý (vd `E`) khi player đứng trong vùng `Interactable` của `Door`, ẩn khi ra xa / đang mở; dùng theme + font pixel hiện có; thêm test.
- [ ] **Game feel: rung sprite khi bị đánh** (tree và plot) — không đổi logic gameplay/HP; thêm test.
- [ ] **Furnish nội thất nhà** (`large_house` interior, `assets/game/objects/basic_furniture.png`) — đặt đồ có collision đúng lưới 16 px, không chặn lối vào/door; thêm test đi lại trong `world/tests/test_world.gd`.
- [ ] **Hạt bụi đất khi cuốc đất (tilling)** — particle/thuần code, không ảnh hưởng logic; thêm test.
- [ ] **Thêm cây tự nhiên quanh đảo** — bố trí thêm cây (instance `world/scenes/tree.tscn` / `map_trees.tscn`), tránh chặn spawn, cửa nhà, lối farm; thêm test spawn không kẹt.
- [ ] **Save/load `user://save.json`** (Phase 5): lưu/tải Inventory, vị trí player, trạng thái các plot (soil/crop/growth), trạng thái chăm sóc + đồng hồ đẻ của gà; schema có `version`, validate dữ liệu hỏng; thêm test headless.
- [ ] **Title screen + pause menu** (Phase 5): scene tiêu đề + menu tạm dừng (Resume / Save / Quit), nối từ Main; dùng `ui/resources/game_ui_theme.tres`; thêm test.
- [ ] **Bò sản xuất sữa** (Phase 4): feature mới theo khuôn `chicken/` (folder `cow/`), asset đã có `free_cow_sprites.png`, `simple_milk_and_grass_item.png`; thêm item `milk` vào `common/items/item_catalog.tres`; test + docs.
