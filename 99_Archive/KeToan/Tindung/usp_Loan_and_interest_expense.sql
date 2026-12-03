SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
/*
--Description:	
--báo cáo nợ vay, chi phí lãi vay
--Tinnt
--04-06-2026
*/
ALTER PROCEDURE [dbo].[usp_Loan_and_interest_expense] @_DocDate1 DATE = NULL, @_DocDate2 DATE = NULL --Thông tin CR-Hợp đồng tín dụng
    , @_DocType_CR NVARCHAR(16) = '0', @_Account VARCHAR(MAX) = '341,241', @_Account635 VARCHAR(MAX) = '6351', @_CustomerId VARCHAR(512) = '', @_BizDocId_LC VARCHAR(512) = '', @_nUserId INT = 0, @_LangId INT = 1, @_BranchCode VARCHAR(3) = '', @_CurrencyCode0 CHAR(3) = 'VND', @_DocCode NVARCHAR(24) = NULL, @_LAYOUT_XML NVARCHAR(MAX) = NULL OUTPUT, @_BranchReportId INT = NULL, @_AccountLevel INT = 1
AS
BEGIN
    SET NOCOUNT ON

    -- Tự động lấy thông tin theo AppName khi thực hiện trong chương trình, không theo tham số truyền vào
    SET @_nUserId = dbo.ufn_sys_GetValueFromAppName('UserId', @_nUserId)
    SET @_BranchCode = dbo.ufn_sys_GetValueFromAppName('BranchCode', @_BranchCode)
    DECLARE @_Key1 NVARCHAR(MAX) = N'NOT ((CrspAccount LIKE ''911%''))', @_Key2 NVARCHAR(MAX) = N'', @_Key NVARCHAR(MAX) = N'', @_KeyCd NVARCHAR(MAX) = N'', @_Key_Interest NVARCHAR(MAX) = N''
    DECLARE @_Time1 DATETIME = GETDATE(), @_nl CHAR(1) = CHAR(13)
    DECLARE @_DebugStepTime DATETIME = GETDATE(), @_Step NVARCHAR(2000), @_DebugMsg NVARCHAR(256) = N''
    DECLARE @_MoneyType AS NUMERIC(18, 2) = 0, @_TINYINTType TINYINT = 0, @_INTType INT = 0, @_DateType DATE = NULL, @_CodeType VARCHAR(24) = '', @_NameType NVARCHAR(256) = N''

    DECLARE @_ProgUsedFirstDay DATE

    SELECT TOP 1 @_ProgUsedFirstDay = FirstUsingDate
    FROM dbo.B00FiscalYear
    WHERE BranchCode = @_BranchCode AND IsActive = 1
    ORDER BY FirstUsingDate ASC

    IF ISNULL(@_Account, '') <> ''
    BEGIN
        SET @_Key = @_Key + N' AND ((Account LIKE N''' + REPLACE(@_Account, N',', '%'') OR (Account LIKE N' + NCHAR(39)) + N'%''))'
        SELECT @_Key2 = @_Key,
            @_KeyCd = @_Key
    END
    IF @_Account635 <> N''
    BEGIN
        SET @_Key_Interest = @_Key_Interest + N' AND Account LIKE ''' + RTRIM(@_Account635) + N'%'''
    END
    SET @_KeyCd = N' AND (BizDocId <> '''') '
    IF ISNULL(@_DocCode, '') <> ''
    BEGIN
        SET @_Key = @_Key + N' AND DocCode =''' + RTRIM(@_DocCode) + N''''
    END
    IF @_BizDocId_LC <> ''
    BEGIN
        SET @_Key = @_Key + N' AND ((BizDocId  = N''' + REPLACE(@_BizDocId_LC, N',', ''') OR (BizDocId = N' + NCHAR(39)) + N'''))'
        SET @_Key2 = @_Key2 + N' AND ((BizDocId_LC = N''' + REPLACE(@_BizDocId_LC, ',', ''') OR (BizDocId_LC  = N' + NCHAR(39)) + N'''))'
        SET @_KeyCd = @_KeyCd + N' AND ((BizDocId  = N''' + REPLACE(@_BizDocId_LC, ',', ''') OR (BizDocId = N' + NCHAR(39)) + N'''))'
        SET @_Key_Interest = @_Key_Interest + N' AND ((BizDocId_LC  = N''' + REPLACE(@_BizDocId_LC, ',', ''') OR (BizDocId_LC = N' + NCHAR(39)) + N'''))'
    END
    ELSE
    BEGIN
        SELECT @_Key2 = @_Key2 + N' AND BizDocId_LC IN (SELECT BizDocId_LC FROM #BizDoc1507 ) AND (BizDocId_LC <> '''') '
    END
    IF @_CustomerId <> ''
    BEGIN
        EXECUTE dbo.usp_sys_GenKey @_Code = @_CustomerId, @_ColGen = 'CustomerId', @_ColName = 'Id', @_TableName = 'B20Customer', @_AndOrKey = 'AND', @_Key = @_Key OUTPUT
        EXECUTE dbo.usp_sys_GenKey @_Code = @_CustomerId, @_ColGen = 'CustomerId', @_ColName = 'Id', @_TableName = 'B20Customer', @_AndOrKey = 'AND', @_Key = @_KeyCd OUTPUT
    END
    IF ISNULL(@_DocType_CR, '') <> ''
    BEGIN
        SET @_Key = @_Key + N' AND DocType_CR =''' + RTRIM(@_DocType_CR) + N''''
    END
    IF @_Key <> N''
        SET @_Key = SUBSTRING(@_Key, 6, LEN(@_Key) - 5)
    IF @_Key2 <> N''
        SET @_Key2 = SUBSTRING(@_Key2, 6, LEN(@_Key2) - 5)
    IF @_Key_Interest <> N''
        SET @_Key_Interest = SUBSTRING(@_Key_Interest, 6, LEN(@_Key_Interest) - 5)
    SELECT @_Step = N' Start: Khởi tạo dữ liệu cơ bản & GenKey xong.'
    EXEC dbo.usp_sys_CheckDebugTime @_StepName = @_Step, @_DebugStepTime = @_DebugStepTime OUTPUT
    IF OBJECT_ID('tempdb..#ColList') IS NOT NULL
        DROP TABLE #ColList
    CREATE TABLE #ColList (Tt INT --TT = 0 Total, TT <> 0 Amount Thang
        , M_DocDate1 INT, M_DocDate2 INT, Y_DocDate INT, ColName NVARCHAR(128), UserData0 NVARCHAR(128), Row_0_VN NVARCHAR(256), Row_0_EN NVARCHAR(256), UserData1 NVARCHAR(128), Row_1_VN NVARCHAR(256), Row_1_EN NVARCHAR(256), _TextAlign NVARCHAR(24) DEFAULT '', _Width NVARCHAR(24) DEFAULT '', _Format NVARCHAR(24) DEFAULT '', _ForeColor NVARCHAR(24) DEFAULT '', _BackColor NVARCHAR(24) DEFAULT '', Type INT -- 0: Actual, 1: Plan 
        )
    INSERT INTO #ColList EXEC dbo.usp_GenerateReportHeader_Actual @_DocDate1 = @_ProgUsedFirstDay, @_DocDate2 = @_DocDate2
    -- ========================================================
    -- 1. thu thập dữ liệu Khế ước vay  (#BizDoc1507)
    -- ========================================================
    DROP TABLE IF EXISTS #BizDoc1507
    SELECT TOP (0) CtTmp.BranchCode,
        CAST('' AS NVARCHAR(256)) AS BranchName --CR
        ,
        CtTmp.BizDocId AS BizDocId_CR,
        CtTmp.AmountPayment AS AmountPayment_CR,
        CtTmp.DocNo AS DocNo_CR,
        @_DocType_CR AS DocType_CR,
        LoanDrawdownMethodCode,
        CtTmp.Description AS DocType_CR_Info,
        @_INTType AS Id_CR,
        @_INTType AS ProjectId,
        @_CodeType AS ProjectCode,
        @_NameType AS ProjectName,
        CtTmp.OProperty,
        @_NameType AS OProperty_Info --LC
        ,
        @_INTType AS Id,
        CtTmp.BizDocId,
        CAST(0 AS INT) AS IsDebt,
        CtTmp.DocCode,
        CtTmp.DocNo,
        CtTmp.DocDate,
        CtTmp.DocDate AS DateDue,
        CAST(0 AS INT) AS DueDate,
        CtTmp.Description,
        CtTmp.CustomerId,
        CAST('' AS NVARCHAR(32)) AS CustomerCode,
        CAST('' AS NVARCHAR(192)) AS CustomerName,
        CtTmp.AmountPayment AS LoanOriginalAmount --Detail
        ,
        CtTmp.Account,
        CAST('' AS NVARCHAR(256)) AS AccountName --VND
        ,
        CAST('' AS NVARCHAR(24)) AS LoanAccountNo --VND
        ,
        CAST(0 AS NUMERIC(18, 2)) AS DebitBiz1,
        CAST(0 AS NUMERIC(18, 2)) AS CreditBiz1,
        CtTmp.AmountPayment AS DebitAmount,
        CtTmp.AmountPayment AS CreditAmount,
        CAST(0 AS NUMERIC(18, 2)) AS DebitBiz2,
        CAST(0 AS NUMERIC(18, 2)) AS CreditBiz2 --Original
        ,
        CAST(0 AS NUMERIC(18, 2)) AS OriginalDebitBiz1,
        CAST(0 AS NUMERIC(18, 2)) AS OriginalCreditBiz1,
        CtTmp.AmountPayment AS OriginalDebitAmount,
        CtTmp.AmountPayment AS OriginalCreditAmount,
        CAST(0 AS NUMERIC(18, 2)) AS OriginalDebitBiz2,
        CAST(0 AS NUMERIC(18, 2)) AS OriginalCreditBiz2 --Chi tiết Lãi suất
        ,
        CAST(0 AS NUMERIC(15, 10)) AS InterestRate,
        CAST(0 AS NUMERIC(15, 10)) AS InterestRate_ByDate --Ngày trả nợ
        ,
        @_DateType AS RepaymentDate --Trả lãi trong kỳ
        ,
        CtTmp.AmountPayment AS Interest_Payment --Tiền lãi trong kỳ
        ,
        CtTmp.AmountPayment AS InterestDuringThePeriod
    INTO #BizDoc1507
    FROM dbo.B30BizDoc AS CtTmp
    EXECUTE dbo.usp_sys_DefaultTable @_Table = '#BizDoc1507'
    EXECUTE dbo.usp_BizDoc_GetData @_DocDate1 = @_ProgUsedFirstDay, @_DocDate2 = @_DocDate2, @_Key = @_Key, @_CtTmp = N'#BizDoc1507', @_nUserId = @_nUserId, @_LangId = @_LangId, @_BizDocName = 'dbo.vB30BizDoc_GetData_LC', @_BranchCode = @_BranchCode, @_PrintExec = 0, @_BranchReportId = @_BranchReportId;

    UPDATE BD
    SET BD.BranchName = br.BranchName
    FROM #BizDoc1507 AS BD
        INNER JOIN dbo.B00Branch AS br ON BD.BranchCode = br.BranchCode
    SELECT @_Step = N' Bước 1: Lấy xong dữ liệu Khế ước vay(#BizDoc1507).'
    EXEC dbo.usp_sys_CheckDebugTime @_StepName = @_Step, @_DebugStepTime = @_DebugStepTime OUTPUT
    -- ========================================================
    -- 1.1. thu thập dữ liệu Hợp đồng tín dụng  (#BizDoc1507CR)
    -- ========================================================
    DROP TABLE IF EXISTS #BizDoc1507CR
    SELECT TOP (0) ctt.BranchCode,
        ctt.BizDocId,
        @_INTType AS Id,
        @_INTType AS ProjectId,
        ctt.DocNo,
        ctt.LoanDrawdownMethodCode,
        ctt.OProperty,
        ctt.DocCode,
        ctt.DocDate,
        ctt.DocDate AS DateDue,
        ctt.AmountPayment AS AmountPayment,
        CAST(NULL AS INT) AS DueDate
    INTO #BizDoc1507CR
    FROM dbo.B30BizDoc AS ctt
    SELECT @_Key = N'   EXISTS (SELECT * FROM #BizDoc1507 B WHERE B.BizDocId_CR = sc.BizDocId	) '
    EXECUTE dbo.usp_BizDoc_GetData @_Key = @_Key, @_CtTmp = N'#BizDoc1507CR', @_nUserId = @_nUserId, @_LangId = @_LangId, @_BranchCode = @_BranchCode, @_PrintExec = 0, @_UsingDateKey = 0, @_BizDocName = 'dbo.B30BizDoc', @_BranchReportId = @_BranchReportId
    UPDATE biz
    SET biz.DocNo_CR = bdc.DocNo, biz.Id_CR = bdc.Id, biz.LoanDrawdownMethodCode = bdc.LoanDrawdownMethodCode, biz.OProperty = bdc.OProperty, biz.OProperty_Info = IIF(ISNULL(PAYMENTLC.Code, '') <> '' AND ISNULL(PAYMENTLC.Name, '') <> '', CONCAT(PAYMENTLC.Code, ' : ', PAYMENTLC.Name), ''), biz.ProjectId = bdc.ProjectId, biz.AmountPayment_CR = bdc.AmountPayment, biz.DateDue = DATEADD(DAY, bdc.DueDate, bdc.DocDate), biz.DocType_CR_Info = IIF(ISNULL(cl.Code, '') <> '' AND ISNULL(cl.Name, '') <> '', CONCAT(cl.Code, ' : ', cl.Name), '')
    FROM #BizDoc1507 AS biz
        INNER JOIN #BizDoc1507CR AS bdc ON biz.BizDocId_CR = bdc.BizDocId
        LEFT JOIN B10THACOID_Data.dbo.B20Class AS cl ON biz.DocType_CR = cl.Code AND cl.ParentCode = 'TYPELC'
        LEFT JOIN B10THACOID_Data.dbo.B20Class AS PAYMENTLC ON bdc.OProperty = PAYMENTLC.Code AND PAYMENTLC.ParentCode = 'PAYMENTLC';
    EXEC dbo.usp_sys_Update_Col_By_List_Cats @_CtTmp = '#BizDoc1507', @_List_Cats = 'Project', @_PrintExec = 0
    EXEC dbo.usp_sys_Update_Col_By_List_Cats @_CtTmp = '#BizDoc1507', @_List_Cats = 'Customer', @_PrintExec = 0
    SELECT @_Step = N' Bước 1.1: Lấy xong dữ liệu  Hợp đồng tín dụng  (#BizDoc1507CR)'
    EXEC dbo.usp_sys_CheckDebugTime @_StepName = @_Step, @_DebugStepTime = @_DebugStepTime OUTPUT
    -- ========================================================
    -- 1.2. thu thập dữ liệu chi tiết lãi suất  (#BizDoc1507InterestRate)
    -- ========================================================
    DROP TABLE IF EXISTS #BizDoc1507InterestRate
    SELECT TOP (0) BizDocId,
        EffectiveDate,
        InterestRate
    INTO #BizDoc1507InterestRate
    FROM dbo.B30BizDocInterestRate
    SELECT @_Key = N'   EXISTS (SELECT * FROM #BizDoc1507 B WHERE B.BizDocId  = sc.BizDocId	) '
    EXECUTE dbo.usp_BizDoc_GetData @_Key = @_Key, @_CtTmp = N'#BizDoc1507InterestRate', @_nUserId = @_nUserId, @_LangId = @_LangId, @_BizDocName = 'dbo.vB30BizDocInterestRate_GetData', @_BranchCode = @_BranchCode, @_PrintExec = 0, @_UsingDateKey = 0, @_BranchReportId = @_BranchReportId;
    UPDATE bd
    SET bd.InterestRate = bdir.InterestRate
    FROM #BizDoc1507 AS bd
        OUTER APPLY(SELECT TOP (1) * FROM #BizDoc1507InterestRate AS bdir WHERE bdir.BizDocId = bd.BizDocId ORDER BY EffectiveDate DESC) AS bdir
    -- ========================================================
    -- 1.3. thu thập dữ liệu chi tiết tài khoản của Khế ước  (#BizDoc1507SubAccount)
    -- ========================================================
    DROP TABLE IF EXISTS #BizDoc1507SubAccount
    SELECT TOP (0) BizDocId,
        EffectiveDate,
        Account
    INTO #BizDoc1507SubAccount
    FROM dbo.B30BizDocSubAccount
    SELECT @_Key = N'   EXISTS (SELECT * FROM #BizDoc1507 B WHERE B.BizDocId  = sc.BizDocId	) '
    EXECUTE dbo.usp_BizDoc_GetData @_Key = @_Key, @_CtTmp = N'#BizDoc1507SubAccount', @_nUserId = @_nUserId, @_LangId = @_LangId, @_BizDocName = 'dbo.vB30BizDocSubAccount', @_BranchCode = @_BranchCode, @_PrintExec = 0, @_UsingDateKey = 0
    UPDATE bd
    SET bd.Account = IIF(@_AccountLevel = 1, LEFT(bdir.Account, 3), bdir.Account)
    FROM #BizDoc1507 AS bd
        OUTER APPLY(SELECT TOP (1) * FROM #BizDoc1507SubAccount AS bdir WHERE bdir.BizDocId = bd.BizDocId ORDER BY EffectiveDate DESC) AS bdir
    -- ========================================================
    -- 2. thu thập dữ liệu Đầu kỳ Công nợ theo Khế ước vay #OpenBiz
    -- ========================================================
    DROP TABLE IF EXISTS #OpenBiz
    SELECT TOP (0) Account,
        CustomerId,
        CustomerId0,
        BizDocId,
        DocCode,
        BizDocId AS BizDocId_LC,
        BizDocId AS BizDocId_CR,
        BizDocId AS BizDocId_C1,
        BizDocId AS BizDocId_C2,
        BizDocId AS BizDocId_DA,
        BranchCode,
        Amount AS DebitBiz1,
        Amount AS CreditBiz1,
        OriginalAmount AS OriginalDebitBiz1,
        OriginalAmount AS OriginalCreditBiz1,
        Stt,
        RowId,
        ProductId,
        ProductCatgId
    INTO #OpenBiz
    FROM dbo.B00CtTmp
    EXECUTE dbo.usp_sys_DefaultTable @_Table = '#OpenBiz'
    EXECUTE dbo.usp_B30OpenBizDoc_GetData @_DocDate0 = @_ProgUsedFirstDay, @_Key = @_KeyCd, @_Key2 = @_Key2, @_CtTmp = N'#OpenBiz', @_nUserId = @_nUserId, @_LangId = @_LangId, @_BranchCode = @_BranchCode, @_CurrencyCode0 = @_CurrencyCode0, @_BranchReportId = @_BranchReportId, @_PrintExec = 0;
    SELECT @_Step = N' Bước 2: Lấy xong dữ liệu Đầu kỳ Công nợ theo Khế ước vay (#OpenBiz)'
    EXEC dbo.usp_sys_CheckDebugTime @_StepName = @_Step, @_DebugStepTime = @_DebugStepTime OUTPUT
    -- ========================================================
    -- 3. thu thập dữ liệu Phát sinh Công nợ theo Khế ước vay #K_CtTmp
    -- ========================================================
    DROP TABLE IF EXISTS #K_CtTmp1507
    SELECT TOP (0) bct.Account,
        bct.CrspAccount,
        bct.DebitAccount,
        bct.CreditAccount,
        bct.CustomerId,
        CAST(NULL AS INT) AS CustomerId0,
        bct.BranchCode,
        bct.DocCode,
        bct.DocDate,
        bct.DocNo,
        bct.BizDocId,
        bct.BizDocId AS BizDocId_LC,
        bct.BizDocId AS BizDocId_C1,
        bct.BizDocId_C2,
        bct.BizDocId AS BizDocId_DA --VND
        ,
        CAST(0 AS NUMERIC(18, 2)) AS DebitBiz1,
        CAST(0 AS NUMERIC(18, 2)) AS CreditBiz1,
        CAST(0 AS NUMERIC(18, 2)) AS DebitAmount,
        CAST(0 AS NUMERIC(18, 2)) AS CreditAmount,
        CAST(0 AS NUMERIC(18, 2)) AS DebitBiz2,
        CAST(0 AS NUMERIC(18, 2)) AS CreditBiz2 --Original
        ,
        CAST(0 AS NUMERIC(18, 2)) AS OriginalDebitBiz1,
        CAST(0 AS NUMERIC(18, 2)) AS OriginalCreditBiz1,
        CAST(0 AS NUMERIC(18, 2)) AS OriginalDebitAmount,
        CAST(0 AS NUMERIC(18, 2)) AS OriginalCreditAmount,
        CAST(0 AS NUMERIC(18, 2)) AS OriginalDebitBiz2,
        CAST(0 AS NUMERIC(18, 2)) AS OriginalCreditBiz2,
        CAST('' AS NVARCHAR(24)) AS M_DocDate,
        CAST('' AS NVARCHAR(24)) AS Thang,
        CAST('' AS NVARCHAR(24)) AS Y_DocDate,
        bct.Amount AS No_Co,
        bct.Amount AS Co_No
    INTO #K_CtTmp1507
    FROM dbo.B00CtTmp AS bct
    EXECUTE dbo.usp_sys_DefaultTable @_Table = '#K_CtTmp1507'

    EXECUTE dbo.usp_B30GeneralLedger_GetData @_DocDate1 = @_ProgUsedFirstDay, @_DocDate2 = @_DocDate2, @_Key1 = '', @_Key2 = @_Key2, @_CtTmp = '#K_CtTmp1507', @_nUserId = @_nUserId, @_LangId = @_LangId, @_BranchCode = @_BranchCode, @_CurrencyCode0 = @_CurrencyCode0, @_BranchReportId = @_BranchReportId, @_PrintExec = 0

    IF @_AccountLevel = 1
        UPDATE #K_CtTmp1507
        SET Account = LEFT(Account, 3)

    SELECT @_Step = N' Bước 3: Lấy xong dữ liệu dữ liệu Phát sinh Công nợ theo Khế ước vay #K_CtTmp1507'
    EXEC dbo.usp_sys_CheckDebugTime @_StepName = @_Step, @_DebugStepTime = @_DebugStepTime OUTPUT

    DELETE #K_CtTmp1507
    WHERE ABS(DebitAmount) + ABS(CreditAmount) = 0

    UPDATE k
    SET k.M_DocDate = MONTH(k.DocDate), k.Y_DocDate = YEAR(k.DocDate), k.No_Co = k.DebitAmount - k.CreditAmount, k.Co_No = k.CreditAmount - k.DebitAmount, k.Account = LEFT(k.Account, 3)
    FROM #K_CtTmp1507 AS k
    UPDATE ge
    SET ge.Thang = cl.ColName
    FROM #K_CtTmp1507 AS ge
        INNER JOIN #ColList AS cl ON ge.M_DocDate = cl.Tt
    -- ========================================================
    -- 6.1. thu thập dữ liệu Dư nợ tại tửng tháng theo Khế ước vay  (#ClosingBalance), lấy pivot từ bảng (#K_CtTmp1507)
    -- ========================================================
    DECLARE @_BrowField NVARCHAR(MAX) = N'', @_query_ColList NVARCHAR(MAX) = N' SELECT  ColName FROM #ColList  ', @_on_cols_ColList NVARCHAR(MAX) = N'ColName', @_ColName_Total NVARCHAR(128) = N'', @_query NVARCHAR(MAX) = N'', @_on_rows VARCHAR(256), @_bang VARCHAR(256), @_agg_col VARCHAR(256)
    SELECT @_ColName_Total = (SELECT TOP (1) ColName FROM #ColList WHERE Tt = 0 ORDER BY Tt ASC)
    DECLARE @_Account_ClosingBalance VARCHAR(MAX) = '341'

    DECLARE @_AlterCols NVARCHAR(MAX) = N'';
    DECLARE @_Key_ClosingBalance NVARCHAR(MAX) = N' ((Account LIKE N''' + REPLACE(@_Account_ClosingBalance, N',', N'%'' OR Account LIKE N''') + N'%'')) '
    SELECT @_query = N'SELECT * FROM #K_CtTmp1507 WHERE ISNULL(BizDocId_LC,'''') <> '''' AND  ' + @_Key_ClosingBalance + N' ',
        @_on_rows = 'BranchCode,Account,BizDocId_LC',
        @_agg_col = 'DebitAmount',
        @_bang = '#ClosingBalance'

    DROP TABLE IF EXISTS #ClosingBalance
    SELECT TOP (0) k.BranchCode,
        k.BizDocId,
        k.Account
    INTO #ClosingBalance
    FROM #K_CtTmp1507 AS k

    INSERT INTO #ClosingBalance (BranchCode, BizDocId, Account)
    SELECT DISTINCT k.BranchCode,
        k.BizDocId AS BizDocId,
        k.Account
    FROM #BizDoc1507 AS k

    SELECT @_AlterCols = STRING_AGG(CONCAT(QUOTENAME('ClosingBalance_' + ColName) + ' NUMERIC(18,2) DEFAULT 0', @_nl), ' , ')
    FROM #ColList;

    DECLARE @_SqlAlter NVARCHAR(MAX) = N'ALTER TABLE #ClosingBalance ADD ' + @_AlterCols + N';';

    EXEC sys.sp_executesql @_SqlAlter;

    ALTER TABLE #ColList ADD _Scan INT DEFAULT 0

    UPDATE #ColList
    SET _Scan = 0

    DECLARE @_DocDate1_Scan DATE
    DECLARE @_DocDate2_Scan DATE, @_TT INT, @_ClosingBalance_Name NVARCHAR(256)

    DECLARE @_Lst_BizDocId_LC NVARCHAR(MAX)

    SELECT @_Lst_BizDocId_LC = STRING_AGG(CAST(CONCAT(BizDocId, N' - ') AS NVARCHAR(MAX)), N', ')
    FROM #ClosingBalance

    WHILE EXISTS (SELECT * FROM #ColList WHERE _Scan = 0 AND Tt <> 0)
    BEGIN

        SELECT TOP 1 @_TT = Tt,
            @_DocDate1_Scan = DATEFROMPARTS(Y_DocDate, M_DocDate1, 1),
            @_ClosingBalance_Name = N'ClosingBalance_' + ColName
        FROM #ColList
        WHERE _Scan = 0 AND Tt <> 0

        SELECT @_DocDate2_Scan = EOMONTH(@_DocDate1_Scan)

        EXEC dbo.usp_Kth_STHCN @_DocDate1 = @_DocDate1_Scan, @_DocDate2 = @_DocDate2_Scan, @_Account = @_Account, @_BizDocId_LC = @_Lst_BizDocId_LC, @_LCType = DEFAULT, @_nUserId = @_nUserId, @_LangId = @_LangId, @_BranchCode = @_BranchCode, @_CurrencyCode0 = 'VND', @_DocCode = 'LC', @_AccountLevel = 1, @_tblTmp = '#ClosingBalance', @_ClosingBalance_Name = @_ClosingBalance_Name

        UPDATE #ColList
        SET _Scan = 1
        WHERE Tt = @_TT AND Tt <> 0
    END

    BEGIN

        SELECT @_ClosingBalance_Name = N'ClosingBalance_' + ColName
        FROM #ColList
        WHERE _Scan = 0 AND Tt = 0

        EXEC dbo.usp_Kth_STHCN @_DocDate1 = @_DocDate1, @_DocDate2 = @_DocDate2, @_Account = @_Account
            --,@_CustomerId = @_CustomerId
            , @_BizDocId_LC = @_Lst_BizDocId_LC, @_LCType = DEFAULT, @_nUserId = @_nUserId, @_LangId = @_LangId, @_BranchCode = @_BranchCode, @_CurrencyCode0 = 'VND', @_DocCode = 'LC', @_AccountLevel = 1, @_tblTmp = '#ClosingBalance', @_ClosingBalance_Name = @_ClosingBalance_Name
    END

    SELECT @_Step = N' Bước 6.1: Xong bước Xử lý Dư nợ tại từng tháng theo Khế ước vay  (#ClosingBalance) '
    EXEC dbo.usp_sys_CheckDebugTime @_StepName = @_Step, @_DebugStepTime = @_DebugStepTime OUTPUT

    -- ========================================================
    -- 6.2. thu thập dữ liệu Chi phí lãi vay vốn hóa theo Khế ước vay  (#KQ_VHCPLV), lấy pivot từ bảng (#K_CtTmp1507)
    -- ========================================================
    --DECLARE @_BrowField NVARCHAR(MAX) = N'', @_query_ColList NVARCHAR(MAX) = N' SELECT  ColName FROM #ColList  ', @_on_cols_ColList NVARCHAR(MAX) = N'ColName', @_ColName_Total NVARCHAR(128) = N'', @_query NVARCHAR(MAX) = N'', @_on_rows VARCHAR(256), @_bang VARCHAR(256), @_agg_col VARCHAR(256)
    --SELECT  @_ColName_Total = ( SELECT  TOP ( 1 )   ColName FROM    #ColList WHERE Tt = 0 ORDER BY Tt ASC )
    DECLARE @_CapexAccount_CPLVVH VARCHAR(MAX) = '241', @_ExcludeCrspCapexAccount_CPLVVH VARCHAR(MAX) = '334,338,635'

    DECLARE @_Key_CPLVVH NVARCHAR(MAX) = N' ((Account LIKE N''' + REPLACE(@_CapexAccount_CPLVVH, N',', N'%'' OR Account LIKE N''') + N'%'') 
        AND (CrspAccount NOT  LIKE ''' + REPLACE(@_ExcludeCrspCapexAccount_CPLVVH, ',', '%'' AND CrspAccount NOT  LIKE ''') + N'%'')) AND No_Co <> 0';
    SELECT @_query = N'SELECT * FROM #K_CtTmp1507 WHERE ISNULL(BizDocId_LC,'''') <> '''' AND ' + @_Key_CPLVVH + N' ',
        @_on_rows = 'BranchCode,Account,BizDocId_LC',
        @_agg_col = 'No_Co',
        @_bang = '#KQ_VHCPLV'
    DROP TABLE IF EXISTS #KQ_VHCPLV
    SELECT TOP (0) k.BranchCode,
        k.BizDocId_LC,
        k.Account
    INTO #KQ_VHCPLV
    FROM #K_CtTmp1507 AS k
    EXEC dbo.usp_pivot_KHTC @query_ColList = @_query_ColList, @on_cols_ColList = @_on_cols_ColList, @_ColName_Total = @_ColName_Total, @query = @_query, @on_rows = @_on_rows, @on_cols = 'Thang', @agg_func = 'SUM', @agg_col = @_agg_col, @bang = @_bang, @brow_str = @_BrowField, @_PrintExec = 0
    SELECT @_Step = N' Bước 6.2: Xong bước thu thập dữ liệu Chi phí lãi vay vốn hóa theo Khế ước vay Khế ước vay  (#KQ_VHCPLV) '
    EXEC dbo.usp_sys_CheckDebugTime @_StepName = @_Step, @_DebugStepTime = @_DebugStepTime OUTPUT

    DECLARE @_CapexAccount_VHCPLVKhac VARCHAR(MAX) = '241', @_CrspCapexAccount_VHCPLVKhac VARCHAR(MAX) = '635'
    --,@_ExcludeCrspCapexAccount_VHCPLVKhac VARCHAR(MAX) = '635'

    SELECT @_Key_CPLVVH = N' ((Account LIKE N''' + REPLACE(@_CapexAccount_VHCPLVKhac, N',', N'%'' OR Account LIKE N''') + N'%'') 
        AND (CrspAccount NOT  LIKE ''' + REPLACE(@_CrspCapexAccount_VHCPLVKhac, ',', '%'' AND CrspAccount  LIKE ''') + N'%'')) AND No_Co <> 0';
    SELECT @_query = N'SELECT * FROM #K_CtTmp1507 WHERE   ' + @_Key_CPLVVH + N' ',
        @_on_rows = 'BranchCode,Account,BizDocId_LC',
        @_agg_col = 'No_Co',
        @_bang = '#KQ_VHCPLVKhac'
    DROP TABLE IF EXISTS #KQ_VHCPLVKhac

    SELECT TOP (0) k.BranchCode,
        k.BizDocId_LC,
        k.Account
    INTO #KQ_VHCPLVKhac
    FROM #K_CtTmp1507 AS k
    EXEC dbo.usp_pivot_KHTC @query_ColList = @_query_ColList, @on_cols_ColList = @_on_cols_ColList, @_ColName_Total = @_ColName_Total, @query = @_query, @on_rows = @_on_rows, @on_cols = 'Thang', @agg_func = 'SUM', @agg_col = @_agg_col, @bang = @_bang, @brow_str = @_BrowField, @_PrintExec = 0
    SELECT @_Step = N' Bước 6.2: Xong bước thu thập dữ liệu Chi phí lãi vay vốn hóa theo Khế ước vay Khế ước vay  (#KQ_VHCPLVKhac) '
    EXEC dbo.usp_sys_CheckDebugTime @_StepName = @_Step, @_DebugStepTime = @_DebugStepTime OUTPUT

    -- ========================================================
    -- 7. Xử lý tính toán Trả lãi trong kỳ
    -- ========================================================
    DROP TABLE IF EXISTS #K_Interest
    SELECT TOP (0) CAST(NULL AS INT) AS Id,
        BranchCode,
        DocDate,
        DocNo,
        DocCode,
        DocGroup,
        Stt,
        Account,
        CrspAccount,
        CustomerId,
        CustomerId0,
        BizDocId AS BizDocId_LC,
        DebitAmount,
        CreditAmount,
        Amount AS No_Co,
        Amount AS Co_No --
        ,
        CAST('' AS NVARCHAR(24)) AS M_DocDate,
        CAST('' AS NVARCHAR(24)) AS Thang,
        CAST('' AS NVARCHAR(24)) AS Y_DocDate
    INTO #K_Interest
    FROM dbo.B00CtTmp
    EXECUTE dbo.usp_sys_DefaultTable @_Table = '#K_Interest'
    EXECUTE dbo.usp_B30GeneralLedger_GetData @_DocDate1 = @_ProgUsedFirstDay, @_DocDate2 = @_DocDate2, @_Key1 = @_Key1, @_Key2 = @_Key_Interest, @_CtTmp = '#K_Interest', @_nUserId = @_nUserId, @_LangId = @_LangId, @_BranchCode = @_BranchCode, @_CurrencyCode0 = @_CurrencyCode0, @_GroupByCols = 'DocDate, DocGroup, DocCode, DocNo, Id, Stt, Account, CustomerId0, CrspAccount,BizDocId_LC', @_BranchReportId = @_BranchReportId, @_NotSumCols = 'ExchangeRate', @_PrintExec = 0;
    UPDATE k
    SET k.M_DocDate = MONTH(k.DocDate), k.Y_DocDate = YEAR(k.DocDate), k.No_Co = k.DebitAmount - k.CreditAmount
    FROM #K_Interest AS k
    UPDATE ge
    SET ge.Thang = cl.ColName
    FROM #K_Interest AS ge
        INNER JOIN #ColList AS cl ON ge.M_DocDate = cl.Tt

    IF @_AccountLevel = 1
        UPDATE #K_Interest
        SET Account = LEFT(Account, 3)

    SELECT @_Step = N' Bước 7: Xử lý tính toán số Trả lãi trong kỳ '
    EXEC dbo.usp_sys_CheckDebugTime @_StepName = @_Step, @_DebugStepTime = @_DebugStepTime OUTPUT
    -- ========================================================
    -- 7.1. Xử lý bảng  Hạch toán chi phí (#ClosingInterestBalance)
    /*Bảng 6351 Chi phí Lãi vay theo từng Khế ước vay*/
    -- ========================================================
    SELECT @_query = N'SELECT * FROM #K_Interest',
        @_on_rows = 'BranchCode,BizDocId_LC',
        @_agg_col = 'No_Co',
        @_bang = '#ClosingInterestBalance'
    DROP TABLE IF EXISTS #ClosingInterestBalance
    SELECT TOP (0) k.BranchCode,
        k.BizDocId_LC
    INTO #ClosingInterestBalance
    FROM #K_Interest AS k
    EXEC dbo.usp_pivot_KHTC @query_ColList = @_query_ColList, @on_cols_ColList = @_on_cols_ColList, @_ColName_Total = @_ColName_Total, @query = @_query, @on_rows = @_on_rows, @on_cols = 'Thang', @agg_func = 'SUM', @agg_col = @_agg_col, @bang = @_bang, @brow_str = @_BrowField
    SELECT @_Step = N' Bước 7.1: Xong bước Xử lý bảng  Hạch toán chi phí (#ClosingInterestBalance)'
    EXEC dbo.usp_sys_CheckDebugTime @_StepName = @_Step, @_DebugStepTime = @_DebugStepTime OUTPUT

    -- ========================================================
    -- 8. Xử lý update cho bảng #BizDoc1507
    -- ========================================================
    DECLARE @_SetCols NVARCHAR(MAX), @_SumCols NVARCHAR(MAX)
    SELECT @_SetCols = STRING_AGG(QUOTENAME(ColName) + ' = ISNULL(Agg.' + QUOTENAME(ColName) + ', 0)', ', ')
    FROM #ColList;
    SELECT @_SumCols = STRING_AGG('SUM(ad.' + QUOTENAME(ColName) + ') AS ' + QUOTENAME(ColName), ', ')
    FROM #ColList;

    DECLARE @_SqlUpdateAgg NVARCHAR(MAX)
    DECLARE @_SqlSetStr NVARCHAR(MAX) = N''
    --(Col13) thêm cột Dư nợ từng tháng 
    SELECT @_AlterCols = STRING_AGG(CONCAT(QUOTENAME('ClosingBalance_' + ColName) + ' NUMERIC(18,2) DEFAULT 0', @_nl), ' , ')
    FROM #ColList;
    SELECT @_SqlAlter = N'ALTER TABLE #BizDoc1507 ADD ' + @_AlterCols + N';';
    EXEC sys.sp_executesql @_SqlAlter;
    --Cập nhật các cột Dư nợ tại từng tháng

    SELECT @_SqlSetStr = STRING_AGG(QUOTENAME('ClosingBalance_' + ColName) + ' = ISNULL(b.' + QUOTENAME('' + 'ClosingBalance_' + ColName) + ', 0)', ', ')
    FROM #ColList

    SELECT @_SqlUpdateAgg = N' 
        UPDATE a
        SET ' + @_SqlSetStr + N'
        FROM #BizDoc1507 a
        INNER JOIN #ClosingBalance b ON a.BranchCode = b.BranchCode AND   a.BizDocId = b.BizDocId'

    EXEC sys.sp_executesql @_SqlUpdateAgg

    --(Col15) thêm cột (Interest) chi phí lãi vay
    SELECT @_AlterCols = STRING_AGG(CONCAT(QUOTENAME('Interest_' + ColName) + ' NUMERIC(18,2) DEFAULT 0', @_nl), ' , ')
    FROM #ColList;
    SELECT @_SqlAlter = N'ALTER TABLE #BizDoc1507 ADD ' + @_AlterCols + N';';
    EXEC sys.sp_executesql @_SqlAlter;
    --Cập nhật các cột Hạch toán chi phí
    SELECT @_SqlSetStr = STRING_AGG(QUOTENAME('Interest_' + ColName) + ' = ISNULL(b.' + QUOTENAME('' + ColName) + ', 0)', ', ')
    FROM #ColList
    SELECT @_SqlUpdateAgg = N' 
        UPDATE a
        SET ' + @_SqlSetStr + N'
        FROM #BizDoc1507 a
        INNER JOIN #ClosingInterestBalance b ON a.BranchCode = b.BranchCode AND   a.BizDocId = b.BizDocId_LC'
    EXEC sys.sp_executesql @_SqlUpdateAgg
    --(Col16) thêm cột (VHCPLV) Vốn hóa chi phí lãi vay 
    SELECT @_AlterCols = STRING_AGG(CONCAT(QUOTENAME('VHCPLV_' + ColName) + ' NUMERIC(18,2) DEFAULT 0', @_nl), ' , ')
    FROM #ColList;
    SELECT @_SqlAlter = N'ALTER TABLE #BizDoc1507 ADD ' + @_AlterCols + N';';
    EXEC sys.sp_executesql @_SqlAlter;

    --Cập nhật các cột (VHCPLV) Vốn hóa chi phí lãi vay
    SELECT @_SqlSetStr = STRING_AGG(QUOTENAME('VHCPLV_' + ColName) + ' = ISNULL(b.' + QUOTENAME('' + ColName) + ', 0)', ', ')
    FROM #ColList
    SELECT @_SqlUpdateAgg = N' 
        UPDATE a
        SET ' + @_SqlSetStr + N'
        FROM #BizDoc1507 a
        INNER JOIN #KQ_VHCPLV b ON a.BranchCode = b.BranchCode AND   a.BizDocId = b.BizDocId_LC'
    EXEC sys.sp_executesql @_SqlUpdateAgg

    --(Col17) thêm cột Vốn hóa CPLV tại BCTC hợp nhất TĐTV
    SELECT @_AlterCols = STRING_AGG(CONCAT(QUOTENAME('VHCPLVKhac_' + ColName) + ' NUMERIC(18,2) DEFAULT 0', @_nl), ' , ')
    FROM #ColList;
    SELECT @_SqlAlter = N'ALTER TABLE #BizDoc1507 ADD ' + @_AlterCols + N';';
    EXEC sys.sp_executesql @_SqlAlter;
    SELECT @_SqlSetStr = STRING_AGG(QUOTENAME('VHCPLVKhac_' + ColName) + ' = ISNULL(b.' + QUOTENAME('' + ColName) + ', 0)', ', ')
    FROM #ColList
    SELECT @_SqlUpdateAgg = N' 
        UPDATE a
        SET ' + @_SqlSetStr + N'
        FROM #BizDoc1507 a
        INNER JOIN #KQ_VHCPLVKhac b ON a.BranchCode = b.BranchCode AND   a.BizDocId = b.BizDocId_LC'
    EXEC sys.sp_executesql @_SqlUpdateAgg

    --(Col17) thêm cột (VHCPLV) Vốn hóa chi phí lãi vay 
    --SELECT @_AlterCols = STRING_AGG(CONCAT(QUOTENAME('VHCPLV' + ColName) + ' NUMERIC(18,2) DEFAULT 0', @_nl), ' , ')
    --FROM #ColList;
    --SELECT @_SqlAlter = N'ALTER TABLE #BizDoc1507 ADD ' + @_AlterCols + N';';
    --EXEC sys.sp_executesql @_SqlAlter;

    ----Cập nhật các cột (VHCPLV) Vốn hóa chi phí lãi vay
    --SELECT @_SqlSetStr
    --    = STRING_AGG(QUOTENAME('VHCPLV' + ColName) + ' = ISNULL(b.' + QUOTENAME('' + ColName) + ', 0)', ', ')
    --FROM #ColList
    --SELECT @_SqlUpdateAgg
    --    = N' 
    --    UPDATE a
    --    SET ' + @_SqlSetStr
    --      + N'
    --    FROM #BizDoc1507 a
    --    INNER JOIN #ClosingInterestBalance b ON a.BranchCode = b.BranchCode AND   a.BizDocId = b.BizDocId_LC'
    --EXEC sys.sp_executesql @_SqlUpdateAgg

    --(Col18) thêm cột (Tổng) 18=16+17
    SELECT @_AlterCols = STRING_AGG(CONCAT(QUOTENAME('VH_Tong_' + ColName) + ' NUMERIC(18,2) DEFAULT 0', @_nl), ' , ')
    FROM #ColList;
    SELECT @_SqlAlter = N'ALTER TABLE #BizDoc1507 ADD ' + @_AlterCols + N';';
    EXEC sys.sp_executesql @_SqlAlter;

    --Cập nhật các cột cột (Tổng) 18=16+17
    SELECT @_SqlSetStr = STRING_AGG(QUOTENAME('VH_Tong_' + cl.ColName) + ' = ISNULL(a.' + QUOTENAME('VHCPLV_' + cl.ColName) + ', 0) ' + ' + ISNULL(a.' + QUOTENAME('VHCPLVKhac_' + cl.ColName) + ', 0) ', ', ')
    FROM #ColList AS cl
    SELECT @_SqlUpdateAgg = N'UPDATE a SET ' + @_SqlSetStr + N' FROM #BizDoc1507 a'
    EXEC sys.sp_executesql @_SqlUpdateAgg

    --(Col14) thêm cột (Chi phí lãi vay phát sinh thực tế: ActualInterestExpense) 14=15+18
    SELECT @_AlterCols = STRING_AGG(CONCAT(QUOTENAME('ActualInterestExpense_' + ColName) + ' NUMERIC(18,2) DEFAULT 0', @_nl), ' , ')
    FROM #ColList;
    SELECT @_SqlAlter = N'ALTER TABLE #BizDoc1507 ADD ' + @_AlterCols + N';';
    EXEC sys.sp_executesql @_SqlAlter;

    --Cập nhật các cột (Chi phí lãi vay phát sinh thực tế) 14=15+18
    SELECT @_SqlSetStr = STRING_AGG(QUOTENAME('ActualInterestExpense_' + cl.ColName) + ' = ISNULL(a.' + QUOTENAME('Interest_' + cl.ColName) + ', 0) ' + ' + ISNULL(a.' + QUOTENAME('VH_Tong_' + cl.ColName) + ', 0) ', ', ')
    FROM #ColList AS cl
    SELECT @_SqlUpdateAgg = N' UPDATE a SET ' + @_SqlSetStr + N'FROM #BizDoc1507 a'
    EXEC sys.sp_executesql @_SqlUpdateAgg
    SELECT @_Step = N' Bước 7: Xử lý tính toán số Trả lãi trong kỳ '

    EXEC dbo.usp_sys_CheckDebugTime @_StepName = @_Step, @_DebugStepTime = @_DebugStepTime OUTPUT

    BEGIN
        DECLARE @_TitleTbl TABLE (Stt INT, Name VARCHAR(256), Name_Vietnamese NVARCHAR(256))
        INSERT INTO @_TitleTbl (Stt, Name, Name_Vietnamese)
        VALUES ('1', 'ClosingBalance_', N'Dư nợ'), ('2', 'ActualInterestExpense_', N'Chi phí lãi vay phát sinh thực tế'), ('3', 'Interest_', N'Hạch toán chi phí'), ('4', 'VHCPLV_', N'Vốn hóa CPLV tại BCTC đơn vị'), ('5', 'VHCPLVKhac_', N'Vốn hóa CPLV tại BCTC hợp nhất TĐTV'), ('6', 'VH_Tong_', N'Tổng')
        DECLARE @_CtTmp NVARCHAR(254) = N'#BizDoc1507'
        DECLARE @_objId_CtTmp INT = OBJECT_ID(N'TempDb..' + @_CtTmp, N'U')
        SELECT tsysCol.name
        INTO #_TempTbl_Columns
        FROM tempdb.sys.columns AS tsysCol WITH (NOLOCK)
        WHERE tsysCol.object_id = @_objId_CtTmp AND ISNUMERIC(RIGHT(tsysCol.name, 4)) = 1
        CREATE TABLE #ColList_Result (Tt0 INT --0 Total
            , Tt INT --0 Total
            , M_DocDate1 INT, M_DocDate2 INT, Y_DocDate INT, ColName_Original NVARCHAR(128), ColName NVARCHAR(128)
            --
            , UserData0 NVARCHAR(128), Row_0_VN NVARCHAR(256), Row_0_EN NVARCHAR(256)
            --
            , UserData1 NVARCHAR(128), Row_1_VN NVARCHAR(256), Row_1_EN NVARCHAR(256), UserData2 NVARCHAR(128), Row_2_VN NVARCHAR(256), Row_2_EN NVARCHAR(256), _TextAlign NVARCHAR(24) DEFAULT '', _Width NVARCHAR(24) DEFAULT '', _Format NVARCHAR(24) DEFAULT '', _ForeColor NVARCHAR(24) DEFAULT '', _BackColor NVARCHAR(24) DEFAULT '', Type INT -- 0: Actual, 1: Plan 
            );
        INSERT INTO #ColList_Result (Tt0, Tt, ColName_Original, ColName)
        SELECT IIF(CHARINDEX('_Total_', t_col.name) > 1, 0, 1),
            t_title.Stt,
            t_title.Name,
            t_col.name
        FROM #_TempTbl_Columns AS t_col
            LEFT JOIN @_TitleTbl AS t_title ON CHARINDEX(t_title.Name, t_col.name, 0) >= 1
        ORDER BY t_title.Stt ASC
        UPDATE #ColList_Result
        SET _Width = 90, _Format = 'N0', _ForeColor = 'Black', _BackColor = 'White', _TextAlign = 'RightTop'
        UPDATE re
        SET re.UserData0 = RIGHT(re.ColName, 12), re.Row_0_VN = RIGHT(re.ColName, 4), re.Row_0_EN = RIGHT(re.ColName, 4), re.UserData1 = re.ColName, re.UserData2 = re.ColName
        FROM #ColList_Result AS re
        WHERE re.Tt0 = 0
        UPDATE re
        SET re.Row_1_VN = t_title.Name_Vietnamese, re.Row_2_VN = t_title.Name_Vietnamese
        FROM #ColList_Result AS re
            INNER JOIN @_TitleTbl AS t_title ON re.ColName_Original = t_title.Name
        UPDATE re
        SET re.UserData0 = RIGHT(re.ColName, 7), re.Row_0_VN = RIGHT(re.ColName, 6), re.UserData1 = re.ColName, re.UserData2 = re.ColName, re.Row_0_EN = RIGHT(re.ColName, 6)
        FROM #ColList_Result AS re
        WHERE re.Tt0 <> 0
        UPDATE #ColList_Result
        SET Row_0_VN = CONCAT(N'Tháng ', RIGHT(Row_0_VN, 2), ' - ', LEFT(Row_0_VN, 4))
        WHERE LEN(Row_0_VN) > 4
        UPDATE re
        SET re.UserData1 = CONCAT('VH', '_', re.UserData0), re.Row_1_VN = N'Hạch toán vốn hóa'
        FROM #ColList_Result AS re
        WHERE re.ColName_Original LIKE 'VH%'
        SELECT @_LAYOUT_XML = ''
        SELECT @_LAYOUT_XML = ''

        DROP TABLE IF EXISTS #ColLis_Visible
            -- 26-06-2026 thêm đoạn cập nhật độ rộng cột trường hợp 
            ;
        WITH DATE_RANGE AS (
            SELECT @_DocDate1 AS Date
            UNION ALL
            SELECT DATEADD(MONTH, 1, DATE_RANGE.Date)
            FROM DATE_RANGE
            WHERE DATE_RANGE.Date < @_DocDate2
        ),
        MONTH_RANGE AS (
            SELECT TRIM(STR(YEAR(a.Date))) + TRIM(REPLACE(STR(MONTH(a.Date), 2), ' ', '0')) AS Thang
            --INTO #ColLis_Visible		
            FROM (SELECT DISTINCT DATE_RANGE.Date FROM DATE_RANGE WHERE DATE_RANGE.Date < @_DocDate2) AS a
        )
        SELECT MONTH_RANGE.Thang
        INTO #ColLis_Visible
        FROM MONTH_RANGE

        UPDATE #ColList_Result
        SET _Width = 0
        WHERE UserData0 NOT LIKE 'K_Total%' AND RIGHT(UserData0, 6) NOT IN (SELECT Thang FROM #ColLis_Visible)

        --SELECT * FROM #ColList_Result AS clr ORDER BY Tt0, UserData0 ASC, Tt; RETURN

        SELECT @_LAYOUT_XML = @_LAYOUT_XML + @_nl + N' <' + ISNULL(ColName, '') + '>' + @_nl + N' <Width>' + ISNULL(_Width, '') + '</Width> ' + @_nl + N' <Style>TextAlign:' + ISNULL(_TextAlign, '') + ';BackColor:' + ISNULL(_BackColor, '') + ';ForeColor:' + ISNULL(_ForeColor, '') + ';Format:' + ISNULL(_Format, '') + ';</Style> ' + @_nl + N' <Rows> ' + @_nl + N'  <Row_0> ' + @_nl + N'   <Text> ' + @_nl + N'    <Vietnamese>' + ISNULL(Row_0_VN, '') + '</Vietnamese> ' + @_nl + N'    <English>' + ISNULL(Row_0_EN, '') + '</English> ' + @_nl + N'   </Text> ' + @_nl + N'   <Style>UserData:' + ISNULL(UserData0, '') + ';</Style> ' + @_nl + N'  </Row_0> ' + @_nl + N'  <Row_1> ' + @_nl + N'   <Text> ' + @_nl + N'    <Vietnamese>' + ISNULL(Row_1_VN, '') + '</Vietnamese> ' + @_nl + N'    <English>' + ISNULL(Row_1_EN, '') + '</English> ' + @_nl + N'   </Text> ' + @_nl + N'   <Style>UserData:' + ISNULL(UserData1, '') + ';WordWrap:True;</Style> ' + @_nl + N'  </Row_1> ' + @_nl + N'  <Row_2> ' + @_nl + N'   <Text> ' + @_nl + N'    <Vietnamese>' + ISNULL(Row_2_VN, '') + '</Vietnamese> ' + @_nl + N'    <English>' + ISNULL(Row_2_EN, '') + '</English> ' + @_nl + N'   </Text> ' + @_nl + N'   <Style>UserData:' + ISNULL(UserData2, '') + ';WordWrap:True;</Style> ' + @_nl + N'  </Row_2> ' + @_nl + N' </Rows> ' + @_nl + N' </' + ISNULL(ColName, '') + '>' + @_nl
        FROM #ColList_Result
        ORDER BY Tt0, UserData0 ASC, Tt

        SET @_LAYOUT_XML = N'		<Report_0> ' + @_nl + N'			<Content> ' + @_nl + N'				<Cols> ' + @_nl + N'			' + @_LAYOUT_XML + @_nl + N'				</Cols> ' + @_nl + N'			</Content> ' + @_nl + N'		</Report_0> ' + @_nl
        SET @_LAYOUT_XML = N'<panelReporter>' + @_nl + N'   <Controls> ' + @_nl + N'			' + CONCAT(@_LAYOUT_XML, '') + @_nl + N'   </Controls> ' + @_nl + N'</panelReporter>' + @_nl
    END

    UPDATE #BizDoc1507
    SET AccountName = coa.Name
    FROM #BizDoc1507 AS bd
        INNER JOIN dbo.B20ChartOfAccount AS coa ON bd.Account = coa.Code

    SELECT *
    FROM #BizDoc1507 AS biz
    ORDER BY biz.BranchCode, biz.DocDate ASC, biz.DocNo ASC

    DROP TABLE IF EXISTS #BizDoc1507, #K_CtTmp1507, #K_CtTmp1, #OpenBiz
    SET @_DebugMsg = N'--- TỔNG THỜI GIAN CHẠY SP: ' + CAST(DATEDIFF(ms, @_Time1, GETDATE()) AS VARCHAR) + N' ms ---' + @_nl + N'--- TỔNG THỜI GIAN CHẠY SP: ' + CAST(DATEDIFF(ss, @_Time1, GETDATE()) AS VARCHAR) + N' ss ---'
    PRINT @_DebugMsg
END
GO
GO


SET dateformat dmy
EXEC usp_loan_and_interest_expense @_DocDate1 = '01/01/2026 00:00:00.000', @_DocDate2 = '31/08/2026 00:00:00.000', @_DocType_CR = '0', @_Account = '241,341', @_nUserId = 1213, @_LangId = 0, @_BranchCode = 'I00', @_DocCode = 'LC', @_AccountLevel = 1