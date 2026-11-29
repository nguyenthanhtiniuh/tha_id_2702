SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
-- Coder: TINNT
-- Manager: TRUNGHT
-- REP_LoanBalanceRepayment
-- Báo cáo tín dụng - Nợ vay
-- =============================================

ALTER PROCEDURE dbo.usp_Kth_LoanBalanceRepayment @_DocDate1 DATE='Jan 01 2026', @_DocDate2 DATE='', @_DocDatePlan2 DATE='', @_Account VARCHAR(24) ='341', @_BizDocId_LC UniqueKeyType='', @_Id INT=NULL, @_TYPELC CHAR(1) ='0', @_nUserId AS INT=0, @_LangId INT=0, @_CurrencyCode0 VARCHAR(3) ='VND', @_BranchCode VARCHAR(3) ='A01', @_BranchReportId INT=NULL, @_GroupBy_Cus BIT=0, @_LAYOUT_XML NVARCHAR(MAX) ='' OUTPUT
AS BEGIN
    SET NOCOUNT ON
    SET @_nUserId=dbo.ufn_sys_GetValueFromAppName('UserId', @_nUserId)
    SET @_BranchCode=dbo.ufn_sys_GetValueFromAppName('BranchCode', @_BranchCode)
    DECLARE @_EOMONTHDocDate2 DATE=EOMONTH(@_DocDate2)
    SELECT @_DocDate1=dbo.ufn_sys_StartOfMonth(@_DocDate2)
    SELECT @_DocDatePlan2=IIF(ISNULL(@_DocDatePlan2, '')='', EOMONTH(@_DocDate2), @_DocDatePlan2)
    DECLARE @_Ngay_Bd_Ht_Ct DATE=dbo.ufn_B00FiscalYear_GetStartedUsingDate(@_BranchCode)
    DECLARE @_Ngay_Bd_Ht_Ct0 DATE=DATEADD(DAY, -1, @_Ngay_Bd_Ht_Ct), @_DataCode VARCHAR(8) ='', @_strExec NVARCHAR(MAX) ='', @_MoneyType AS dbo.MoneyType=0, @_CodeType VARCHAR(24) ='', @_NameType NVARCHAR(256) =N'', @_QuantityType dbo.QuantityType=0, @_TINYINTType TINYINT=NULL, @_INTType INT=NULL, @_BizDocIdType VARCHAR(16) ='', @_UnitType NVARCHAR(8) =N''
    SELECT @_DataCode=DataCode
    FROM dbo.B00Branch
    WHERE BranchCode=@_BranchCode
    IF ISNULL(@_BizDocId_LC, '')='' AND(ISNULL(@_Id, 0)<>0)BEGIN
        SELECT @_strExec='
        SELECT TOP 1
               @_BizDocId_LC = BizDocId
        FROM B3'+@_DataCode+'BizDoc
        WHERE Id = '+CAST(@_Id AS VARCHAR(24))+''
        EXECUTE sys.sp_executesql @_strExec, N'@_BizDocId_LC VARCHAR(16) OUTPUT', @_BizDocId_LC=@_BizDocId_LC OUTPUT
    END
    -- Ngày bắt đầu sử dụng chương trình  
    DECLARE @_Key NVARCHAR(MAX) =N'(Account LIKE '''+RTRIM(@_Account)+N'%'')'
    DECLARE @_Key2 NVARCHAR(MAX) =@_Key, @_KeyLk NVARCHAR(MAX) =@_Key
    --, @_KeyCd VARCHAR(MAX) =''
    IF @_BizDocId_LC<>''
        SELECT @_Key2=@_Key2+N' AND (BizDocId_LC = '''+RTRIM(@_BizDocId_LC)+N''')', @_Key=@_Key+N' AND (BizDocId = '''+RTRIM(@_BizDocId_LC)+N''')', @_KeyLk=@_KeyLk+N' AND (BizDocId_LC = '''+RTRIM(@_BizDocId_LC)+N''')'
    ELSE
        SELECT @_KeyLk=@_KeyLk+N' AND BizDocId_LC IN (SELECT BizDocId FROM #BizDoc) AND (BizDocId_LC <> N'''')', -- Lấy số dư theo chi tiết
            @_Key=@_Key+N' AND (LoanContractType = ''0'')'
    DROP TABLE IF EXISTS #BizDoc
    SELECT TOP(0)BranchCode, CAST(NULL AS NVARCHAR(256)) AS BranchName, CAST(NULL AS NVARCHAR(256)) AS BranchInfo, Id, BizDocId, BizDocId AS BizDocId_CR, @_CodeType AS OProperty, CustomerId, CustomerCode, CustomerName, DocDate, DocCode, DocNo, CurrencyCode, ExchangeRate, Account, @_NameType AS AccountName, @_NameType AS CustomerInfo, Amount AS LoanAmount, @_MoneyType AS LoanOriginalAmount, @_MoneyType AS CreditBiz2, -- Dư cuối bên có
                                                                                                                                                                                                                                                                                                                                                                                                                                    ----------
        @_MoneyType AS DebtDue, -- Nợ đến hạn của tháng
        @_MoneyType AS DebitBiz2, -- Dư cuối bên nợ = AccumulatedRepayment -- Lũy kế đã trả nợ đến hạn
        @_MoneyType AS RemainingDebt, -- Nợ đến hạn còn lại của tháng 10
        CAST(0 AS SMALLINT) AS DueDate, CAST(NULL AS DATE) AS DueDate_Tt, CAST(0 AS INT) AS IsCalculated, CAST(0 AS INT) AS DaysOfYear, CAST(NULL AS NVARCHAR(64)) AS _FormatStyleKey, 0 AS _Check
    INTO #BizDoc
    FROM dbo.B00CtTmp
    EXECUTE dbo.usp_BizDoc_GetData @_DocDate1='', @_DocDate2=@_DocDate2, @_UsingDateKey=1, @_CtTmp=N'#BizDoc', @_nUserId=@_nUserId, @_Key=@_Key, @_LangId=@_LangId, @_BizDocName='dbo.vB30BizDoc_LCDA_GetData', @_BranchCode=@_BranchCode, @_BranchReportId=@_BranchReportId, @_PrintExec=0
    EXEC dbo.usp_Kth_STHCN @_DocDate1=@_DocDate1, @_DocDate2=@_DocDate2, @_Account=@_Account, @_BizDocId_LC=@_BizDocId_LC, @_nUserId=@_nUserId, @_LangId=@_LangId, @_BranchCode=@_BranchCode, @_CurrencyCode0=@_CurrencyCode0, @_DocCode='LC', @_AccountLevel=1, @_tblTmp='#BizDoc', @_ClosingBalance_Name='CreditBiz2', @_BranchReportId=@_BranchReportId
    UPDATE #BizDoc
    SET DueDate_Tt=DATEADD(DAY, DueDate, DocDate), CreditBiz2=ISNULL(CreditBiz2, 0)
    DELETE #BizDoc WHERE CreditBiz2=0
    BEGIN
        DROP TABLE IF EXISTS #BizDocSubAccount;
        SELECT TOP(0)BizDocId, BizDocId_CR, EffectiveDate, Account, CustomerId, BranchCode, DocNo, DocDate
        INTO #BizDocSubAccount
        FROM dbo.vB30BizDocSubAccount;
        SELECT @_Key=N'    EXISTS (SELECT * FROM #BizDoc B WHERE B.BizDocId  = sc.BizDocId	) ';
        EXECUTE dbo.usp_BizDoc_GetData @_Key=@_Key, @_CtTmp=N'#BizDocSubAccount', @_nUserId=@_nUserId, @_LangId=@_LangId, @_BizDocName='dbo.vB30BizDocSubAccount', @_BranchCode=@_BranchCode, @_BranchReportId=@_BranchReportId, @_PrintExec=0, @_UsingDateKey=0;
    END
    BEGIN
        --Lấy Lịch trả nợ gốc
        DROP TABLE IF EXISTS #BizDocPayment
        SELECT TOP(0)BizDocId, BuiltinOrder, DocDate, RowId, Description, PaymentPercent, OriginalAmount, Amount, EstimatedPaymentDate, OriginalPaid, Paid, IsActive, BranchCode, CustomerId, @_CodeType AS Thang, 0 AS IS_Week
        INTO #BizDocPayment
        FROM dbo.vB30BizDocPayment_GetData
        SELECT @_Key=N'   EXISTS (SELECT * FROM #BizDoc B WHERE B.BizDocId  = sc.BizDocId	) '
        EXECUTE dbo.usp_BizDoc_GetData @_Key=@_Key, @_DocDate1=@_DocDate1, @_DocDate2=@_DocDatePlan2, @_CtTmp=N'#BizDocPayment', @_nUserId=@_nUserId, @_LangId=@_LangId, @_BizDocName='dbo.vB30BizDocPayment_GetData', @_BranchCode=@_BranchCode, @_UsingDateKey=1, @_DateCol='EstimatedPaymentDate', @_BranchReportId=@_BranchReportId, @_PrintExec=0
        --Cập nhật Nợ đến hạn của tháng
        ;
        WITH cte AS (SELECT SUM(OriginalAmount) AS OriginalAmount, EstimatedPaymentDate, BizDocId, CustomerId, BranchCode
                     FROM #BizDocPayment
                     WHERE EstimatedPaymentDate BETWEEN @_DocDate1 AND EOMONTH(@_DocDate2)
                     GROUP BY BizDocId, EstimatedPaymentDate, CustomerId, BranchCode)
        UPDATE bc
        SET DebtDue=ISNULL(c.OriginalAmount, 0)
        FROM #BizDoc AS bc
             OUTER APPLY(SELECT TOP(1)*
                         FROM cte AS cte
                         WHERE bc.BizDocId=cte.BizDocId AND bc.CustomerId=cte.CustomerId AND bc.BranchCode=cte.BranchCode
                         ORDER BY EstimatedPaymentDate DESC) AS c;
    END
    BEGIN
        --Lũy kế đã trả nợ đến hạn
        DROP TABLE IF EXISTS #K_Interest
        SELECT TOP(0)CAST(NULL AS INT) AS Id, BranchCode, DocDate, DocNo, DocCode, DocGroup, Stt, Account, CrspAccount, DebitAccount, CreditAccount, CustomerId, CustomerId0, BizDocId AS BizDocId_LC, DebitAmount, CreditAmount, Amount AS No_Co, Amount AS Co_No, --
            CAST('' AS NVARCHAR(24)) AS M_DocDate, @_CodeType AS Thang, CAST('' AS NVARCHAR(24)) AS Y_DocDate
        INTO #BizDoc_DebitBiz2
        FROM dbo.B00CtTmp
        DECLARE @_Key_DebitBiz2 NVARCHAR(MAX) ='DebitAccount LIKE ''341%''  AND ISNULL(DebitAmount,0) <> 0 '
        SELECT @_Key=N'   EXISTS (SELECT * FROM #BizDoc B WHERE B.BizDocId  = sc.BizDocId_LC	) '
        EXECUTE dbo.usp_sys_DefaultTable @_Table='#BizDoc_DebitBiz2'
        EXECUTE dbo.usp_B30GeneralLedger_GetData @_DocDate1=@_Ngay_Bd_Ht_Ct, @_DocDate2=@_DocDate2, @_Key1=@_Key, @_Key2=@_Key_DebitBiz2, @_CtTmp='#BizDoc_DebitBiz2', @_nUserId=@_nUserId, @_LangId=@_LangId, @_BranchCode=@_BranchCode, @_CurrencyCode0=@_CurrencyCode0, @_GroupByCols='DocDate, DocGroup, DocCode, DocNo, Id, Stt, Account, CustomerId0, CrspAccount,BizDocId_LC,BranchCode', @_BranchReportId=@_BranchReportId, @_NotSumCols='ExchangeRate', @_PrintExec=0;
        ;
        WITH cte AS (SELECT SUM(DebitAmount) AS DebitAmount, BizDocId_LC, BranchCode, CustomerId
                     FROM #BizDoc_DebitBiz2
                     WHERE DocDate BETWEEN @_Ngay_Bd_Ht_Ct AND(@_DocDate2)
                     GROUP BY BizDocId_LC, BranchCode, CustomerId)
        UPDATE bc
        SET DebitBiz2=ISNULL(cte.DebitAmount, 0)
        FROM #BizDoc AS bc
             LEFT JOIN(SELECT SUM(cte.DebitAmount) AS DebitAmount, cte.BizDocId_LC, cte.CustomerId, cte.BranchCode
                       FROM cte AS cte
                       GROUP BY cte.BizDocId_LC, cte.CustomerId, cte.BranchCode) AS cte ON bc.BizDocId=cte.BizDocId_LC AND bc.CustomerId=cte.CustomerId AND bc.BranchCode=cte.BranchCode
    END
    BEGIN
        -- ========================================================
        -- 4. TẠO HEADER ĐỘNG VÀ THIẾT LẬP CẤU TRÚC GRID 2
        -- ========================================================
        DROP TABLE IF EXISTS #ColList;
        CREATE TABLE #ColList (Tt INT,
        M_DocDate1 INT,
        M_DocDate2 INT,
        Y_DocDate INT,
        ColName NVARCHAR(128),
        UserData0 NVARCHAR(128),
        Row_0_VN NVARCHAR(256),
        Row_0_EN NVARCHAR(256),
        UserData1 NVARCHAR(128),
        Row_1_VN NVARCHAR(256),
        Row_1_EN NVARCHAR(256),
        UserData2 NVARCHAR(128),
        Row_2_VN NVARCHAR(256),
        Row_2_EN NVARCHAR(256),
        _TextAlign NVARCHAR(24) DEFAULT '',
        _Width NVARCHAR(24) DEFAULT '',
        _Format NVARCHAR(24) DEFAULT '',
        _ForeColor NVARCHAR(24) DEFAULT '',
        _BackColor NVARCHAR(24) DEFAULT '',
        Type INT,
        StartDate DATE,
        EndDate DATE,
        IS_Week INT DEFAULT 0,
        IS_Month INT DEFAULT 0);
        DECLARE @_jsonData NVARCHAR(MAX)
        DECLARE @_DocDate2_NextMonth DATE=DATEADD(DAY, 1, EOMONTH(@_DocDate2))
        DECLARE @_DocDate2_NextDay DATE=DATEADD(DAY, 1, (@_DocDate2))
        INSERT INTO #ColList(Tt, M_DocDate1, M_DocDate2, Y_DocDate, ColName, UserData0, Row_0_VN, Row_0_EN, UserData1, Row_1_VN, Row_1_EN, UserData2, Row_2_VN, Row_2_EN, _TextAlign, _Width, _Format, _ForeColor, _BackColor, Type, StartDate, EndDate, IS_Week, IS_Month)
        EXEC dbo.usp_GenerateReportHeader_ActualPlan_ByWeek_ByDate @_DocDate1=@_DocDate2_NextDay, @_DocDate2=@_EOMONTHDocDate2, @_DocDate2_NextMonth=@_DocDate2_NextMonth, @_DocDatePlan2=@_DocDatePlan2, @_LAYOUT_XML=@_LAYOUT_XML OUTPUT, @_jsonData=@_jsonData OUTPUT
        SET DATEFIRST 7 -- Chủ nhật là ngày đầu tuần 
        DECLARE @table TABLE(DocDate DATE,
        StartDate DATE,
        EndDate DATE,
        _Year INT,
        _Week INT,
        _Month INT,
        ISO_Week INT,
        W_DocDate_Rep INT,
        M_DocDate INT,
        _Stt INT,
        IS_Week INT DEFAULT 0);
        WITH Cte AS (SELECT DocDate, StartDate, EndDate, _Year, _Week, _Month, ISO_Week, W_DocDate_Rep, M_DocDate, _Stt, IS_Week
                     FROM
                         OPENJSON(@_jsonData)
                         WITH(DocDate DATE, StartDate DATE, EndDate DATE, _Year INT, _Week INT, _Month INT, ISO_Week INT, W_DocDate_Rep INT, M_DocDate INT, _Stt INT, IS_Week INT))
        INSERT INTO @table(DocDate, StartDate, EndDate, _Year, _Week, _Month, ISO_Week, W_DocDate_Rep, M_DocDate, _Stt, IS_Week)
        SELECT Cte.DocDate, Cte.StartDate, Cte.EndDate, Cte._Year, Cte._Week, Cte._Month, Cte.ISO_Week, Cte.W_DocDate_Rep, Cte.M_DocDate, Cte._Stt, IS_Week
        FROM Cte
        -- ========================================================    
        -- 4. XỬ LÝ PIVOT BẢNG KẾT QUẢ (#kq_BizDocPayment)
        -- ========================================================
        UPDATE #BizDocPayment
        SET Thang=tbl.ColName
        FROM #BizDocPayment AS t
             INNER JOIN(SELECT tbl.StartDate, tbl.EndDate, cl.ColName, tbl._Month, tbl.W_DocDate_Rep
                        FROM @table AS tbl
                             LEFT JOIN #ColList AS cl ON tbl.StartDate=cl.StartDate AND tbl.EndDate=cl.EndDate
                        WHERE ISNULL(cl.IS_Week, 0)=0 AND ISNULL(tbl.IS_Week, 0)=0) AS tbl ON t.EstimatedPaymentDate BETWEEN tbl.StartDate AND tbl.EndDate
        DECLARE @_BrowField NVARCHAR(MAX) =N'', @_query NVARCHAR(MAX) =N'', @_bang VARCHAR(256), @_agg_col VARCHAR(256), @_on_rows VARCHAR(256);
        DECLARE @_query_ColList NVARCHAR(MAX) =N' SELECT  ColName FROM #ColList WHERE TYPE = 0 ';
        DECLARE @_query_ColList_Update NVARCHAR(MAX) =N' SELECT DISTINCT TT, ColName FROM #ColList  WHERE ISNULL(IS_Week,0) = 1  ';
        DECLARE @_on_cols_ColList NVARCHAR(MAX) =N'ColName';
        DECLARE @_ColName_Total NVARCHAR(128) =(SELECT TOP(1)ColName FROM #ColList WHERE Tt=0 ORDER BY Tt ASC)
        --Insert thêm dòng Tuần để group by => hạn chế tạo bảng temp
        INSERT INTO #BizDocPayment(BizDocId, BranchCode, CustomerId, Amount, Thang, IS_Week)
        SELECT BizDocId, BranchCode, CustomerId, SUM(bp.Amount), a.ColName, 1
        FROM #BizDocPayment AS bp
             OUTER APPLY(SELECT TOP(1)tbl.StartDate, tbl.EndDate, cl.ColName, tbl._Month, tbl.W_DocDate_Rep, tbl.IS_Week
                         FROM @table AS tbl
                              LEFT JOIN #ColList AS cl ON tbl.StartDate=cl.StartDate AND tbl.EndDate=cl.EndDate
                         WHERE ISNULL(cl.IS_Week, 0)=1 AND ISNULL(tbl.IS_Week, 0)=1 AND bp.EstimatedPaymentDate BETWEEN tbl.StartDate AND tbl.EndDate) AS a
        GROUP BY BizDocId, BranchCode, CustomerId, a.ColName
        BEGIN
            DROP TABLE IF EXISTS #BcTmpInterest
            CREATE TABLE #BcTmpInterest (BizDocId VARCHAR(16),
            BranchCode VARCHAR(16),
            Date1 DATE,
            Date2 DATE,
            DocDate DATE,
            OpeningAmount NUMERIC(18, 2) DEFAULT 0,
            OriginalIncreaseAmount NUMERIC(18, 2) DEFAULT 0,
            OriginalDecreaseAmount NUMERIC(18, 2) DEFAULT 0,
            InterestRate NUMERIC(8, 6) DEFAULT 0,
            ClosingAmount NUMERIC(18, 2) DEFAULT 0,
            NumberOfDaysInterest INT DEFAULT 0,
            DaysOfYear INT DEFAULT 0,
            InterestAmount FLOAT DEFAULT 0,
            IsOpening TINYINT,
            IsClosing TINYINT,
            BuiltinOrder INT,
            CustomerId INT,
            Thang VARCHAR(24) DEFAULT '',
            IsPlan INT DEFAULT 0)
            EXECUTE dbo.usp_sys_DefaultTable @_Table='#BcTmpInterest'
            BEGIN
                SELECT @_Key=N'   EXISTS (SELECT * FROM #BizDoc B WHERE B.BizDocId  = sc.BizDocId	) '
                EXECUTE dbo.usp_BizDoc_GetData @_Key=@_Key, @_DocDate1=@_DocDate1, @_DocDate2=@_DocDatePlan2, @_CtTmp=N'#BcTmpInterest', @_nUserId=@_nUserId, @_LangId=@_LangId, @_BizDocName='dbo.vB30BizDocInterestPlan_GetData', @_BranchCode=@_BranchCode, @_UsingDateKey=1, @_DateCol='Date1', @_BranchReportId=@_BranchReportId, @_PrintExec=0
            END
            UPDATE #BcTmpInterest
            SET Thang=tbl.ColName
            FROM #BcTmpInterest AS t
                 INNER JOIN(SELECT cl.ColName, StartDate, EndDate
                            FROM #ColList AS cl
                            WHERE ISNULL(cl.Type, 0)=3) AS tbl ON t.Date2 BETWEEN tbl.StartDate AND tbl.EndDate
            DROP TABLE IF EXISTS #kq_BcTmpInterest_Plan
            SELECT TOP 0 BizDocId, CustomerId, BranchCode
            INTO #kq_BcTmpInterest_Plan
            FROM #BcTmpInterest
            SELECT @_query_ColList=N' SELECT  ColName FROM #ColList WHERE TYPE IN (3)  ';
            SELECT @_query=N'SELECT * FROM #BcTmpInterest   ';
            SELECT @_agg_col='ISNULL(InterestAmount,0)', @_bang='#kq_BcTmpInterest_Plan', @_on_rows='CustomerId,BizDocId,BranchCode';
            EXEC dbo.usp_pivot_KHTC_Final @query_ColList=@_query_ColList, @on_cols_ColList=@_on_cols_ColList, @_ColName_Total=@_ColName_Total, @query=@_query, @on_rows=@_on_rows, @on_cols='Thang', @agg_func='SUM', @agg_col=@_agg_col, @bang=@_bang, @brow_str=@_BrowField, @_jsonData=NULL, @_DocDate2=@_DocDate2
        END

        --12-11-2026 điều chỉnh lại -> INSERT thêm dòng Lãi vay Tháng để group by => hạn chế tạo bảng temp		
        INSERT INTO #BizDocPayment(BizDocId, BranchCode, CustomerId, Amount, Thang)
        SELECT BizDocId, BranchCode, CustomerId, SUM(bp.InterestAmount), a.ColName
        FROM #BcTmpInterest AS bp
             OUTER APPLY(SELECT TOP(1)cl.StartDate, cl.EndDate, cl.ColName
                         FROM #ColList AS cl
                         WHERE ISNULL(cl.IS_Month, 0)=1 AND bp.Date2 BETWEEN cl.StartDate AND cl.EndDate) AS a
        GROUP BY BizDocId, BranchCode, CustomerId, a.ColName
        SELECT @_query_ColList=N' SELECT  ColName FROM #ColList WHERE TYPE = 0 OR TYPE=1 ';
        SELECT @_query_ColList_Update=N' SELECT DISTINCT TT, ColName FROM #ColList  WHERE ISNULL(IS_Week,0) = 1 OR ISNULL(IS_Month,0)=1 ';
        SELECT @_on_cols_ColList=N'ColName';
        SELECT @_ColName_Total=(SELECT TOP(1)ColName FROM #ColList WHERE Tt=0 ORDER BY Tt ASC)
        SELECT @_query=N'SELECT * FROM #BizDocPayment   ';
        SELECT @_agg_col='ISNULL(Amount,0)', @_bang='#kq_BizDocPayment ', @_on_rows='CustomerId,BizDocId,BranchCode';
        DROP TABLE IF EXISTS #kq_BizDocPayment;
        SELECT TOP(0)BizDocId, BranchCode, CustomerId
        INTO #kq_BizDocPayment
        FROM #BizDocPayment
        EXEC dbo.usp_pivot_KHTC_ByDate @_query_ColList=@_query_ColList, @_query_ColList_Update=@_query_ColList_Update, @_on_cols_ColList=@_on_cols_ColList, @_ColName_Total=@_ColName_Total, @_query=@_query, @_on_rows=@_on_rows, @_on_cols='Thang', @_agg_func='SUM', @_agg_col=@_agg_col, @_bang=@_bang, @_brow_str=@_BrowField, @_PrintExec=0
    END
    BEGIN
        DROP TABLE IF EXISTS #BizDocPayment_Plan
        SELECT *
        INTO #BizDocPayment_Plan
        FROM #BizDocPayment
        WHERE ISNULL(IS_Week, 0)=0 AND EstimatedPaymentDate BETWEEN @_EOMONTHDocDate2 AND @_DocDatePlan2
        UPDATE #BizDocPayment_Plan
        SET Thang=tbl.ColName
        FROM #BizDocPayment_Plan AS t
             INNER JOIN(SELECT cl.ColName, StartDate, EndDate
                        FROM #ColList AS cl
                        WHERE ISNULL(cl.Type, 0)=2) AS tbl ON t.EstimatedPaymentDate BETWEEN tbl.StartDate AND tbl.EndDate
        SELECT TOP 0 BizDocId, CustomerId, BranchCode
        INTO #kq_BizDocPayment_Plan
        FROM #BizDocPayment_Plan
        SELECT @_query_ColList=N' SELECT  ColName FROM #ColList WHERE TYPE IN (2,3,4)  ';
        SELECT @_query=N'SELECT * FROM #BizDocPayment_Plan   ';
        SELECT @_agg_col='ISNULL(Amount,0)', @_bang='#kq_BizDocPayment_Plan', @_on_rows='CustomerId,BizDocId,BranchCode';
        EXEC dbo.usp_pivot_KHTC_Final @query_ColList=@_query_ColList, @on_cols_ColList=@_on_cols_ColList, @_ColName_Total=@_ColName_Total, @query=@_query, @on_rows=@_on_rows, @on_cols='Thang', @agg_func='SUM', @agg_col=@_agg_col, @bang=@_bang, @brow_str=@_BrowField, @_jsonData=NULL, @_DocDate2=@_DocDate2
    END
    DECLARE @_strExec_Set NVARCHAR(MAX) =''
    SELECT @_strExec_Set=STRING_AGG(CONCAT('pl.', ColName, ' = ', 'inter.', ColName), ',')
    FROM #ColList
    WHERE Type IN (3)

    --12-11-2026 bổ sung thêm dữ liệu trường hợp có tính Lãi kế hoạch nhưng ko nhập liệu dữ liệu Lịch trả nợ dự kiến
    INSERT INTO #kq_BizDocPayment_Plan(BranchCode, BizDocId)
    SELECT BranchCode, BizDocId
    FROM #kq_BcTmpInterest_Plan AS Interest_Plan
    WHERE NOT EXISTS (SELECT *
                      FROM #kq_BizDocPayment_Plan AS Payment_Plan
                      WHERE Payment_Plan.BizDocId=Interest_Plan.BizDocId AND Payment_Plan.BranchCode=Interest_Plan.BranchCode)
    SELECT @_strExec='
    UPDATE pl
    SET '+@_strExec_Set+'
    FROM #kq_BizDocPayment_Plan           AS pl
        INNER JOIN #kq_BcTmpInterest_Plan AS inter
            ON pl.BizDocId = inter.BizDocId'
    EXEC(@_strExec);
    ;
    WITH cte_DebtDue AS (SELECT UserData0, ColName FROM #ColList WHERE Type IN (2)), cte_LoanInterest AS (SELECT UserData0, ColName FROM #ColList WHERE Type IN (3)), cte_TotalLiabilities AS (SELECT UserData0, ColName FROM #ColList WHERE Type IN (4))
    SELECT @_strExec_Set=STRING_AGG(CONCAT(total.ColName, '=', DebtDue.ColName, '+', LoanInterest.ColName), ','+CHAR(13))
    FROM cte_TotalLiabilities AS total
         LEFT JOIN cte_DebtDue AS DebtDue ON total.UserData0=DebtDue.UserData0
         LEFT JOIN cte_LoanInterest AS LoanInterest ON total.UserData0=LoanInterest.UserData0
    SELECT @_strExec='
    UPDATE pl
    SET '+@_strExec_Set+'
    FROM #kq_BizDocPayment_Plan           AS pl         '
    EXEC(@_strExec)
    UPDATE t
    SET CustomerCode=cus.code, CustomerName=cus.NAME, CustomerInfo=cus.code+' | '+cus.NAME
    FROM #BizDoc AS t
         INNER JOIN dbo.B20Customer AS cus(NOLOCK)ON t.CustomerId=cus.Id
    UPDATE t
    SET t.BranchInfo=dm.BranchCode+' | '+dm.BranchName, t.BranchName=dm.BranchName
    FROM #BizDoc AS t
         INNER JOIN dbo.B00Branch AS dm(NOLOCK)ON t.BranchCode=dm.BranchCode
    DECLARE @_ListCol_Max NVARCHAR(MAX) ='', @_ListCol_Sum NVARCHAR(MAX) =''
    UPDATE bc
    SET bc.Account=a.Account
    FROM #BizDoc AS bc
         OUTER APPLY(SELECT TOP(1)*
                     FROM #BizDocSubAccount AS bs
                     WHERE bc.BizDocId=bs.BizDocId
                     ORDER BY bs.EffectiveDate DESC) AS a
    UPDATE bc
    SET AccountName=IIF(bc.OProperty='LC', N'Nợ trả chậm', coa.name)
    FROM #BizDoc AS bc
         LEFT JOIN dbo.B20ChartOfAccount AS coa ON bc.Account=coa.Code
    SELECT @_ListCol_Max=STRING_AGG(CONVERT(VARCHAR(MAX), CONCAT('Max(BC.', name, ')', ' as  ', name)), ',')
    FROM tempdb.sys.columns AS tblout
    WHERE tblout.object_id=OBJECT_ID('tempdb..#BizDoc')AND scale=0 AND name NOT IN ('CustomerCode', 'AccountName')
    SELECT @_ListCol_Sum=STRING_AGG(CONVERT(VARCHAR(MAX), CONCAT('SUM(BC.', name, ')', ' as  ', name)), ',')
    FROM tempdb.sys.columns AS tblout
    WHERE tblout.object_id=OBJECT_ID('tempdb..#BizDoc')AND scale<>0

    --kq_BizDocPayment
    SELECT @_ListCol_Max=@_ListCol_Max+','+STRING_AGG(CONVERT(VARCHAR(MAX), CONCAT('Max(KQ.', name, ')', ' as  ', name)), ',')
    FROM tempdb.sys.columns AS tblout
    WHERE tblout.object_id=OBJECT_ID('tempdb..#kq_BizDocPayment')AND scale=0 AND name NOT IN ('CustomerCode', 'AccountName')
    SELECT @_ListCol_Sum=@_ListCol_Sum+','+STRING_AGG(CONVERT(VARCHAR(MAX), CONCAT('SUM(KQ.', name, ')', ' as  ', name)), ',')
    FROM tempdb.sys.columns AS tblout
    WHERE tblout.object_id=OBJECT_ID('tempdb..#kq_BizDocPayment')AND scale<>0

    --BizDocPayment_Plan
    SELECT @_ListCol_Max=@_ListCol_Max+','+STRING_AGG(CONVERT(VARCHAR(MAX), CONCAT('Max(kqplan.', name, ')', ' as  ', name)), ',')
    FROM tempdb.sys.columns AS tblout
    WHERE tblout.object_id=OBJECT_ID('tempdb..#kq_BizDocPayment_Plan')AND scale=0 AND name NOT IN ('BizDocId', 'CustomerId')
    SELECT @_ListCol_Sum=@_ListCol_Sum+','+STRING_AGG(CONVERT(VARCHAR(MAX), CONCAT('SUM(kqplan.', name, ')', ' as  ', name)), ',')
    FROM tempdb.sys.columns AS tblout
    WHERE tblout.object_id=OBJECT_ID('tempdb..#kq_BizDocPayment_Plan')AND scale<>0
    IF @_GroupBy_Cus=1 BEGIN
        SELECT @_strExec='
        SELECT bc.BranchCode,BC. CustomerCode,AccountName, '+@_ListCol_Max+','+@_ListCol_Sum+'
        FROM #BizDoc BC  
		LEFT JOIN #kq_BizDocPayment AS kq  ON bc.BizDocId = kq.BizDocId   AND BC.CustomerId =KQ.CustomerId
		LEFT JOIN #kq_BizDocPayment_Plan AS kqplan  ON bc.BizDocId = kqplan.BizDocId   AND BC.CustomerId =kqplan.CustomerId
        GROUP BY bc.BranchCode,BC.CustomerCode,AccountName
        ORDER BY bc.BranchCode,BC.CustomerCode,AccountName '
        EXECUTE(@_strExec)
    END
    ELSE
        SELECT bc.*, kq.*, kqplan.*
        FROM #BizDoc AS bc
             LEFT JOIN #kq_BizDocPayment AS kq ON bc.BizDocId=kq.BizDocId AND bc.CustomerId=kq.CustomerId
             LEFT JOIN #kq_BizDocPayment_Plan AS kqplan ON bc.BizDocId=kqplan.BizDocId AND bc.CustomerId=kqplan.CustomerId
        ORDER BY bc.BranchCode, bc.DueDate_Tt ASC, bc.BizDocId
    DROP TABLE IF EXISTS #BizDoc, #BizDocPayment, #BizDoc_DebitBiz2, #ColList, #kq_BizDocPayment
END
GO
GO
SET DATEFORMAT DMY
EXEC usp_Kth_LoanBalanceRepayment_test @_DocDate1='01/11/2026 00:00:00.000', @_DocDate2='12/11/2026 00:00:00.000', @_DocDatePlan2='31/12/2027 00:00:00.000', @_Account='341', @_TYPELC='0', @_nUserId=1213, @_LangId=0, @_CurrencyCode0='VND', @_BranchCode='I25'