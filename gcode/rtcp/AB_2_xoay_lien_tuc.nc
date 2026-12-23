(RTCP test 2: hai truc xoay cung luc, khong dung)
(May XYZAB, firmware 5truc_AB_RTCP. Doc HUONG_DAN.md truoc khi chay)
(Truoc khi chay: homing, A=90, B=0, mui dao cham sat dau nhon tren ban)
(Chi chay sau khi test 1 dat)
M5
G21 G90 G94 G17 G54
M851
(MSG, RTCP da bat. Kiem tra A=90 va B=0 roi bam Cycle Start)
M0
G1 A90 B0 F100
G1 A100 B90 F200
G1 A80 B180 F200
G1 A100 B270 F200
G1 A80 B360 F200
G1 A90 B0 F200
(MSG, Mui dao phai dung yen tren dau nhon suot doan vua roi)
M0
G1 A120 B90 F400
G1 A60 B180 F400
G1 A120 B270 F400
G1 A60 B360 F400
G1 A90 B0 F400
(MSG, Mui dao phai dung yen tren dau nhon suot doan vua roi)
M0
M850
(MSG, Xong. RTCP da tat)
M30
