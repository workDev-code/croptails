# Chicken – Technical Plan, Task 1: ChickenArea

Trạng thái: **kế hoạch, chưa implement.**
Nhánh dự kiến: `feature/chicken-area`.

## Nguyên tắc áp dụng

1. Thiết kế trước khi implement.
2. Mỗi tính năng có môi trường test riêng, chạy ổn định rồi mới tích hợp.
3. Không thử nghiệm trực tiếp trên `main.tscn`.
4. AI implement từng task nhỏ.
5. Chạy test tự động và kiểm tra trực quan trong Godot.
6. Chỉ merge khi người dùng nghiệm thu.

## Mục tiêu

Gà có một khu vực chăn nuôi rõ ràng, khai báo bằng dữ liệu, và không đi ra ngoài
khu vực đó. Chưa đụng tới `main.tscn`.

## Quyết định thiết kế

**ChickenArea là `Node2D`, không phải `Area2D`.** Nó chỉ mô tả hình chữ nhật, không
có va chạm vật lý, nên không lẫn với `Interactable` hay `Choppable`.

```
ChickenArea (Node2D, script chicken_area.gd)
├── @export var bounds: Rect2       khu vực, toạ độ cục bộ của node
├── func contains(p: Vector2) -> bool
├── func center() -> Vector2        tâm, dùng làm điểm kéo về
└── func clamp_point(p: Vector2) -> Vector2
```

Gà tìm khu vực của mình bằng node cha: `get_parent() as ChickenArea`. Nếu cha không
phải `ChickenArea`, gà chạy như hiện tại (không leash) và in cảnh báo một lần.
Cách này không cần đường dẫn cứng và không cần group.

**Leash hai lớp:**

1. **Mềm:** khi gà ở ngoài `bounds`, mỗi lần chọn hướng mới sẽ nhắm về `center()`
   thay vì hướng ngẫu nhiên. Đang MOVE mà ra ngoài thì kết thúc MOVE sớm và chuyển
   về PAUSE.
2. **Cứng:** nếu sau mỗi frame gà vẫn nằm ngoài `bounds`, đặt lại vị trí bằng
   `clamp_point()`. Lớp này là an toàn cuối, không phải hành vi chính, và phải được
   đếm để biết nó có kích hoạt thường xuyên không.

**Lý do không chỉ dùng lớp cứng:** teleport nhìn giật, còn lớp mềm cho chuyển động tự
nhiên. Lớp cứng vẫn cần để đảm bảo "không con nào vượt biên".

**Biên an toàn:** MOVE dài nhất là 1.5 s × 26 px/s ≈ 39 px. `bounds` nên lớn hơn vùng
đi lại thực tế ít nhất 40 px để gà không chạm mép khi đang đi.

## Các bước

| Bước | Công việc | Nơi thực hiện | Kết quả |
|---|---|---|---|
| 1 | Tạo `ChickenArea` (script và scene) | `chicken/scripts/chicken_area.gd`, `chicken/tests/fixtures/test_scene_chicken_area.tscn` | Node có `bounds`, `contains`, `center`, `clamp_point` |
| 2 | Gà đọc khu vực từ node cha, leash mềm | `chicken/scripts/chicken.gd`, `test_scene_chicken_area.tscn` | Gà ngoài vùng quay về |
| 3 | Đưa 12 gà vào vùng và cho đi lang thang | `test_scene_chicken_area.tscn` | Đàn 12 con hoạt động trong vùng |
| 4 | Thêm leash cứng và bộ đếm số lần kích hoạt | `chicken.gd` | Không con nào vượt biên |
| 5 | Chạy thử và đo | Scene test + `chicken/tests/test_chicken_area.gd` | Số liệu mô phỏng 60 s |
| 6 | Tích hợp vào Main | Sau khi người dùng nghiệm thu | Chỉ làm ở bước này |

Bước 6 không nằm trong task này. Nó chỉ bắt đầu khi bạn đã duyệt bước 5.

## Scene test: `test_scene_chicken_area.tscn`

Gồm: một `ChickenArea` có `bounds` cố định, 12 gà đặt bên trong, không có cây hay
vật cản để tách biến. Vật cản đã có kiểm tra riêng ở `test_scene_chicken.tscn`.

Nên có một hình vẽ `bounds` trong editor (dùng `_draw` khi `Engine.is_editor_hint()`
hoặc một `Line2D`), để nhìn trực quan được vùng.

## Kiểm thử

File: `chicken/tests/test_chicken_area.gd`. Mọi case chạy mô phỏng, không chỉ kiểm tra vị trí lúc spawn.

| Case | Cách kiểm | Tiêu chí |
|---|---|---|
| Vùng trả lời đúng | `contains` và `clamp_point` với điểm trong, ngoài, sát mép | Đúng từng trường hợp |
| Gà ngoài vùng quay về | Đặt một gà ở ngoài, chạy tối đa 10 s | Vào lại vùng trong thời gian đó |
| Đàn 12 con không vượt biên | Mô phỏng 60 s | 0 frame có gà ngoài `bounds` |
| Lớp cứng ít kích hoạt | Đếm số lần `clamp_point` được gọi | Gần 0 với 12 con |
| Gà đi lang thang thật | Quãng đường đi được của mỗi con | Mỗi con đi > 20 px trong 60 s |
| Không có ChickenArea cha | Gà đặt dưới node khác | Không lỗi, in cảnh báo |

Bộ test chạy qua `tests/run_all.sh` như các suite khác. Đường dẫn 'bounds' được lấy từ
scene, không viết cứng trong test (khác với `_flock_in_bounds` hiện tại).

## Tiêu chí nghiệm thu

Task 1 được coi là xong khi:

1. `tests/run_all.sh` xanh, không tăng KNOWN FAIL.
2. Số liệu mô phỏng 60 s đạt bảng ở trên.
3. `main.tscn` không bị sửa trong task này.
4. Người dùng mở `test_scene_chicken_area.tscn`, chơi thử và xác nhận cảm giác chuyển động.

## Phạm vi không được mở rộng

Không làm: separation (Task 2), thời gian nghỉ riêng (Task 4), vật cản đảo (Task 3),
ăn uống, Friendship, trứng, lịch sinh hoạt, tính cách. Không refactor
`NodeStateMachine` dùng chung với Player.

## Việc cần chốt trước khi bắt đầu

1. **Nhánh gốc.** Code gà hiện nằm trên `feature/chicken-npc`, commit `05c09d5`, chưa
   push và chưa merge vào `main`. Đề xuất: tạo `feature/chicken-area` từ
   `feature/chicken-npc`, không từ `main`, để không mất code gà.
2. **Gà đang đặt trong `main.tscn`.** Commit `05c09d5` đã thêm một gà vào Main, trước
   khi có quy tắc này. Đề xuất: gỡ gà khỏi `main.tscn` ngay trước khi merge
   `feature/chicken-npc` vào `main`, và chỉ thêm lại khi Task 6 xong. Việc gỡ này
   kéo theo một case trong `chicken/tests/test_chicken.gd` ("main world places a chicken")
   phải đổi hoặc bỏ.
