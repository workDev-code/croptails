# Chicken – Life Behavior MVP (phạm vi đã chốt)

Phạm vi này dùng để giao cho bước implement. Không mở rộng sang nhu cầu ăn uống,
Friendship, sản xuất trứng, lịch sinh hoạt hoặc tính cách.

## Quyết định

- **MOVE:** gà đang di chuyển.
- **PAUSE:** gà dừng di chuyển và đứng nghỉ. PAUSE chính là hành vi nghỉ ngơi của
  MVP. Chưa có animation nghỉ riêng (nằm, mổ đất), sheet hiện không có frame đó.

## Phạm vi MVP

1. Di chuyển tự do, ngẫu nhiên, không có lịch cố định.
2. Đi lang thang và đứng nghỉ (MOVE / PAUSE).
3. Tốc độ riêng cho từng cá thể.
4. Thời gian nghỉ (PAUSE) riêng cho từng cá thể.
5. Giới hạn trong khu vực chăn nuôi.
6. Hạn chế chồng lấn giữa các gà.
7. Không đi xuyên vật cản.
8. Không phản ứng khi người chơi đến gần.
9. Kiểm tra vật cản trên bản đồ thật.
10. Kiểm thử mô phỏng 12 con gà.

## Cần quyết định trước khi implement

- **Khu vực chăn nuôi trong Main:** chưa có. Hiện chỉ có `ChickenArea` trong scene
  test. Cần chọn: một `Rect2` đặt trong scene, hay một node có shape.
- **Vật cản của đảo:** `game_tile_set.tres` chưa có physics layer, nên gà có thể đi
  qua tile cấm. Cần chọn: thêm physics cho tileset, hay đặt StaticBody cho các vùng
  cấm.
