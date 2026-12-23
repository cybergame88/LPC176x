(RTCP test 2: hai truc xoay cung luc, khong dung)
(May XYZAC, firmware 5truc_AC_RTCP. Doc HUONG_DAN.md truoc khi chay)
(Truoc khi chay: homing, A=0, C=0, mui dao cham sat dau nhon tren ban)
(Chi chay sau khi test 1 dat)
M5
G21 G90 G94 G17 G54
M851
(MSG, RTCP da bat. Kiem tra A=0 va C=0 roi bam Cycle Start)
M0
G1 A0 C0 F100
G1 A10 C90 F200
G1 A-10 C180 F200
G1 A10 C270 F200
G1 A-10 C360 F200
G1 A0 C0 F200
(MSG, Mui dao phai dung yen tren dau nhon suot doan vua roi)
M0
G1 A30 C90 F400
G1 A-30 C180 F400
G1 A30 C270 F400
G1 A-30 C360 F400
G1 A0 C0 F400
(MSG, Mui dao phai dung yen tren dau nhon suot doan vua roi)
M0
M850
(MSG, Xong. RTCP da tat)
M30
