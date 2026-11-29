/*
PHAN TICH CHI TIET THU TUC: usp_REP_Tinh_FinancePlan_1b

NGAY PHAN TICH: 2024
THU TUC: dbo.usp_REP_Tinh_FinancePlan_1b
NGON NGU: T-SQL (SQL Server, compat level 150)
KIEN TRUC: Bravo B10R1

================================================================================
1. TOM TAT CHUC NANG
================================================================================

Thu tuc nay la dong co tinh toan cho bao cao "So sanh Ke hoach vs Thuc te"
(Actual vs Plan) ve doanh thu va loi nhuan.

- Muc dich: Tong hop du lieu tu So cai (General Ledger) va Bang ke hoach
  (Business Plan), sau do Pivot theo thang, dung cay chi tieu theo cong thuc
  dinh nghia trong B10BusinessPlanPNDetail, va tra ve bang ket qua cung
  Layout XML de hien thi.

- Phan tich theo chieu: Don vi co so (Branch), Nhom khach hang (MESGroupCode),
  Dong san pham/Nhom san pham (ProductLine/ProductGroup), Tai khoan (Account).

- Dac biet: Ho tro hop nhat bao cao theo nhom don vi (@_BranchCode1) va xu ly
  rieng cho cac don vi theo doi doanh thu theo hop dong kinh doanh
  (@_M_BranchFollowRevenueByBizdoc).

================================================================================
2. THAM SO DAU VAO
================================================================================

| Tham so                              | Kieu         | Mac dinh    | Vai tro                                    |
|--------------------------------------|--------------|-------------|--------------------------------------------|
| @_DocDate1                           | DATE         | NULL        | Ngay bat dau ky bao cao                    |
| @_DocDate2                           | DATE         | NULL        | Ngay ket thuc ky bao cao                   |
| @_MESGroupCode_List                  | VARCHAR(512) | ''          | Loc theo nhom khach hang MES               |
| @_Account                            | NVARCHAR(2000)| '511,521'  | Tai khoan doanh thu chinh de loc           |
| @_ExcludeCrspAccount                 | VARCHAR(2000)| '911'       | Tai khoan doi ung can loai tru             |
| @_CrspAccount                        | VARCHAR(2000)| '521'       | Tai khoan doi ung can bao gom              |
| @_BranchCode                         | NVARCHAR(24) | ''          | Ma don vi co so don le                     |
| @_nUserId                            | INT          | 0           | Id nguoi dung bao cao                      |
| @_LangId                             | INT          | 0           | Id ngon ngu hien thi                       |
| @_CurrencyCode0                      | CHAR(3)      | 'VND'       | Tien te quy doi                            |
| @_IsRound                            | INT          | 0           | Co lam tron: 1 = lam tron den 1.000.000    |
| @_LAYOUT_XML                         | NVARCHAR(MAX)| '' OUTPUT   | Layout XML tra ve cho man hinh             |
| @_DefinitionTableName                | NVARCHAR(32) | 'B10BusinessPlanPNDetail' | Bang dinh nghia chi tieu bao cao |
| @_RepId1                             | VARCHAR(16)  | 'I040000057'| Stt chi tieu Thuc te trong bang dinh nghia |
| @_RepId2                             | VARCHAR(16)  | 'I020000005'| Stt chi tieu Ke hoach trong bang dinh nghia|
| @_StrTime                            | VARCHAR(MAX) | '' OUTPUT   | Thoi gian chay thu tuc                     |
| @_FORMCOMMANDNAME                    | VARCHAR(MAX) | '' OUTPUT   | Ten Command hien thi form                  |
| @_M_BranchFollowRevenueByBizdoc      | NVARCHAR(128)| 'I24'       | Ma nhom don vi theo doi doanh thu theo HD KD|
| @_IsGetPlan                          | INT          | 0           | Co lay du lieu ke hoach                    |
| @_Type_REP_RevenuePlanPN             | NVARCHAR(128)| 'ProductLine'| Chieu phan tich san pham                  |
| @_BranchReportId                     | INT          | NULL        | Id bao cao nhom don vi (dang bi comment)   |
| @_BranchCode1                        | NVARCHAR(128)| ''          | Ma nhom don vi co so hop nhat              |

LU Y: @_DocDate1 va @_DocDate2 la bat buoc ve mat nghiep vu. Neu NULL, cac
truy van loc theo ngay se tra ve toan bo du lieu hoac loi logic.

================================================================================
3. KET QUA DAU RA
================================================================================

- Tap ket qua chinh: SELECT * FROM #kq_DoanhThu_Thanhtien WHERE IsPrint = 1
  ORDER BY _GroupOrder, ProductCode
  - Cac cot: BranchCode1, BranchCode, Id, ProductLevelId, ProductClassId,
    ProductGroupId, ProductLineId, ProductCode, ProductDescription,
    MESGroupCode, ParentId, IsGroup, IsPrint, ItemNo, Formula, ItemLevel,
    va cac cot thang (pivot tu #ColList).

- Thay doi du lieu: Khong. Thu tuc chi thao tac tren bang tam
  (#tblTmp1, #CtTmpGeneralLedger, #FinPlan, #kq_DoanhThu_Thanhtien, v.v.).

- OUTPUT Parameters: @_LAYOUT_XML (boc trong <panelReporter>),
  @_StrTime (thoi gian chay).

================================================================================
4. PHAN TICH LUONG XU LY
================================================================================

KHOI 1: Khoi tao va xay dung dieu kien loc
- Khoi tao bien lam tron (@_Num_Round), bien debug.
- Xay dung chuoi @_Key chua dieu kien loc cho So cai:
  * Account LIKE '511%' OR Account LIKE '521%'
  * CrspAccount NOT LIKE '911%'
  * CrspAccount LIKE '521%'
  * CustomerId IN (SELECT Id FROM B20Customer WHERE MESGroupCode IN (...))

KHOI 2: Nap dinh nghia chi tieu bao cao (Actual)
- Tao #tblTmp1 va #tblTmp1_Branch tu B10BusinessPlanPNDetail voi
  Stt = @_RepId1 (chi tieu thuc te).
- usp_sys_CreateTable dam bao cau truc bang tam dung chuan Bravo.

KHOI 3: Xu ly theo tung Don vi co so (Branch Loop 1)
- Neu @_BranchCode = 'I00' (hop nhat) va @_BranchCode1 <> '': Lay danh sach
  don vi con tu ufn_B00BrConsolidation_GetChildTable(@_BranchCode1, '').
- Nguoc lai: Lay don vi con tu ufn_B00BrConsolidation_GetChildTable('', @_BranchCode).
- Vong lap WHILE qua @_BranchList:
  * Nap lai #tblTmp1_Branch voi chi tieu cua don vi.
  * Cap nhat ItemNo va Formula: them ma don vi (@_Ma_DvcsFilter) vao cuoi
    moi ItemNo va trong cong thuc Formula (dung STRING_SPLIT va STRING_AGG).
  * Noi #tblTmp1_Branch vao #tblTmp1.

KHOI 4: Tao cot thang (Header)
- Tao #ColList bang cach goi usp_GenerateReportHeader_ActualPlan.
- Bang nay chua: Tt (0=Total, <>0=Thang), ColName (ten cot thang nhu Thang01),
  Row_0_VN, v.v.

KHOI 5: Thu thap du lieu So cai (Actual Data)
- Tao #CtTmpGeneralLedger tu B00CtTmp (cau truc chuan cua chi tiet so cai).
- Vong lap WHILE qua @_BranchList:
  * Goi usp_B30GeneralLedger_GetData de lay du lieu so cai cho tung don vi,
    loc theo @_Key.
- Sau khi co du du lieu:
  * Cap nhat CustomerId = CustomerId0, Quantity (dao dau neu DocGroup = 2).
  * Tinh Co_No = CreditAmount - DebitAmount, No_Co = DebitAmount - CreditAmount.
  * Join voi B20Customer de lay MESGroupCode.
  * Cap nhat Type = 'ACTUAL', M_DocDate = MONTH(DocDate),
    Y_DocDate = YEAR(DocDate).
  * Cap nhat Thang tu #ColList (khi Type = '0').

KHOI 6: Thu thap du lieu Ke hoach (Plan Data)
- Tao #FinPlan tu B00CtTmp.
- Neu @_IsGetPlan = 1: Goi usp_FinPlanDetail_GetData de nap du lieu ke hoach
  tu B10BusinessPlanPNDetail.
- Cap nhat Type = 'PLAN', M_DocDate, Y_DocDate, Thang (tu #ColList khi
  Type = '1').
- Xoa du lieu ke hoach co DocDate < @_DocDate1.
- Noi #FinPlan vao #CtTmpGeneralLedger voi Account = '511', Co_No = Amount.
- Neu @_IsRound = 1: Chia Co_No cho @_Num_Round (1.000.000).

KHOI 7: Cap nhat thong tin danh muc
- Goi usp_sys_Update_Col_By_List_Cats de cap nhat CustomerCode, CustomerName
  tu #CtTmpGeneralLedger.
- Goi usp_sys_Update_Col_By_List_Cats voi @_List_Cats = 'Item' de cap nhat
  ProductLevelId, ProductClassId, ProductGroupId, ProductLineId, Unit.
- Xu ly rieng cho don vi theo doi theo HD KD
  (@_M_BranchFollowRevenueByBizdoc chua @_DataCode_Branch):
  * Dynamic SQL de join voi B3xBizDocSO, B3xAccDocSales1,
    B3xAccDocJournalEntry va cap nhat ProductGroupId neu con NULL.
- Cap nhat ProductLevelId tu B20ProductGroup va B20ProductClass neu con NULL.

KHOI 8: Pivot du lieu doanh thu
- Tao #kq_DoanhThu_Thanhtien.
- Xay dung @_Key_DoanhThu: Loc Account LIKE '511%' OR CrspAccount LIKE '521%'
  OR CrspAccount LIKE '3332%'...
- Goi usp_pivot_KHTC de Pivot #CtTmpGeneralLedger thanh
  #kq_DoanhThu_Thanhtien, nhom theo MESGroupCode, BranchCode,
  [ProductLineId/ProductGroupId...], pivot theo Thang, aggregate SUM(Co_No).
- Cap nhat ProductCode, ProductDescription tu bang danh muc
  (B20ProductLine hoac B20ProductGroup theo @_Type_REP_RevenuePlanPN).
- Tao Clustered Index tren BranchCode de toi uu.
- Cap nhat ParentId tu #tblTmp1 dua tren VarKey = 'MESGroupCode' va VarValue.

KHOI 9: Dung cay chi tieu (Tree Building)
- Nap chi tieu tu #tblTmp1 vao #kq_DoanhThu_Thanhtien (voi IsGroup = 1,
  ParentId_Tree = -1).
- Su dung OUTPUT vao @tabl de lay Id_Tree.
- Cap nhat ParentId_Tree cho cac dong du lieu bang cach match MESGroupCode
  voi VarValue trong #tblTmp1.
- Goi usp_sys_Update_GroupOrder de tinh _GroupOrder.

KHOI 10: Tinh toan cong thuc va tra ve ket qua
- Tinh ItemNo cho cac dong con (dung ROW_NUMBER() theo _GroupOrder).
- Tinh Formula cho cac dong cha (dung STRING_AGG).
- Goi usp_sys_SumValue de tinh toan cac chi tieu theo Formula.
- Xoa cac dong co tat ca cot thang bang 0.
- SELECT * FROM #kq_DoanhThu_Thanhtien WHERE IsPrint = 1.
- Tra ve @_LAYOUT_XML.

================================================================================
5. DOI TUONG CO SO DU LIEU LIEN QUAN
================================================================================

BANG (DATA):
| Bang                     | Vai tro                                              |
|--------------------------|------------------------------------------------------|
| B10BusinessPlanPNDetail  | Dinh nghia chi tieu bao cao (ItemNo, Formula, ...)   |
| B20Customer              | Thong tin khach hang, MESGroupCode                   |
| B20ProductGroup          | Danh muc nhom san pham                               |
| B20ProductClass          | Danh muc lop san pham                                |
| B20ProductLine (dong)    | Danh muc dong san pham                               |
| B3xBizDocSO (dong)       | Chung tu ban hang, lay ProductGroupId                |
| B3xAccDocSales1 (dong)   | Chi tiet so cai ban hang, lay ProductGroupId         |
| B3xAccDocJournalEntry(dong)| Chung tu nhat ky, lay ProductGroupId               |
| B00Branch                | Thong tin don vi co so                               |

BANG (SYS):
| Bang     | Vai tro                                        |
|----------|------------------------------------------------|
| B00CtTmp | Bang cau truc chung tu, dung lam mau tao bang  |

THU TUC:
| Thu tuc                              | Vai tro                              |
|--------------------------------------|--------------------------------------|
| usp_sys_CreateTable                  | Tao bang tam theo cau truc base table|
| usp_sys_Append                       | Nap du lieu tu base table vao bang   |
| usp_sys_CheckDebugTime               | Ghi log thoi gian tung buoc          |
| usp_sys_Update_Col_By_List_Cats      | Cap nhat Code/Name tu danh muc       |
| usp_sys_Update_GroupOrder            | Tinh _GroupOrder cho cay             |
| usp_sys_SumValue                     | Tinh toan gia tri theo cong thuc     |
| usp_B30GeneralLedger_GetData         | Lay du lieu so cai theo dieu kien    |
| usp_FinPlanDetail_GetData            | Lay du lieu ke hoach                 |
| usp_GenerateReportHeader_ActualPlan  | Tao cot thang cho bao cao            |
| usp_pivot_KHTC                       | Pivot du lieu dong                   |

HAM:
| Ham                                  | Vai tro                              |
|--------------------------------------|--------------------------------------|
| ufn_B00BrConsolidation_GetChildTable | Lay danh sach don vi con (hop nhat)  |
| ufn_sys_StrExcuteTime                | Tinh thoi gian chay                  |

BANG TAM:
| Bang tam               | Vai tro                              |
|------------------------|--------------------------------------|
| #tblTmp1, #tblTmp1_Branch | Chi tieu bao cao theo don vi      |
| #ColList               | Cot thang (header)                   |
| #CtTmpGeneralLedger    | Du lieu so cai + ke hoach gop        |
| #FinPlan               | Du lieu ke hoach rieng               |
| #kq_DoanhThu_Thanhtien | Ket qua Pivot + cay chi tieu         |
| @_BranchList           | Danh sach don vi can xu ly           |
| @tabl                  | Thong tin cay chi tieu (Id_Tree)     |

================================================================================
6. KIEM TRA TINH DUNG DANH
================================================================================

NGUY CO TINH SAI:

1. JOIN trung ban ghi trong cap nhat ProductGroupId:
   - Khi join #CtTmpGeneralLedger voi B3xBizDocSO qua BizDocId_C2 = BizDocId,
     neu mot dong so cai lien ket nhieu dong ban hang, ProductGroupId co the
     bi ghi de ngau nhien (khong deterministic). Tuong tu voi
     B3xAccDocSales1 (join qua Stt, RowId) va B3xAccDocJournalEntry.
   - Khuyen nghi: Dam bao dieu kien JOIN la duy nhat, hoac dung
     TOP 1 ORDER BY / OUTER APPLY neu co nhieu ban ghi.

2. Xu ly NULL trong cap nhat danh muc:
   - Cac cau UPDATE ... SET ... = IIF(ISNULL(..., 0) = 0, ..., ...) co the
     ghi de gia tri hien co neu logic khong dung. Can kiem tra ky nghiep vu
     "chi cap nhat neu NULL".

3. Lam tron so:
   - @_Num_Round duoc dung de chia Co_No. Neu @_IsRound = 1, tat ca so tien
     (ca Actual lan Plan) deu bi chia. Can dam bao day la yeu cau nghiep vu.

4. Pham vi thoi gian ke hoach:
   - Chi xoa DocDate < @_DocDate1, khong xoa DocDate > @_DocDate2. Co the
     dan den ke hoach cua thang sau duoc dua vao bao cao neu Thang trung.

TRUONG HOP BIEN:

- Tham so ngay NULL: Neu @_DocDate1 hoac @_DocDate2 la NULL, cac truy van
  BETWEEN se tra ve ket qua khong mong muon (toan bo du lieu hoac loi).

- Khong co du lieu: Neu khong co du lieu trong pham vi, bao cao tra ve bang
  rong. Can kiem tra xu ly Layout XML co dung khong.

- Gia tri am: Doanh thu am (hoan tra) duoc tinh binh thuong trong
  SUM(Co_No). Can kiem tra xem co can tach rieng cot "Hoan tra" khong.

================================================================================
7. PHAN TICH HIEU NANG VA KHA NANG BAO TRI
================================================================================

VAN DE HIEU NANG:

1. Vong lap WHILE qua don vi:
   - Thu tuc duyet tung don vi trong @_BranchList de goi
     usp_B30GeneralLedger_GetData va usp_sys_Append. Neu co 10 don vi, se
     goi 10 lan.
   - De xuat: Neu usp_B30GeneralLedger_GetData ho tro nhieu don vi, nen gop
     lai. Hoac dung UNION ALL tu nhieu lan goi.

2. Dynamic SQL:
   - Cac cau EXECUTE sys.sp_executesql xay dung ten bang dong
     (B3xBizDocSO, B3xAccDocSales1, v.v.) gay kho khan cho viec tai su dung
     ke hoach thuc thi (plan cache miss).
   - De xuat: Neu so luong DataCode_Branch co dinh, nen viet cung cac cau
     UPDATE, hoac dung MERGE voi UNPIVOT.

3. Bang tam lon:
   - #CtTmpGeneralLedger co the chua hang trieu dong. Khong co index nao
     duoc tao tren cac cot JOIN (CustomerId0, Stt, RowId).
   - De xuat: Tao index tam thoi tren cac cot JOIN neu thu tuc chay cham.

4. STRING_SPLIT va STRING_AGG:
   - Dung trong vong lap branch de cap nhat Formula. Neu so luong chi tieu
     lon, co the gay cham.

VAN DE BAO TRI:

1. Ma kho doc: 926 dong, nhieu khoi logic gop chung. Nen tach thanh cac
   thu tuc con hoac them chu thich ro rang.

2. Hardcoded values: '511', '521', '911', 'I00', 'I24', 'ProductLine' nen
   dua vao tham so hoac bang cau hinh.

3. Dynamic table names: B3xBizDocSO, B3xAccDocSales1, B3xAccDocJournalEntry
   phu thuoc vao DataCode_Branch. Neu cau truc bang thay doi, thu tuc se loi.

================================================================================
8. DE XUAT CAI THIEN
================================================================================

UU TIEN CAO: SUA LOI LOGIC

1. Kiem tra dieu kien JOIN trong cap nhat ProductGroupId:
   - Hien tai: INNER JOIN dbo.B3xBizDocSO AS biz ON kq.BizDocId_C2 = biz.BizDocId
   - De xuat: Them kiem tra duy nhat bang cach SELECT DISTINCT BizDocId,
     ProductGroupId tu B3xBizDocSO WHERE DocDate BETWEEN @_DocDate1 AND @_DocDate2

2. Xu ly tham so ngay NULL:
   - IF @_DocDate1 IS NULL SET @_DocDate1 = '1900-01-01'
   - IF @_DocDate2 IS NULL SET @_DocDate2 = '2099-12-31'

UU TIEN TRUNG BINH: TOI UU HIEU NANG

1. Thay the vong lap WHILE bang UNION ALL:
   - Thay vi goi usp_B30GeneralLedger_GetData nhieu lan, nen gop dieu kien
     BranchCode va goi mot lan.

2. Tao index tam thoi:
   - CREATE INDEX IX_CtTmpGeneralLedger_CustomerId0 ON #CtTmpGeneralLedger(CustomerId0)
   - CREATE INDEX IX_CtTmpGeneralLedger_Stt_RowId ON #CtTmpGeneralLedger(Stt, RowId)

UU TIEN THAP: CAI THIEN BAO TRI

1. Dua hardcoded values vao tham so:
   - @_Account_DT NVARCHAR(MAX) = '511'
   - @_CrspAccount_DT NVARCHAR(2000) = '521,3332,333301,33381'

2. Them chu thich cho tung khoi:
   - Mo ta ro muc dich cua moi khoi, dac biet la cac cong thuc tinh toan.

================================================================================
TONG HOP PHAT HIEN
================================================================================

| Van de              | Muc do | Nguyen nhan              | Tac dong            | Huong xu ly              |
|---------------------|--------|--------------------------|---------------------|--------------------------|
| JOIN trung ban ghi  | Cao    | Khong kiem tra duy nhat  | Tinh sai ProductGID | Them DISTINCT hoac TOP 1 |
| Tham so ngay NULL   | Cao    | Khong kiem tra NULL      | Loc sai pham vi ngay| Them kiem tra va gan gia tri mac dinh |
| Vong lap WHILE      | TB     | Duyet tung don vi        | Cham khi nhieu don vi| Dung UNION ALL hoac gop dieu kien |
| Dynamic SQL         | TB     | Xay dung ten bang dong   | Plan cache miss     | Viet cung hoac dung MERGE|
| Hardcoded values    | Thap   | Gia tri cung trong ma    | Kho cau hinh        | Dua vao tham so hoac bang cau hinh |

================================================================================
CAU HOI CAN XAC NHAN
================================================================================

1. Nghiep vu ProductGroupId: Khi mot dong so cai lien ket nhieu dong ban hang,
   nen lay ProductGroupId cua dong nao. (Dong dau tien, dong moi nhat, hay
   tong hop.)

2. Pham vi ngay ke hoach: Co can loc ke hoach chi trong pham vi @_DocDate1
   den @_DocDate2 khong, hay chi can >= @_DocDate1.

3. Lam tron so: Co can lam tron ca Actual lan Plan khong, hay chi Plan.

4. So luong don vi: Trung binh bao nhieu don vi co so can bao cao cung luc.
   (De danh gia muc do anh huong cua vong lap WHILE.)

5. Cau hinh hardcoded values: Co nen dua cac tai khoan '511', '521', '911'
   vao bang cau hinh khong.

================================================================================
SO DO LUONG DU LIEU
================================================================================

[Tham so dau vao]
       |
       v
[1. Khoi tao bien & xay dung dieu kien loc]
       |
       v
[2. Nap dinh nghia chi tieu bao cao -> #tblTmp1, #tblTmp1_Branch]
       |
       v
[3. Xu ly theo tung Don vi co so - Lay don vi, Cap nhat ItemNo/Formula, Noi vao #tblTmp1]
       |
       v
[4. Tao cot thang (#ColList)]
       |
       v
[5. Thu thap du lieu So cai (Actual) - Tao #CtTmpGeneralLedger, WHILE loop, Cap nhat MESGroupCode/Type/Thang]
       |
       v
[6. Thu thap du lieu Ke hoach (Plan) - Tao #FinPlan, Goi usp_FinPlanDetail_GetData, Noi vao #CtTmpGeneralLedger, Lam tron]
       |
       v
[7. Cap nhat thong tin danh muc - CustomerCode/Name, ProductLevelId/GroupId, Dynamic SQL tu B3x...]
       |
       v
[8. Pivot du lieu doanh thu - Tao #kq_DoanhThu_Thanhtien, Goi usp_pivot_KHTC, Cap nhat ProductCode/Desc/ParentId]
       |
       v
[9. Dung cay chi tieu - Nap tu #tblTmp1, Cap nhat ParentId_Tree/_GroupOrder]
       |
       v
[10. Tinh cong thuc & tra ve ket qua - Tinh ItemNo/Formula, Goi usp_sys_SumValue, Xoa dong = 0, SELECT IsPrint=1, Tra ve @_LAYOUT_XML]
       |
       v
[Ket qua dau ra: Bang ket qua + @_LAYOUT_XML + @_StrTime]

================================================================================
TAI LIEU THAM KHAO
================================================================================

- Cau truc bang: B10BusinessPlanPNDetail, B00CtTmp, B20Customer,
  B20ProductGroup, B20ProductClass, B00Branch
- Thu tuc he thong: usp_sys_CreateTable, usp_sys_Append,
  usp_sys_Update_Col_By_List_Cats, usp_sys_Update_GroupOrder,
  usp_sys_SumValue, usp_B30GeneralLedger_GetData, usp_FinPlanDetail_GetData,
  usp_GenerateReportHeader_ActualPlan, usp_pivot_KHTC
- Ham: ufn_B00BrConsolidation_GetChildTable, ufn_sys_StrExcuteTime

---
*Phan tich duoc tao boi AI Assistant - Bravo Studio*
*/

-- Tab nay chua phan tich chi tiet thu tuc usp_REP_Tinh_FinancePlan_1b.
-- De luu thanh file, ban sao noi dung trong khoi comment /* ... */
-- va dua vao file .md hoac .txt trong workspace cua ban.
SELECT 1 AS Status, N'Phan tich da duoc tao thanh cong. Sao noi dung comment de luu file.' AS Message;