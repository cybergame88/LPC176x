(RTCP test 1: xoay tung goc roi dung de do)
(May XYZAB, firmware 5truc_AB_RTCP. Doc HUONG_DAN.md truoc khi chay)
(Truoc khi chay: homing, A=90, B=0, mui dao cham sat dau nhon tren ban)
(File nay chi xoay ban, khong co lenh X Y Z)
M5
G21 G90 G94 G17 G54
M851
(MSG, RTCP da bat. Kiem tra A=90 va B=0 roi bam Cycle Start)
M0
G1 A90 B0 F100
G1 A92 F100
(MSG, A=92: do khoang lech)
M0
G1 A95 F100
(MSG, A=95: do khoang lech)
M0
G1 A85 F100
(MSG, A=85: do khoang lech)
M0
G1 A105 F200
(MSG, A=105: do khoang lech)
M0
G1 A75 F200
(MSG, A=75: do khoang lech)
M0
G1 A120 F200
(MSG, A=120: do khoang lech)
M0
G1 A60 F200
(MSG, A=60: do khoang lech)
M0
G1 A90 F200
(MSG, A=90: phai ve dung vi tri ban dau)
M0
G1 B5 F100
(MSG, B=5: do khoang lech)
M0
G1 B90 F300
(MSG, B=90: do khoang lech)
M0
G1 B180 F300
(MSG, B=180: do khoang lech)
M0
G1 B270 F300
(MSG, B=270: do khoang lech)
M0
G1 B0 F300
G1 A110 B90 F200
(MSG, A=110 B=90: do khoang lech)
M0
G1 A110 B180 F200
(MSG, A=110 B=180: do khoang lech)
M0
G1 A70 B270 F200
(MSG, A=70 B=270: do khoang lech)
M0
G1 A90 B0 F200
(MSG, Ve goc ban dau: phai trung vi tri luc bat dau)
M0
M850
(MSG, Xong. RTCP da tat)
M30
