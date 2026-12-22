# Tiny Farm – Chicken: WHAT (MVP)

Product Vision v1.0 – phạm vi MVP đã chốt theo quyết định **A — Stardew Valley
đơn giản**. Tài liệu này là đầu vào thiết kế: nó xác định sản phẩm, trải nghiệm
và ranh giới MVP, không chứa giải pháp kỹ thuật. Spec triển khai chuẩn nằm ở
`docs/chicken_features_implemented.md`.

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

- `docs/chicken_features_implemented.md` – spec chuẩn của MVP đang chạy.
- `docs/chicken_life_behavior_mvp.md` – phạm vi sinh hoạt (MOVE / PAUSE).
- `docs/chicken_next_features_skeleton.md` – khung dữ liệu và các bước tiếp theo.
