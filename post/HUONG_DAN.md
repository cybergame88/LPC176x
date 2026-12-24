# Post-processor cho máy SKR 1.4 Turbo + grblHAL

| Phần mềm | File |
|---|---|
| Fusion 360 | [fusion360/skr14_grblhal.cps](fusion360/skr14_grblhal.cps) |
| SolidCAM (bản thử) | [solidcam/skr14_grblhal.gpp](solidcam/skr14_grblhal.gpp), cần thêm file `.vmid` do bạn tạo |
| SOLIDWORKS CAM, CAMWorks | Trang [đổi APT sang G-code](../tools/index.html#solidworks), không cần cài post |

Post dùng cho cả ba loại firmware trong [firmware/](../firmware/): 5 trục A–B, 5 trục A–C (có RTCP) và 3 trục.

> Post mới được kiểm tra bằng mô phỏng, chưa chạy trong Fusion hay SolidCAM thật và chưa cắt trên máy thật. Trang đổi APT đã đọc thử các file do SOLIDWORKS CAM xuất ra, nhưng G-code của nó cũng chưa cắt trên máy thật. Lần đầu phải chạy không dao, phía trên phôi, tay giữ E-stop.

## Trước khi dùng

1. Đo tâm xoay và nhập `$640`–`$647`, rồi chạy đạt ba bài test trong [gcode/rtcp](../gcode/rtcp/HUONG_DAN.md).
2. Chọn một **dao chuẩn**. Đo mỗi dao khác dài hơn (+) hay ngắn hơn (−) dao chuẩn bao nhiêu mm.
3. Tìm một độ cao Z (tọa độ máy) mà bàn và phôi xoay kiểu gì cũng không chạm dao dài nhất.

## Đặt phôi trong CAM

Giống nhau cho cả A–B và A–C: hình dung mặt bàn đang **nằm ngang**.

- Z hướng thẳng lên khỏi mặt bàn.
- X trùng chiều trục X của máy khi B/C ở góc 0.
- Gốc phôi là một điểm dễ rà trên phôi. Không cần trùng tâm bàn, firmware tự bù.

Mỗi hướng gia công chọn bằng Tool Orientation (3+2) hoặc đường dao 5 trục; không tạo Setup riêng cho từng mặt.

## Cài post vào Fusion

1. Trong **Manufacture**, mở **Manage > Post Library**, chọn **Local**, bấm **Import** và chọn file `.cps`.
2. Bấm **Post Process**, chọn post `SKR 1.4 grblHAL 5 truc`.
3. Điền các mục sau rồi lưu lại:

| Mục | Ý nghĩa |
|---|---|
| Kieu may | A–B, A–C hoặc 3 trục, đúng với firmware đang nạp |
| Goc nghieng nho nhat / lon nhat | Tính từ lúc mặt bàn nằm ngang = 0. Ví dụ máy A–B có A chạy từ 0 đến 120 thì điền −90 và 30. **Phải sửa theo máy của bạn** |
| Chieu dai dao | Ví dụ `1=0; 2=12.5; 3=-4.2`. Dao chuẩn là 0. Dao chưa khai báo thì post báo lỗi |
| Z rut dao an toan | Tọa độ máy, mặc định −5. Phải thấp hơn công tắc hành trình và cao hơn mọi vật trên bàn |
| Khoang tiep can | Dao dừng cách điểm bắt đầu một khoảng này rồi mới đi vào theo trục dao |
| Dua X, Y ra cho trong | Bật khi phôi cao, có thể chạm dao lúc bàn xoay |

Gói Fusion miễn phí giới hạn gia công nhiều trục. Post không thay đổi được điều đó.

## Cài post vào SolidCAM

SolidCAM cần hai file cùng tên: `.gpp` (post) và `.vmid` (khai báo máy). File `.vmid` phụ thuộc phiên bản SolidCAM nên phải tạo bằng **Machine ID Editor** trên máy bạn.

1. Chép `skr14_grblhal.gpp` vào thư mục `Gpptool` của SolidCAM (thường là `C:\Users\Public\Documents\SolidCAM\SolidCAM<năm>\Gpptool`).
2. Trong Machine ID Editor, mở một máy 5 trục **bàn xoay A–C (table/table)** có sẵn, lưu thành tên `skr14_grblhal`, rồi sửa:

| Mục trong Machine ID | Đặt |
|---|---|
| Post-processor | `skr14_grblhal` |
| Trục xoay thứ nhất | C, quanh Z, là bàn mang phôi, không giới hạn góc |
| Trục xoay thứ hai | A, quanh X, giới hạn theo góc nghiêng tính từ lúc mặt bàn nằm ngang |
| Cung tròn (Arc) | Tắt với máy 5 trục |
| Chu trình khoan, chương trình con | Tắt |
| Đơn vị | mm |

   Máy A–B **vẫn khai báo là A–C** như trên. Post tự đổi trục.

3. Mở file `.gpp` bằng Notepad, sửa phần **SUA PHAN NAY THEO MAY CUA BAN**: kiểu máy, giới hạn góc nghiêng, Z rút dao, chiều dài từng dao.
4. Khởi động lại SolidWorks, chọn máy `skr14_grblhal` khi tạo CAM-Part.

**Bắt buộc kiểm tra trước khi cắt**, vì chiều quay phụ thuộc vào file `.vmid`:

1. Tạo một khối lập phương có một mặt nghiêng quay về phía X+ và một mặt nghiêng về phía Y+. Phay phẳng từng mặt rồi xuất G-code.
2. Mở file trong [trang mô phỏng](../tools/index.html#mo-phong). Ở mỗi mặt, dao phải vuông góc với mặt đó.
3. Nếu bàn trên quay ngược, đổi `dao_ban` thành `-1`. Nếu nghiêng ngược, đổi `dao_nghieng` thành `-1`.
4. Nếu tọa độ X, Y, Z ở mặt nghiêng không khớp với mô hình, đặt `chan_doan = 1`, xuất lại và xem các dòng `(KT …)`: `hpos` phải là tọa độ mũi dao trên phôi.

Gặp thứ không hỗ trợ, post ghi `(LOI POST: …)` rồi kết thúc chương trình tại đó. Luôn tìm chữ `LOI POST` trong file trước khi chạy.

## Dùng với SOLIDWORKS CAM

SOLIDWORKS CAM dùng post đã biên dịch (`.ctl`), muốn tạo phải có công cụ riêng của hãng. Cách ở đây không cần công cụ đó: xuất đường dao ra file APT rồi đổi sang G-code bằng [trang chuyển đổi](../tools/index.html#solidworks).

**Phiên bản:** SOLIDWORKS CAM Standard chỉ phay 2.5 trục. Gia công nhiều mặt (3+2) cần bản Professional, 5 trục đồng thời cần CAMWorks. Trang chuyển đổi đọc được cả ba loại đường dao.

Trong SOLIDWORKS CAM:

1. Mở **Machine**, chọn máy phay. Đặt **Fixture Coordinate System** theo mục "Đặt phôi trong CAM" ở trên.
2. Ở tab **Setup**, chọn Indexing **5 Axis** nếu gia công nhiều mặt.
3. Ở tab **Post Processor**, đánh dấu **APT CL Output**, bấm **Browse** tới thư mục post (thường là `C:\ProgramData\SOLIDWORKS\SOLIDWORKS CAM <năm>\Posts\Mill`), chọn **Mill** rồi bấm **Select**.
4. Với nguyên công chạy biên, ở tab **NC** chọn **CNC compensation = None** và **Toolpath center = With compensation**. Chọn **Without compensation** thì chi tiết sai kích thước đúng bằng bán kính dao.
5. Tạo đường dao, bấm **Post Process** và lưu file.

Không dùng lệnh **Save CL File** trong menu, file đó không dành cho post ngoài.

Trên trang chuyển đổi:

1. Mở file `.apt`, chọn kiểu máy, sửa giới hạn góc nghiêng và Z rút dao. Ý nghĩa giống bảng ở phần Fusion.
2. Nhập chênh lệch chiều dài cho từng dao.
3. So **Vùng cắt X, Y, Z** với kích thước phôi tính từ gốc bạn đã đặt. Nếu lệch hẳn, gốc trong file không phải Fixture Coordinate System, đừng chạy.
4. Bấm **Xem trên mô phỏng**, rồi **Tải G-code**.

Khi có lỗi, trang không xuất G-code và ghi rõ dòng nào trong file APT. Không hỗ trợ: taro, doa lùi, chương trình con, file tiện.

## Đặt gốc phôi G54 trên máy

Dùng dao chuẩn, chưa bù chiều dài (`G49`).

**Máy A–C và máy 3 trục:** đưa A, C về 0 rồi rà X, Y, Z như bình thường.

**Máy A–B:** khi bật RTCP, firmware tính tọa độ theo tư thế A0 (mặt bàn dựng đứng), nên trong file G-code **Y là chiều cao** và Z là −Y của CAM. Làm như sau:

1. Homing, rồi đưa về `A90 B0` để mặt bàn nằm ngang.
2. Gửi `M851`.
3. Rà từng cạnh rồi đặt gốc theo bảng dưới. `v` là tọa độ của tâm mũi dao trong CAM lúc chạm.
4. Gửi `M850`.

| Rà theo | Lệnh |
|---|---|
| X của CAM | `G10 L20 P1 X(v)` |
| Y của CAM | `G10 L20 P1 Z(−v)` |
| Z của CAM (mặt trên phôi) | `G10 L20 P1 Y(v)` |

Ví dụ: dao Ø6 chạm cạnh phôi nằm ở Y0, từ phía trước, thì tâm dao ở Y = −3, nên gửi `G10 L20 P1 Z3`. Khi đang bật RTCP, muốn dao lên cao thì jog **Y+**, muốn dao đi theo Y+ thì jog **Z−**.

## Post xuất ra gì

- Giữa các hướng gia công: tắt RTCP, rút Z, xoay bàn, bật RTCP rồi mới vào phôi.
- Thay dao: dừng `M0`, hiện số dao, chờ bấm Cycle Start, rồi `G43.1` theo bảng chiều dài.
- Fusion và SOLIDWORKS CAM: chu trình khoan được đổi thành `G0`/`G1`; khi bật RTCP, cung tròn được đổi thành đoạn thẳng. SolidCAM: phải tắt hai thứ này như bảng trên.
- Không hỗ trợ: taro, đầu dò, bù bán kính dao trên máy (`G41`/`G42`). Chọn bù bán kính **In computer**.

Nếu Fusion cảnh báo "Ban xoay quay … do trong mot lenh", bàn xoay nhanh khi dao còn trong phôi. Xem đoạn đó trên trang mô phỏng trước khi cắt.

## Lần chạy đầu

1. Post một chi tiết đơn giản, chỉ phay mặt phẳng ngang.
2. Mở file trong [trang mô phỏng](../tools/index.html#mo-phong), xem hướng nghiêng có đúng không.
3. Chạy trên máy không gắn dao, không phôi.
4. Lặp lại với một khối lập phương phay các mặt nghiêng (3+2), sau đó mới đến 5 trục đồng thời.
5. Cắt thử trên xốp hoặc sáp.
