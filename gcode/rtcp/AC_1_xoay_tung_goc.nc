(RTCP test 1: xoay tung goc roi dung de do)
(May XYZAC, firmware 5truc_AC_RTCP. Doc HUONG_DAN.md truoc khi chay)
(Truoc khi chay: homing, A=0, C=0, mui dao cham sat dau nhon tren ban)
(File nay chi xoay ban, khong co lenh X Y Z)
M5
G21 G90 G94 G17 G54
M851
(MSG, RTCP da bat. Kiem tra A=0 va C=0 roi bam Cycle Start)
M0
G1 A0 C0 F100
G1 A2 F100
(MSG, A=2: do khoang lech)
M0
G1 A5 F100
(MSG, A=5: do khoang lech)
M0
G1 A-5 F100
(MSG, A=-5: do khoang lech)
M0
G1 A15 F200
(MSG, A=15: do khoang lech)
M0
G1 A-15 F200
(MSG, A=-15: do khoang lech)
M0
G1 A30 F200
(MSG, A=30: do khoang lech)
M0
G1 A-30 F200
(MSG, A=-30: do khoang lech)
M0
G1 A0 F200
(MSG, A=0: phai ve dung vi tri ban dau)
M0
G1 C5 F100
(MSG, C=5: do khoang lech)
M0
G1 C90 F300
(MSG, C=90: do khoang lech)
M0
G1 C180 F300
(MSG, C=180: do khoang lech)
M0
G1 C270 F300
(MSG, C=270: do khoang lech)
M0
G1 C0 F300
G1 A20 C90 F200
(MSG, A=20 C=90: do khoang lech)
M0
G1 A20 C180 F200
(MSG, A=20 C=180: do khoang lech)
M0
G1 A-20 C270 F200
(MSG, A=-20 C=270: do khoang lech)
M0
G1 A0 C0 F200
(MSG, Ve goc ban dau: phai trung vi tri luc bat dau)
M0
M850
(MSG, Xong. RTCP da tat)
M30
