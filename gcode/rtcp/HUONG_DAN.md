# Kiểm tra RTCP cho máy 5 trục hai bàn xoay

RTCP đúng khi **mũi dao luôn nằm tại cùng một điểm trên bàn**, dù bàn xoay thế nào.

| Bài | Máy A–B | Máy A–C | Kiểm tra gì |
|---|---|---|---|
| 1 | [AB_1_xoay_tung_goc.nc](AB_1_xoay_tung_goc.nc) | [AC_1_xoay_tung_goc.nc](AC_1_xoay_tung_goc.nc) | Xoay từng góc rồi dừng để đo |
| 2 | [AB_2_xoay_lien_tuc.nc](AB_2_xoay_lien_tuc.nc) | [AC_2_xoay_lien_tuc.nc](AC_2_xoay_lien_tuc.nc) | Hai trục xoay cùng lúc, không dừng |
| 3 | [AB_3_ve_hinh_vuong.nc](AB_3_ve_hinh_vuong.nc) | [AC_3_ve_hinh_vuong.nc](AC_3_ve_hinh_vuong.nc) | Vẽ cùng một hình ở nhiều góc |

Chạy theo thứ tự. Bài trước đạt mới chạy bài sau.

**Cách dễ nhất:** mở [công cụ mô phỏng](../../tools/index.html#mo-phong) bằng Chrome hoặc Edge. Trang này cho xem trước cả ba bài, gửi bài test xuống máy, vẽ máy thật đè lên mô phỏng theo số bạn đo, và tính lại tâm xoay. Các mục dưới đây dành cho khi bạn chạy bằng phần mềm khác.

Trong bài test, **góc gốc** là lúc mặt bàn hướng về phía dao: `A90 B0` với máy A–B, `A0 C0` với máy A–C. Trục A chỉ xoay ±30° quanh góc gốc, bàn trên xoay từ 0 đến 270° (bài 2 đến 360°).

## Trước khi chạy

- Tháo dao cắt, **tắt điện spindle**, để tay gần E-stop.
- Đã căn chỉnh cơ khí và nhập `$640`–`$647`. Xem mục 6 của [công cụ cấu hình](../../tools/index.html#cau-hinh).
- Dây motor và dây công tắc của bàn xoay đủ dài để xoay tới 360°.
- Bật giới hạn mềm (`$20=1`).
- Nếu trục A hoặc B/C có góc 0 khác 0 (`$646`, `$647`), đưa trục về góc 0 rồi gửi `G10 L20 P1 A0 B0` (máy A–C: `A0 C0`) để góc trong G-code khớp với góc của bàn.
- Đặt tốc độ chạy (feed override) khoảng 50% ở lần đầu.

Chương trình dừng ở mỗi `M0`. Bấm **Cycle Start** (gửi `~`) để chạy tiếp.

## Kiểm tra nhanh: RTCP có đang chạy không

1. Gửi `$I`, phải có `[PLUGIN:RTCP AB v0.01]` hoặc `RTCP AC`.
2. Homing, về góc gốc, rồi gửi `M851`. Phải nhận `ok`, và dòng trạng thái `?` có `|RTCP:1`.
3. Ở góc gốc, gửi `G90 G1 G94 A95 F100` (máy A–C: `A5`). Dù chỉ ra lệnh cho A, **trục Y hoặc Z cũng phải chạy theo**.
4. `MPos` của X, Y, Z trên màn hình phải giữ nguyên. Khi RTCP bật, đó là vị trí mũi dao trên bàn, không phải vị trí motor.
5. Gửi `M850`. `MPos` của Y, Z nhảy sang số khác: đó là vị trí thật của motor, phần chênh lệch là lượng đã bù.

Bước này chỉ cho biết RTCP **đang hoạt động**. Muốn biết có **chính xác** không thì phải đo bằng ba bài dưới đây.

## Bài 1: xoay từng góc

**Gá đặt:** cần hai mũi nhọn.

1. Gá một mũi nhọn (kim, mũi vạch dấu) vào spindle. Phải là dao chuẩn đã dùng khi đo tâm xoay, nếu không thì khai báo chênh lệch chiều dài bằng `G43.1 Z...`.
2. Gắn chắc một mũi nhọn khác lên bàn, đầu nhọn hướng về phía dao. Đặt nó **cách tâm bàn ít nhất 30 mm** và cao ít nhất 20 mm để hai bên không va nhau khi nghiêng.
3. Homing, đưa bàn về góc gốc, di chuyển cho hai đầu nhọn gần chạm nhau (khoảng 0.1 mm).

Chạy file bài 1. File không có lệnh X, Y, Z, nên mũi dao giữ đúng chỗ bạn đã đặt. Ở mỗi lần dừng, nhìn khoảng lệch giữa hai đầu nhọn, và ghi lại theo X, Y, Z của máy.

**Đo chính xác hơn:** thay mũi nhọn trên bàn bằng một viên bi. Đặt vị trí mũi dao (theo tọa độ) trùng **tâm viên bi**, thay kim bằng đồng hồ so gá vào spindle và chạm vào bi. Số đọc phải đứng yên ở mọi góc. Kiểm tra trước là đồng hồ không vướng bàn khi nghiêng 30°.

| Kết quả | Đánh giá |
|---|---|
| Lệch dưới 0.05 mm ở mọi góc | Tốt với máy tự lắp |
| 0.05–0.2 mm | Dùng được để phay thô. Đo lại tâm xoay |
| Trên 0.2 mm | Chưa đạt. Sửa theo phần dưới |
| Lệch hơn 1 mm ngay từ góc 2–5° | **Dừng lại.** Thường là sai chiều quay, chưa homing, hoặc nhập sai tâm xoay |

Trở về góc gốc mà hai đầu nhọn không còn trùng nhau thì không phải lỗi RTCP: kiểm tra độ rơ, ốc lỏng hoặc motor mất bước.

### Tính lại tâm xoay từ độ lệch

Ghi **D = vị trí đầu nhọn trên bàn trừ vị trí mũi dao**, theo chiều + của trục máy. Ví dụ đầu nhọn nằm lệch 0.3 mm về phía −Y so với mũi dao: DY = −0.3.

**Tâm trục A**, dùng hai lần dừng ở +30° và −30° so với góc gốc (máy A–B: A=120 và A=60):

```plain
$640 mới = $640 + DZ(−30°) − DZ(+30°)
$641 mới = $641 + DY(+30°) − DY(−30°)
```

Ghi vào board, chạy lại bài 1, rồi mới sửa **tâm bàn trên**, dùng lần dừng ở 180°:

```plain
$642 mới = $642 + DX(180°) / 2
$643 mới = $643 + DY(180°) / 2     (máy A–C)
$643 mới = $643 − DY(180°) / 2     (máy A–B)
```

Các công thức này chỉ đúng khi chiều quay đã đúng và độ lệch nhỏ.

### Đoán nguyên nhân theo kiểu lệch

| Kiểu lệch | Nguyên nhân thường gặp |
|---|---|
| Lệch khoảng 0.5 mm ở A ±30° cho mỗi 1 mm sai | Tâm trục A (`$640`, `$641`) hoặc chiều dài dao |
| Bàn trên 90° lệch 1.4 mm, 180° lệch 2 mm cho mỗi 1 mm sai | Tâm bàn trên (`$642`, `$643`) |
| Mũi dao chạy ngược hướng với bàn | Chiều quay: `$3`, hoặc `$645` |
| Lệch theo X khi chỉ xoay A | Trục A chưa song song với X, phải chỉnh cơ khí |
| Từng trục đúng, xoay cả hai thì sai | Góc 0 của A (`$646`), hoặc bàn trên chưa vuông góc với trục A |
| Mỗi lần chạy lệch một kiểu | Độ rơ, ốc lỏng, mất bước |

## Bài 2: xoay liên tục

Gá như bài 1. Bàn xoay đồng thời cả hai trục, đầu tiên ±10°, sau đó ±30°.

**Đạt khi:** hai đầu nhọn giữ sát nhau *suốt lúc chuyển động*, không chỉ khi dừng. Nếu lúc dừng thì đúng mà lúc chạy thì lệch, kiểm tra độ rơ và giảm tốc độ, gia tốc của trục xoay (`$113`, `$114`, `$123`, `$124`).

## Bài 3: vẽ hình vuông

1. Gá bút vào spindle, nên dùng loại có lò xo. Dán tờ giấy phẳng lên mặt bàn, tâm giấy cách tâm bàn khoảng 20–30 mm.
2. Khai báo chiều dài bút so với dao chuẩn bằng `G43.1 Z...`.
3. Ở góc gốc, chạm bút vào giữa tờ giấy rồi đặt gốc phôi **khi RTCP đang bật**:

```gcode
M851
G10 L20 P1 X0 Y0 Z0
```

Máy A–B: mặt bàn nằm theo X và Z, trục Y của chương trình hướng ra khỏi mặt bàn. Máy A–C: mặt bàn nằm theo X và Y, Z hướng ra khỏi mặt bàn.

Chương trình vẽ hình vuông 20 × 20 mm bảy lần ở cùng một chỗ, mỗi lần bàn ở một góc khác. Lần 7 vừa vẽ vừa xoay.

**Đạt khi:** cả bảy hình **trùng thành một**, nét chỉ dày hơn chút ít.

| Lần vẽ | Góc so với góc gốc | Nếu tách khỏi hình mẫu |
|---|---|---|
| 1 | A 0, bàn 0 | Hình mẫu |
| 2 | Bàn 180° | Tâm bàn trên. Khoảng tách bằng 2 lần sai số tâm |
| 3 | Bàn 90° | Tâm bàn trên. Khoảng tách bằng 1.4 lần sai số tâm |
| 4, 5 | A ±15° | Tâm trục A, chiều dài bút |
| 6 | A 15°, bàn 135° | Sai số kết hợp |
| 7 | Xoay trong lúc vẽ | Độ rơ, hoặc tốc độ quá cao |

- Nét bị mất hoặc bút ấn mạnh ở góc nghiêng là sai số theo phương vuông góc với giấy.
- Ngòi bút tròn và mềm tự gây lệch khoảng 0.1–0.2 mm khi nghiêng, nên bài này dùng để nhìn tổng quát. Muốn biết số chính xác thì dùng bài 1.

## Nếu chương trình bị dừng

| Thông báo | Ý nghĩa |
|---|---|
| `error:46` ở `M851` | Chưa homing X, Y, Z |
| `error:53` ở `M851` | Chưa nhập tâm xoay, hoặc đang bật parking `$41` |
| `ALARM:2` | Đường đi vượt hành trình, bị chặn trước khi chạy. Dời điểm đo gần tâm xoay hơn |

Dừng giữa chừng bằng reset thì RTCP tự tắt. Homing lại nếu máy báo Alarm, về góc gốc, rồi chạy lại từ đầu file. Đừng chạy tiếp từ giữa chương trình.

> Các file đã được chạy thử bằng mô phỏng với đúng mã firmware 5 trục, chưa chạy trên máy thật.
