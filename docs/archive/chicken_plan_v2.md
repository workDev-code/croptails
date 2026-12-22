# Chicken – Kế hoạch đơn giản hóa (sau Task 1)

## Trạng thái

| Hạng mục | Trạng thái |
| --- | --- |
| Đi lang thang + nghỉ (MOVE/PAUSE) | Xong, commit `05c09d5` |
| Tốc độ riêng từng con | Xong, commit `05c09d5` |
| Leash giữ trong khu vực (ChickenArea) | Xong, commit `623f40a` |
| Chuồng có nội thất, đi vào được | Xong, commit `a2a6036` |
| Thời gian nghỉ riêng từng con | Chưa có |
| Hạn chế chồng lấn | Chưa có, nhưng không làm phức tạp |
| Vật cản trên bản đồ thật | Chưa kiểm tra |
| Tích hợp vào Main | Sau khi MVP được nghiệm thu |

## Nguyên tắc mới

Không ưu tiên separation phức tạp (lực đẩy liên tục, thêm physics layer, spatial
hash, raycast) ở giai đoạn MVP. Yêu cầu MVP ghi "hạn chế chồng lấn", không phải
"không bao giờ chồng lấn".

## Thứ tự làm

1. **Thời gian nghỉ riêng cho từng con** (nhỏ, hoàn thiện yêu cầu MVP).
   - Mỗi con có `pause_duration: Vector2` riêng, chọn khi tạo, quanh giá trị
     trung bình hiện tại (1–3 s).
   - Sửa `chicken/scripts/chicken.gd`, thêm test vào `chicken/tests/test_chicken.gd`.

2. **Chống chồng lấn mức đơn giản: né khi chọn hướng đi.**
   - Khi `start_moving` chọn hướng ngẫu nhiên, nếu đi hướng đó sẽ tiến sát (dưới
     ~12 px) một con gà khác đang đứng/đi cạnh thì thử lại hướng khác, tối đa
     vài lần. Không có lực đẩy, không thêm node hay layer.
   - Mục tiêu: giảm rõ ràng số lần chồng nhau (đo bằng mô phỏng 12 con / 60 s),
     không đặt chỉ tiêu tuyệt đối bằng 0.
   - Nếu hết số lần thử mà vẫn vướng thì đi tiếp — "hạn chế", không chặn cứng.
   - Sửa `chicken/scripts/chicken.gd`, thêm test mô phỏng.

3. **Kiểm tra vật cản trên bản đồ thật.**
   - `game_tile_set.tres` không có physics layer nên nước không chặn gà.
   - Trước khi đưa gà vào Main, chốt: thêm physics cho tile nước, hay đặt vùng
     chăn nuôi tránh xa nước.

4. **Tinh chỉnh và nghiệm thu bằng mắt.**
   - Tốc độ, thời gian nghỉ, kích thước vùng, vị trí chuồng trong scene test.

5. **Tích hợp vào Main** (chỉ sau khi bước 1–4 được nghiệm thu).
   - Gỡ gà đơn lẻ hiện có trong `main.tscn`, đặt chuồng, `ChickenArea`, đàn gà.

## Hoãn lại (không làm ở MVP)

- Separation bằng lực đẩy tổng hợp (steering).
- Raycast tránh vật cản chủ động.
- Chuyển trạng thái gà đi qua cửa ra vào chuồng.
- Refactor `NodeStateMachine` dùng chung với Player.
