# Đấu dây BTT SKR V1.4 / V1.4 Turbo với grblHAL

Áp dụng cho cấu hình build hiện tại trong `src/my_machine.h`:

- `BOARD_BTT_SKR_14_TURBO`, 3 trục X/Y/Z
- `TRINAMIC_ENABLE 2209` (TMC2209 chế độ UART)
- `USB_SERIAL_CDC 1`, spindle PWM mặc định, không bật thẻ SD

Đổi cấu hình thì chân có thể đổi theo. Gửi lệnh `$pins` để xem chân đang dùng (trừ Spindle PWM, xem [mục 6](#6-spindle)).

## 1. An toàn

- **Tắt nguồn và rút USB** trước khi đấu dây, cắm/rút driver hoặc motor. Rút motor khi đang có điện có thể làm hỏng driver.
- Chân tín hiệu dùng mức **3.3 V**. Không đưa 12/24 V vào đầu STOP, Probe, EXP1, EXP2.
- Không nối thẳng cuộn relay, van hoặc bơm vào EXP1. Phải qua module relay/MOSFET/opto.
- E-stop nên ngắt trực tiếp nguồn motor và spindle. Tín hiệu Reset vào board chỉ là lớp bảo vệ bổ sung.
- Dây điện lưới của spindle/biến tần phải đi riêng, vỏ máy phải nối đất.

## 2. Tổng quan

| Chức năng | Chân MCU | Vị trí trên board |
|---|---|---|
| Nguồn 12–24 V | – | DCIN |
| Motor X, Y, Z | – | Đầu motor X, Y, Z (Z có 2 đầu) |
| Công tắc hành trình X | P1.29 | X-STOP |
| Công tắc hành trình Y | P1.28 | Y-STOP |
| Công tắc hành trình Z | P1.27 | Z-STOP |
| Probe | P0.10 | Probe |
| Reset / E-stop | P0.18 | EXP2 chân 6 |
| Feed hold | P0.16 | EXP2 chân 4 |
| Cycle start | P0.15 | EXP2 chân 2 |
| Spindle PWM, công suất | **P2.5** | **BED** (12/24 V, cho spindle DC) |
| Spindle PWM, tín hiệu | **P1.24** | **Neopixel** (5 V, cho BLDC/ESC/module VFD) |
| Spindle bật/tắt | P1.23 | EXP1 chân 8 |
| Spindle chiều quay | P1.21 | EXP1 chân 6 |
| Flood (tưới nguội) | P1.19 | EXP1 chân 4 (xem lưu ý [mục 7](#7-tưới-nguội-và-ngõ-ra-phụ)) |
| Mist (phun sương) | P1.30 | EXP1 chân 1 |
| Ngõ ra phụ P0, P1, P2 | P1.18, P1.20, P1.22 | EXP1 chân 3, 5, 7 |

Sơ đồ EXP1/EXP2, nhìn từ trên xuống, xoay board sao cho cổng USB nằm phía dưới:

```plain
            EXP2                                  EXP1
         ----------                            ----------
     NC | 10    9 | GND                    5V | 10    9 | GND
  RESET |  8    7 | P1.31      Spindle bật  8 | P1.23 P1.22 | 7  Phụ P2
E-stop 6| P0.18 P3.25 | 5      Spindle chiều 6| P1.21 P1.20 | 5  Phụ P1
Hold   4| P0.16 P3.26 | 3      Flood        4 | P1.19 P1.18 | 3  Phụ P0
Start  2| P0.15 P0.17 | 1      (P0.28)      2 | P0.28 P1.30 | 1  Mist
         ----------                            ----------
```

Chân `RESET` (EXP2 chân 8) khởi động lại vi điều khiển, **không phải** chân E-stop của grblHAL. Trước khi cắm, dùng đồng hồ đo thông mạch chân 9 với GND để chắc chắn đúng chiều.

## 3. Nguồn

1. Nối nguồn DC 12–24 V vào **DCIN**, đúng cực `+` `-` in trên board. Khuyên dùng 24 V.
2. Jumper chọn nguồn 5 V:

| Jumper | Khi nào dùng |
|---|---|
| **VDD – +5V** | Chạy máy bình thường, 5 V lấy từ nguồn DCIN |
| **USB – +5V** | Chỉ thử kết nối trên bàn, không có nguồn DCIN |

Đèn đỏ D5 sáng là board có điện. Cấp riêng USB không làm motor chạy được.

## 4. Driver TMC2209 và motor

### Jumper dưới mỗi driver X, Y, Z

Tháo hết jumper, chỉ cắm **một** jumper ở hàng **CS/RX – M3** (hàng thứ 3 tính từ phía đầu motor):

```plain
   (phía đầu motor)
   [ ][ ]   MOSI – M1
   [ ][ ]   SCK  – M2
   [====]   CS/RX – M3   <-- cắm jumper
   [ ][ ]   MISO – RST
   (phía chân EN)
```

- Cắm driver đúng chiều: chân **EN** của driver trùng chữ **EN** trên board. Cắm ngược sẽ cháy.
- Gắn tản nhiệt, nên có quạt.

### Chân DIAG

Chân DIAG của TMC2209 nối chung với đầu STOP cùng trục. Nếu dùng công tắc hành trình, **cắt hoặc bẻ chân DIAG** để nó không cắm vào board. Nếu không, driver giữ tín hiệu ở mức thấp và công tắc không có tác dụng.

### Motor

Thứ tự chân đầu motor: `2B 2A 1A 1B`.

| Cuộn dây motor | Nối vào |
|---|---|
| Cuộn 1 (2 dây thông nhau) | 1A, 1B |
| Cuộn 2 (2 dây thông nhau) | 2A, 2B |

- Màu dây khác nhau tùy hãng, nên dùng đồng hồ đo để tìm từng cặp.
- Quay ngược: đổi bit trục trong `$3` (X=1, Y=2, Z=4), không cần đổi dây.
- Hai đầu Z mắc song song và dùng chung một driver, nên dòng bị chia đôi cho hai motor.
- Dòng motor (mA RMS): `$140` X, `$141` Y, `$142` Z. Mặc định 500. Đặt theo thông số motor và khả năng tản nhiệt.

## 5. Ngõ vào

### Công tắc hành trình (X/Y/Z-STOP)

Mỗi đầu có 3 chân: `5V`, `GND`, `tín hiệu`. Công tắc cơ chỉ dùng **GND và tín hiệu**, để trống `5V`. Board có sẵn điện trở kéo lên 3.3 V.

```plain
  Thường đóng (NC)                 Thường mở (NO)

   5V   --- (để trống)              5V   --- (để trống)
   GND  ------- COM                 GND  ------- COM
   SIG  ------- NC                  SIG  ------- NO
```

Dùng được cả hai loại, kể cả lẫn nhau giữa các trục. Khai báo bằng `$5`: cộng giá trị của **các trục dùng công tắc NO** (X = 1, Y = 2, Z = 4).

| Công tắc | Cài đặt |
|---|---|
| Tất cả NC | `$5=0` |
| Tất cả NO | `$5=7` |
| X, Y là NO; Z là NC | `$5=3` |
| Chỉ Z là NO | `$5=4` |

- Nên chọn **NC**: đứt dây hoặc tuột giắc là máy báo ngay. Với NO, đứt dây thì công tắc mất tác dụng mà không có cảnh báo.
- Hai công tắc ở hai đầu một trục dùng chung một đầu STOP: loại NC mắc **nối tiếp**, loại NO mắc **song song**. Không trộn NC và NO trên cùng một trục.
- Trục chưa lắp công tắc: đặt như loại NO.

Cảm biến tiệm cận: chỉ nối trực tiếp loại NPN có ngõ ra cực thu hở (NPN NO đặt như công tắc NO, NPN NC đặt như NC). Loại PNP hoặc loại có ngõ ra kéo lên 12/24 V phải qua opto.

### Nút điều khiển và probe

| Tín hiệu | Dây 1 | Dây 2 |
|---|---|---|
| E-stop | EXP2 chân 6 | EXP2 chân 9 (GND) |
| Feed hold | EXP2 chân 4 | EXP2 chân 9 (GND) |
| Cycle start | EXP2 chân 2 | EXP2 chân 9 (GND) |
| Probe | Probe – tín hiệu (P0.10) | Probe – GND |

Các chân này nối gần như trực tiếp vào vi điều khiển. Dây dài hoặc đi gần spindle nên dùng dây bọc chống nhiễu, tốt hơn là qua opto.

Với probe chạm: kẹp GND vào mũi dao, tấm chạm nối vào chân tín hiệu.

### Cài đặt `$14` và `$6`

Mặc định (`$14=0`, `$6=0`) dành cho tiếp điểm **NC**. Chân để hở bị coi là đang kích hoạt, nên board báo `Alarm` với `Pn:RHSP`.

`$14` là tổng các bit cần đảo: Reset = 1, Feed hold = 2, Cycle start = 4.

| Trường hợp | Lệnh |
|---|---|
| Chưa nối nút nào (chỉ để thử) | `$14=7` |
| E-stop NC, Feed hold và Cycle start là NO hoặc chưa nối | `$14=6` |
| Tấm chạm probe (NO) hoặc chưa nối probe | `$6=1` |

> Với `$14=7`, nút E-stop NC sẽ hoạt động ngược. Khi nối E-stop phải đổi sang `$14=6`.

## 6. Spindle

Firmware xuất **cùng một tín hiệu PWM ra hai đầu**:

| Đầu nối | Chân | Dạng tín hiệu | Dùng cho |
|---|---|---|---|
| **BED** | P2.5 | Công suất 12/24 V: `HB+` luôn có điện, `HB-` đóng xuống GND | Spindle DC (6.1) |
| **Neopixel** | P1.24 | Tín hiệu 5 V qua chip đệm | Brushless/ESC (6.2), VFD qua module 0–10 V (6.3) |

> **Chỉ nối và cấp nguồn cho một spindle tại một thời điểm.** `M3`/`M4` tác động lên cả hai đầu. Với cài đặt cho ESC, đầu BED có xung 5% **kể cả khi đã `M5`**, nên phải tháo spindle DC ra.
>
> Đổi loại spindle thì đặt lại cài đặt `$` **trước khi** nối spindle mới.

- Cần firmware build từ ngày 23/12/2026 trở đi. Bản cũ chỉ xuất PWM ra BED.
- `$pins` báo Spindle PWM ở `P2.4` (đầu HE1). Thông tin này không đúng, PWM nằm ở hai đầu trong bảng trên.

**Đầu Neopixel** có 3 chân: `NPWR`, tín hiệu, `GND`. Dây spindle chỉ dùng **tín hiệu và GND**, để trống `NPWR`. Jumper chọn nguồn `NPWR` phải ở vị trí **NPWR – 5V** (khi không gắn module DCDC rời), nếu không chip đệm không có nguồn.

Trước khi nối lần đầu, đo chân tín hiệu so với GND: phải là 0 V khi board khởi động và khi `M5`, gần 5 V khi chạy `S` tối đa (với `$34=0`, `$36=100`).

### 6.1 Spindle DC 12/24 V

Dùng khi điện áp spindle bằng điện áp nguồn DCIN:

```plain
  HB+ ----+---- Spindle +
          |
       [diode]   (vạch/cathode về phía HB+)
          |
  HB- ----+---- Spindle -
```

- Bắt buộc có diode Schottky hoặc diode nhanh, chịu được dòng của spindle.
- Nhà sản xuất giới hạn đầu BED ở **144 W** (12 A ở 12 V, 6 A ở 24 V). Dòng khởi động cũng phải nằm trong khả năng của nguồn và cầu chì.
- Spindle 48 V hoặc công suất lớn hơn: dùng driver DC riêng và nguồn riêng, đấu tín hiệu như mục 6.2.
- Cách đấu này không đảo chiều được (`M4` vẫn quay cùng chiều).

Gợi ý cài đặt: `$33=1000`, `$34=0`, `$35=0`, `$36=100`.

### 6.2 Spindle brushless (BLDC)

Nguồn của driver BLDC lấy **trực tiếp từ bộ nguồn**, không lấy từ đầu BED.

**Nối tín hiệu tốc độ** từ đầu Neopixel:

```plain
  Neopixel tín hiệu (P1.24) ------- PWM / tốc độ vào
  Neopixel GND -------------------- GND tín hiệu của driver
  Neopixel NPWR ------------------- (để trống)
```

- Dây 5 V hoặc BEC của driver/ESC **không** nối vào board.
- Chỉ nối thẳng khi GND tín hiệu của driver cách ly với điện lưới. Driver chạy trực tiếp từ điện lưới có thể có GND mang điện nguy hiểm, khi đó bắt buộc dùng opto cách ly.
- Dây dài hoặc nhiễu nhiều: dùng dây bọc giáp, hoặc thêm bộ cách ly.

**Driver BLDC công nghiệp** (có các chân như `EN`, `F/R`, `VR`/`SV`, `GND`; tên tùy hãng):

| Chức năng | Board | Nối đến driver |
|---|---|---|
| Tốc độ, ngõ vào PWM 5 V | Neopixel (tín hiệu + GND) | Chân PWM + GND |
| Tốc độ, ngõ vào 0–5 V hoặc 0–10 V | Neopixel qua module PWM → 0–10 V (như mục 6.3) | `VR` / `SV` |
| Bật/tắt | EXP1 chân 8 → module relay | `EN` – `GND` |
| Chiều quay | EXP1 chân 6 → module relay | `F/R` – `GND` |

- Ngõ vào chỉ nhận 0–5 V thì phải chỉnh module sao cho mức tối đa là 5 V **trước khi** nối vào driver.
- Không đảo chiều khi spindle đang quay. Dừng bằng `M5` và chờ trước khi chuyển `M3`/`M4`.
- Gợi ý cài đặt khi dùng PWM: `$33=1000` (theo dải tần số trong tài liệu của driver), `$34=0`, `$35=0`, `$36=100`.

#### ESC kiểu RC (máy bay, drone, xe điều khiển)

ESC đọc **độ dài xung** (1–2 ms, lặp lại 50 lần/giây), không đọc tỷ lệ phần trăm như driver BLDC công nghiệp. Ở 50 Hz mỗi chu kỳ dài 20 ms, nên 1 ms = 5% và 2 ms = 10%.

**Loại không dùng được với cài đặt dưới đây:**

- ESC chỉ nhận tín hiệu số (như DShot).
- ESC đang ở chế độ **hai chiều** (thường gặp ở xe): 1.5 ms là dừng, 1 ms là chạy lùi, nên spindle sẽ **quay ngược khi `M5`**. Phải chuyển ESC sang chế độ một chiều trước.

**Đấu dây** (màu dây có thể khác tùy hãng, kiểm tra tài liệu ESC):

| Dây ESC | Nối vào |
|---|---|
| Tín hiệu (trắng/vàng/cam) | Neopixel, chân tín hiệu (P1.24) |
| GND (đen/nâu) | Neopixel, GND |
| 5 V BEC (đỏ), nếu có | **Để trống, bọc cách điện** |
| Nguồn động lực | Bộ nguồn riêng, đúng điện áp và đủ dòng cho ESC |
| 3 dây motor | Motor brushless. Quay ngược thì đổi chỗ 2 trong 3 dây (khi đã tắt nguồn) |

**Cài đặt:**

| Cài đặt | Giá trị | Ý nghĩa |
|---|---|---|
| `$30` | Ví dụ 10000 | Tốc độ tối đa thật của spindle (vòng/phút) |
| `$31` | 0 | Tốc độ tối thiểu |
| `$33` | 50 | Tần số 50 Hz |
| `$34` | 5 | Dừng (`M5`): xung 1 ms |
| `$35` | 5 | Tốc độ thấp nhất: xung 1 ms |
| `$36` | 10 | Tốc độ cao nhất: xung 2 ms |

Với `$30=10000`, lệnh `M3 S5000` cho xung khoảng 1.5 ms (50% ga). Đa số ESC chỉ điều khiển mức ga, không giữ vòng/phút cố định, nên tốc độ thật có thể lệch và giảm khi có tải.

**Lần chạy đầu:**

1. **Tháo dao** và **tháo spindle DC khỏi đầu BED** (đầu BED có xung 5% kể cả sau `M5`).
2. Khi ESC **chưa có điện**, nhập các cài đặt trên, khởi động lại board, mở khóa Alarm (`$X`) rồi gửi `M5`.
3. Đo điện áp DC giữa chân tín hiệu và GND của đầu Neopixel:

| Lệnh | Điện áp trung bình |
|---|---|
| `M5` | khoảng 0.25 V |
| `M3` với S bằng `$30` | khoảng 0.5 V |

4. Gửi lại `M5`, sau đó mới cấp điện cho ESC và chờ tiếng bíp báo sẵn sàng.
5. Chạy `M3` với S khoảng 10% của `$30`, rồi tăng dần. Nếu chưa quay, tăng thêm hoặc hiệu chuẩn hành trình ga theo hướng dẫn của hãng.

**Khi sử dụng:**

- Bật board trước, cấp điện ESC sau. Tắt thì ngược lại: `M5`, ngắt điện ESC, rồi mới tắt board.
- **Không cấp điện cho ESC khi còn cài đặt của spindle DC hoặc driver BLDC công nghiệp.** Tín hiệu sai dạng, ESC có thể chạy bất thường.
- `M4` không đảo chiều được, spindle vẫn quay cùng chiều với `M3`.
- E-stop phải ngắt được nguồn động lực của ESC.

### 6.3 Biến tần (VFD) có ngõ vào 0–10 V

> **Điện áp nguy hiểm.** Tụ trong biến tần còn điện sau khi ngắt. Chờ đủ thời gian ghi trong tài liệu biến tần rồi mới mở nắp.

Cần module chuyển PWM sang 0–10 V nhận được PWM mức 5 V. Nên chọn loại **có cách ly** để chống nhiễu và bảo vệ board:

| Board | Nối đến |
|---|---|
| Neopixel tín hiệu (P1.24) | PWM+ của module |
| Neopixel GND | PWM- / GND của module |
| Ngõ ra 0–10 V của module | Ngõ vào analog của biến tần (thường ghi `VI`/`AVI` và `ACM`/`GND`) |
| EXP1 chân 8 (P1.23) → module relay | Chân chạy thuận (FWD) và chân chung (COM/DCM) của biến tần |
| EXP1 chân 6 (P1.21) → module relay | Chân đảo chiều (REV), nếu cần |

- **Không** nối đầu BED vào biến tần hoặc module 0–10 V.
- Cấp nguồn cho module (thường 12–24 V) theo tài liệu của module.
- Trong biến tần, chọn nguồn lệnh chạy là **chân ngoài** và nguồn tần số là **ngõ vào analog 0–10 V**. Mã tham số tùy hãng.
- Trên board, P1.21 chỉ báo chiều quay, còn P1.23 bật cho cả `M3` lẫn `M4`. Biến tần cần đặt kiểu điều khiển "chạy/dừng + chiều". Nếu chỉ quay một chiều thì không cần nối P1.21.
- Dây động lực từ biến tần đến spindle dùng cáp bọc giáp, giáp nối đất, đi xa dây tín hiệu.
- Đợi spindle đạt tốc độ: đặt `$394` (giây) theo thời gian tăng tốc của biến tần.

Gợi ý cài đặt: `$33=1000` (hoặc theo dải tần số của module), `$34=0`, `$35=0`, `$36=100`. Sau đó chỉnh module để ngõ ra đạt 10 V ở tốc độ tối đa.

### 6.4 Cài đặt chung

| Cài đặt | Ý nghĩa |
|---|---|
| `$30` / `$31` | Tốc độ tối đa / tối thiểu (vòng/phút) theo spindle thật |
| `$33` | Tần số PWM (Hz) |
| `$34` / `$35` / `$36` | PWM khi tắt / thấp nhất / cao nhất (%) |
| `$16` | Đảo tín hiệu: bật/tắt = 1, chiều quay = 2, PWM = 4 |
| `$32` | Để `0` khi dùng spindle (`1` là chế độ laser) |

Module relay phải nhận được mức kích 3.3 V và chung GND với board (EXP1 chân 9). Nếu relay kích mức thấp, dùng `$16` để đảo. Khi đó hãy kiểm tra relay có tự đóng lúc board đang khởi động hay không **trước khi** nối vào spindle.

## 7. Tưới nguội và ngõ ra phụ

Các chân này là ngõ ra logic 3.3 V, dùng để kích module relay/MOSFET:

| Chức năng | Chân | Lệnh |
|---|---|---|
| Flood | EXP1 chân 4 | `M8` / `M9` |
| Mist | EXP1 chân 1 | `M7` / `M9` |
| Phụ P0 / P1 / P2 | EXP1 chân 3 / 5 / 7 | `M64 Px` bật, `M65 Px` tắt |

> **Phiên bản firmware:** bản build trước ngày 23/12/2026 có lỗi làm Flood nháy và tắt cả Flood lẫn Mist mỗi khi firmware đọc driver TMC2209. Lỗi đã sửa trong `src/tmc_uart.c`. Phải build và nạp lại firmware trước khi dùng hai ngõ ra này.

Các đầu HE0, HE1, FAN0 chưa được firmware sử dụng. FAN1, FAN2, FAN3 luôn có điện áp nguồn, dùng được cho quạt làm mát driver.

## 8. Kiểm tra lần đầu

Làm theo thứ tự, chưa gắn dao và giữ tay gần nút tắt nguồn.

1. Chỉ cấp nguồn DCIN: đèn D5 sáng, không có mùi hoặc linh kiện nóng bất thường.
2. Kết nối phần mềm qua cổng COM của board, gửi `$I`, thấy `BOARD:BTT SKR V1.4 Turbo`.
3. Đặt `$14`, `$6`, `$5` theo mục 5, reset rồi gửi `$X`. Có thể nhập các cài đặt `$` bằng công cụ [skr14-config.html](../tools/skr14-config.html) (mở bằng Chrome hoặc Edge).
4. Gửi `?` và nhấn thử từng công tắc. Chữ tương ứng trong `Pn:` phải xuất hiện khi nhấn và mất khi thả:

| Chữ | Tín hiệu |
|---|---|
| `X` `Y` `Z` | Công tắc hành trình |
| `P` | Probe |
| `R` | Reset / E-stop |
| `H` | Feed hold |
| `S` | Cycle start |

5. Chạy thử từng trục 1 mm ở tốc độ thấp: `$J=G91 X1 F100`. Kiểm tra chiều, rồi chỉnh `$3` nếu ngược.
6. Đo quãng đường thật và chỉnh `$100`–`$102` (bước/mm).
7. Khi công tắc đã đúng, bật giới hạn cứng `$21=1` và homing `$22=1`.
8. Thử spindle sau cùng. Đo tín hiệu ở `S0`, 50% và 100% tốc độ **trước khi** nối vào driver/biến tần, rồi mới chạy thật từ tốc độ thấp.

## 9. Lỗi thường gặp

| Hiện tượng | Kiểm tra |
|---|---|
| `Alarm`, `Pn:RHSP` | Chân điều khiển để hở, xem `$14` và `$6` |
| Nhấn công tắc hành trình không có tác dụng | Chân DIAG của TMC2209 chưa cắt |
| Motor không giữ/không quay, báo lỗi driver | Nguồn DCIN, jumper UART, chiều cắm driver |
| Motor rung nhưng không quay | Sai cặp cuộn dây, tốc độ/gia tốc quá cao |
| Không có PWM ở HE1 | Đúng, PWM nằm ở BED và Neopixel |
| Không có PWM ở Neopixel | Firmware cũ, hoặc jumper `NPWR` sai vị trí |
| Công tắc báo ngược (nhấn thì tắt, thả thì hiện) | Sai loại NC/NO, đổi bit của trục đó trong `$5` |
| ESC kêu bíp liên tục, không chạy | `$33`–`$36` chưa đúng, hoặc ESC chưa nhận xung 1 ms lúc khởi động |
| Spindle/biến tần chạy sai tốc độ | `$30` chưa khớp tốc độ tối đa, module 0–10 V chưa chỉnh |

## Nguồn tham khảo

- Firmware: `src/boards/btt_skr_1.4_turbo_map.h`, `src/driver.c`, `src/grbl-lpc/pwm_driver.c`, `src/tmc_uart.c`
- [Schematic, manual và pinout của BTT](https://github.com/bigtreetech/BIGTREETECH-SKR-V1.3/tree/master/BTT%20SKR%20V1.4/Hardware)
