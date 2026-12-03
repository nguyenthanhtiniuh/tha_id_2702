SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
/*
--Báo cáo lợi nhuận gộp theo sản phẩm, theo nhóm, theo dòng
--Gross profit report by product, by group, by line
*/
CREATE OR ALTER PROCEDURE dbo.usp_Gross_profit_report_byproduct_bygroup_byline_test 
    @_DocDate1 DATE = NULL
  , @_DocDate2 DATE = NULL
  , @_DocDatePlan2 DATE = NULL
  , @_MESGroupCode_List VARCHAR(512) = '' --17-05-20226 lay doanh thu thuan
  , @_Account_511 NVARCHAR(2000) = '511,521'
  , @_Account_632 NVARCHAR(2000) = '632'
  , @_ExcludeCrspAccount VARCHAR(2000) = '911'
  , @_CrspAccount VARCHAR(2000) = '521'
  , @_BranchCode NVARCHAR(24) = ''
  , @_nUserId INT = 0
  , @_LangId INT = 0
  , @_CurrencyCode0 CHAR(3) = 'VND'
  , @_IsRound INT = 0
  , @_LAYOUT_XML NVARCHAR(MAX) = '' OUTPUT
  , @_DefinitionTableName NVARCHAR(32) = N'B10BusinessPlanPNDetail'
  , @_RepId1 VARCHAR(16) = 'I040000057'
  , @_RepId2 VARCHAR(16) = 'I020000005'
  , @_StrTime VARCHAR(MAX) = '' OUTPUT
  , @_FORMCOMMANDNAME VARCHAR(MAX) = '' OUTPUT
  , @_M_BranchFollowRevenueByBizdoc NVARCHAR(128) = 'I24'
  , @_IsGetPlan INT = 0
  , @_Type_REP_RevenuePlanPN NVARCHAR(128) = 'ProductLine'
  , @_BranchReportId INT = NULL
  , @_BranchCode1 NVARCHAR(128) = ''
AS
BEGIN
    SET NOCOUNT ON
    -- ========================================================
    -- 1. KHỞI TẠO BIẾN VÀ CẤU TRÚC BÁO CÁO
    -- ========================================================
    DECLARE @_Time1           DATETIME      = GETDATE()
          , @_nl              CHAR(1)       = CHAR(13)
          , @_Num_Round       INT           = IIF(@_IsRound = 1, 1000000, 1)
          , @_Key             NVARCHAR(MAX) = N''
          , @_DataCode_Branch VARCHAR(4)    = '' --varchar	8
    DECLARE @DebugStepTime DATETIME      = GETDATE()
          , @_Step         NVARCHAR(2000)
          , @_DebugMsg     NVARCHAR(256) = N''
    DECLARE @_MoneyType    AS dbo.MoneyType = 0
          , @_QuantityType dbo.QuantityType = 0
          , @_TINYINTType  TINYINT          = NULL
          , @_INTType      INT              = NULL
          , @_CodeType     VARCHAR(24)      = ''
          , @_BizDocIdType VARCHAR(16)      = ''
          , @_NameType     NVARCHAR(256)    = N''
          , @_UnitType     NVARCHAR(8)      = N''
          , @_StrExec      NVARCHAR(256)    = N''
    IF @_Account_511 <> ''
    BEGIN
        SET @_Key += N'(' + N'(Account LIKE ''' + REPLACE(@_Account_511, ',', '%'') OR (Account LIKE ''') + N'%'')'
                     + N')'
    END
    IF @_ExcludeCrspAccount <> ''
    BEGIN
        SET @_Key += N' AND ' + N'(' + N'(CrspAccount NOT LIKE '''
                     + REPLACE(@_ExcludeCrspAccount, ',', '%'') AND (CrspAccount NOT LIKE ''') + N'%'')' + N')'
    END
    IF @_CrspAccount <> ''
    BEGIN
        SET @_Key += N'OR (' + N'  (CrspAccount LIKE ''' + REPLACE(@_CrspAccount, ',', '%'') OR (CrspAccount LIKE ''')
                     + N'%'')' + N')'
    END
    IF LTRIM(RTRIM(@_MESGroupCode_List)) <> N''
        SET @_Key
            = @_Key
              + N' AND CustomerId IN (  
       SELECT Id FROM dbo.B20Customer WITH (NOLOCK)  
       WHERE MESGroupCode IN (''' + REPLACE(REPLACE(LTRIM(RTRIM(@_MESGroupCode_List)), N' ', N''), N',', N''',''')
              + N'''))'
    DECLARE @_Key_TableSource VARCHAR(MAX) = 'Stt = ''' + @_RepId1 + ''' AND IsPrint = 1'
    DROP TABLE IF EXISTS #tblTmp1
    SELECT TOP (0)
           IDENTITY(INT, 1, 1)             AS Id
         , ParentId
         , IsGroup
         , IsPrint
         , BuiltinOrder
         , Stt
         , No_Order
         , ItemSide
         , ExpenditureType
         , VarKey
         , VarValue
         , VarKey_Exclude
         , VarValue_Exclude
         , ItemLevel
         , Description
         , Account
         , CrspAccount
         , ParentItemNo
         , CAST(CHAR(128) AS VARCHAR(128)) AS ItemNo
         , ItemType
         , Formula
         , _FormatStyleKey
         , Key_Where
         , Key_Where_Ext
         , Key_Where_Exclude
         , IsActive
         , Loai_Ps
         , Remark
         , CAST(CHAR(3) AS VARCHAR(3))     AS BranchCode
    INTO #tblTmp1
    FROM dbo.B10BusinessPlanPNDetail
    EXEC dbo.usp_sys_CreateTable @_Table = '#tblTmp1'
                               , @_BaseTable = @_DefinitionTableName
    DROP TABLE IF EXISTS #tblTmp1_Branch
    SELECT TOP (0)
           Id
         , ParentId
         , IsGroup
         , IsPrint
         , BuiltinOrder
         , Stt
         , No_Order
         , ItemSide
         , ExpenditureType
         , VarKey
         , VarValue
         , VarKey_Exclude
         , VarValue_Exclude
         , ItemLevel
         , Description
         , Account
         , CrspAccount
         , ParentItemNo
         , CAST(CHAR(128) AS VARCHAR(128)) AS ItemNo
         , ItemType
         , Formula
         , _FormatStyleKey
         , Key_Where
         , Key_Where_Ext
         , Key_Where_Exclude
         , IsActive
         , Loai_Ps
         , Remark
         , CAST(CHAR(3) AS VARCHAR(3))     AS BranchCode
    INTO #tblTmp1_Branch
    FROM dbo.B10BusinessPlanPNDetail
    EXEC dbo.usp_sys_CreateTable @_Table = '#tblTmp1_Branch'
                               , @_BaseTable = @_DefinitionTableName
    DECLARE @_BranchList TABLE
    (
        BranchCode1 VARCHAR(24)
      , BranchName1 NVARCHAR(256)
      , BranchCode VARCHAR(3)
      , BranchName NVARCHAR(256)
      , DataCode_Branch VARCHAR(8)
      , _Scan INT
            DEFAULT 0
    )
    IF @_BranchCode = 'I00'
       AND @_BranchCode1 <> ''
    BEGIN
        INSERT INTO @_BranchList
        (
            BranchCode1
          , BranchName1
          , BranchCode
          , BranchName
          , DataCode_Branch
        )
        SELECT BranchCode1
             , BranchName1
             , BranchCode
             , BranchName
             , DataCode
        FROM dbo.ufn_B00BrConsolidation_GetChildTable(@_BranchCode1, '')
    END
    ELSE
    BEGIN
        INSERT INTO @_BranchList
        (
            BranchCode1
          , BranchName1
          , BranchCode
          , BranchName
          , DataCode_Branch
        )
        SELECT BranchCode1
             , BranchName1
             , BranchCode
             , BranchName
             , DataCode
        FROM dbo.ufn_B00BrConsolidation_GetChildTable('', @_BranchCode)
    END
    DECLARE @_Ma_DvcsFilter NVARCHAR(24) = N''
    DECLARE @_BranchName_DvcsFilter NVARCHAR(256) = N''
    WHILE EXISTS (SELECT 1 FROM @_BranchList WHERE _Scan = 0)
    BEGIN
        SELECT TOP (1)
               @_Ma_DvcsFilter         = BranchCode
             , @_BranchName_DvcsFilter = BranchName
        FROM @_BranchList
        WHERE _Scan = 0
        ORDER BY BranchCode
        TRUNCATE TABLE #tblTmp1_Branch
        EXEC dbo.usp_sys_Append @_TableSource = @_DefinitionTableName
                              , @_TableDestination = '#tblTmp1_Branch'
                              , @_Where_TableSource = @_Key_TableSource
        UPDATE #tblTmp1_Branch
        SET BranchCode = @_Ma_DvcsFilter
          , Description = IIF(ItemNo = '00Branch', @_Ma_DvcsFilter + ' - ' + @_BranchName_DvcsFilter, Description)
          , ItemNo = IIF(ItemNo <> '0Branch1', ItemNo + @_Ma_DvcsFilter, ItemNo);
        ;
        WITH cte
        AS (SELECT b.ItemNo
                 , Formula
            --,a.*
            FROM #tblTmp1_Branch AS b
            WHERE Formula <> '')
           , cteb
        AS (SELECT b.ItemNo
                 , a.ItemNo_New
            FROM cte AS b
                CROSS APPLY
            (
                SELECT ss.value + @_Ma_DvcsFilter AS ItemNo_New
                FROM STRING_SPLIT(b.Formula, '+') AS ss
            )        AS a )
        UPDATE br
        SET Formula = c.Formula_New
        FROM #tblTmp1_Branch AS br
            INNER JOIN
            (
                SELECT cteb.ItemNo
                     , STRING_AGG(cteb.ItemNo_New, '+') AS Formula_New
                FROM cteb
                GROUP BY cteb.ItemNo
            )                AS c
                ON c.ItemNo = br.ItemNo
        EXEC dbo.usp_sys_Append @_TableSource = '#tblTmp1_Branch'
                              , @_TableDestination = '#tblTmp1'
        UPDATE @_BranchList
        SET _Scan = 1
        WHERE BranchCode = @_Ma_DvcsFilter
    END
    SELECT @_Key_TableSource = 'Stt = ''' + @_RepId2 + ''' AND IsPrint = 1'
    DROP TABLE IF EXISTS #tblTmp2
    SELECT TOP (0)
           *
    INTO #tblTmp2
    FROM dbo.B10BusinessPlanPNDetail
    EXEC dbo.usp_sys_CreateTable @_Table = '#tblTmp2'
                               , @_BaseTable = @_DefinitionTableName
    EXEC dbo.usp_sys_Append @_TableSource = @_DefinitionTableName
                          , @_TableDestination = '#tblTmp2'
                          , @_Where_TableSource = @_Key_TableSource
    IF OBJECT_ID('tempdb..#ColList') IS NOT NULL
        DROP TABLE #ColList
    SELECT TOP (0)
           Tt
         , M_DocDate1
         , M_DocDate2
         , Y_DocDate
         , ColName
         , UserData0
         , Row_0_VN
         , Row_0_EN
         , UserData1
         , Row_1_VN
         , Row_1_EN
         , _TextAlign
         , _Width
         , _Format
         , _ForeColor
         , _BackColor
         , Type
         , BuiltinOrder1
    INTO #ColList
    FROM dbo.B00ColList;
    INSERT INTO #ColList
    EXEC dbo.usp_GenerateReportHeader_ActualPlan_Final @_DocDate1 = @_DocDate1
                                                     , @_DocDate2 = @_DocDate2
                                                     , @_LAYOUT_XML = @_LAYOUT_XML OUTPUT
                                                     , @_DocDatePlan2 = @_DocDatePlan2
                                                     , @_IsGetPlan = @_IsGetPlan
    SELECT @_Step = N' Start: Khởi tạo dữ liệu cơ bản & GenKey xong.'
    EXEC dbo.usp_sys_CheckDebugTime @_StepName = @_Step
                                  , @_DebugStepTime = @DebugStepTime OUTPUT
    -- ========================================================
    DROP TABLE IF EXISTS #CtTmpGeneralLedger
    SELECT TOP (0)
           CAST(NULL AS INT) AS Id
         , vbgl.BranchCode
         , vbgl.DocDate
         , vbgl.DocNo
         , vbgl.Description
         , vbgl.DocGroup
         , vbgl.DocCode
         , vbgl.CustomerId
         , vbgl.CustomerId0
         , vbgl.Stt
         , vbgl.RowId
         , vbgl.CurrencyCode
         , vbgl.Account
         , vbgl.CrspAccount
         , vbgl.OriginalAmount
         , vbgl.Amount
         , @_QuantityType    AS Quantity
         , @_MoneyType       AS DebitAmount
         , @_MoneyType       AS CreditAmount
         , @_MoneyType       AS OriginalDebitAmount
         , @_MoneyType       AS OriginalCreditAmount
         , @_CodeType        AS CreditAccount
         , @_CodeType        AS DebitAccount      --
         , @_MoneyType       AS No_Co
         , @_MoneyType       AS Co_No             --
         , @_TINYINTType     AS M_DocDate
         , @_INTType         AS Y_DocDate         --
         , @_CodeType        AS MESGroupCode
         , @_CodeType        AS Type
         , @_CodeType        AS Thang             --
         , CAST(NULL AS INT) AS ItemId
         , @_CodeType        AS ItemCode
         , @_NameType        AS ItemName
         , @_CodeType        AS ItemType
         , @_UnitType        AS Unit
         , @_CodeType        AS CustomerCode
         , @_NameType        AS CustomerName
         , @_BizDocIdType    AS BizDocId_C2
         , CAST(NULL AS INT) AS ProductId
         , @_CodeType        AS ProductCode
         , @_NameType        AS ProductName
         , @_INTType         AS ProductLevelId    /* Nhóm sp HN1*/
         , @_INTType         AS ProductClassId    /*Nhóm sp HN2*/
         , @_INTType         AS ProductGroupId    /*Nhóm sp*/
         , @_INTType         AS ProductLineId     /*Dòng sp*/
         , @_CodeType        AS ExpenditureType
         , @_MoneyType       AS Value_
         , @_NameType        AS ProductDescription
         , @_INTType         AS dataaggregationId /*Dòng tổng hợp*/
    INTO #CtTmpGeneralLedger
    FROM dbo.B00CtTmp AS vbgl
    UPDATE @_BranchList
    SET _Scan = 0
    WHILE EXISTS (SELECT 1 FROM @_BranchList WHERE _Scan = 0)
    BEGIN
        SELECT TOP (1)
               @_Ma_DvcsFilter         = BranchCode
             , @_BranchName_DvcsFilter = BranchName
        FROM @_BranchList
        WHERE _Scan = 0
        ORDER BY BranchCode
        EXEC dbo.usp_B30GeneralLedger_GetData @_DocDate1 = @_DocDate1
                                            , @_DocDate2 = @_DocDate2
                                            , @_Key1 = @_Key
                                            , @_Key2 = ''
                                            , @_CtTmp = N'#CtTmpGeneralLedger'
                                            , @_nUserId = @_nUserId
                                            , @_LangId = @_LangId
                                            , @_BranchCode = @_Ma_DvcsFilter
                                            , @_CurrencyCode0 = @_CurrencyCode0
                                            , @_PrintExec = 1
        UPDATE @_BranchList
        SET _Scan = 1
        WHERE BranchCode = @_Ma_DvcsFilter
        UPDATE #CtTmpGeneralLedger
        SET ExpenditureType = 'DT'
        WHERE ExpenditureType = ''
    END

	--chỉ lấy mã sp cho doanh thu
    UPDATE C
    SET C.ProductId = inf.ProductId
    FROM #CtTmpGeneralLedger   AS C
        INNER JOIN b20iteminfo AS inf
            ON C.ItemId = inf.ItemId

    DECLARE @_Key_GV NVARCHAR(MAX) = ''
    BEGIN
        DROP TABLE IF EXISTS #ZGV
        SELECT TOP (0)
               CAST(NULL AS INT) AS Id
             , CAST(NULL AS INT) AS ParentId
             , BranchCode
             , DocDate                                /*dau phieu*/
             , Stt
             , RowId
             , CAST(NULL AS INT) AS ItemId
             , @_CodeType        AS ItemCode
             , @_NameType        AS ItemName
             , ProductId
             , @_CodeType        AS ProductCode
             , @_NameType        AS ProductName
             , StageId
             , Amount
             , DebitAccount
             , CreditAccount
             , DebitAmount
             , CreditAmount
             , CostFactorId                           --Giá vốn phân rã
             , @_MoneyType       AS ZAmount
             , @_MoneyType       AS ZAmount2          -- là phân rã
             , @_INTType         AS ProductLineId
             , @_INTType         AS ProductGroupId
             , @_INTType         AS ProductClassId
             , @_INTType         AS ProductLevelId
             , @_CodeType        AS ExpenditureType
             , @_CodeType        AS Thang
             , @_MoneyType       AS Value_
             , @_INTType         AS dataaggregationId /*Dòng tổng hợp*/
        INTO #ZGV
        FROM dbo.B00CtTmp
        SET @_Key_GV = '   (DebitAmount <> 0 OR	CreditAmount <> 0)';
        IF @_Account_632 <> ''
        BEGIN
            SET @_Key_GV += N' AND (' + N'(Account LIKE ''' + REPLACE(@_Account_632, ',', '%'') OR (Account LIKE ''')
                            + N'%'')' + N')'
        END
        IF @_ExcludeCrspAccount <> ''
        BEGIN
            SET @_Key_GV += N' AND ' + N'(' + N'(CrspAccount NOT LIKE '''
                            + REPLACE(@_ExcludeCrspAccount, ',', '%'') AND (CrspAccount NOT LIKE ''') + N'%'')' + N')'
        END
        EXEC dbo.usp_B30ZQTCostFactorStage_GetData @_DocDate1 = @_DocDate1
                                                 , @_DocDate2 = @_DocDate2
                                                 , @_UsingDateKey = 1
                                                 , @_DateCol = 'sc.DocDate'
                                                 , @_CtTmp = '#ZGV'
                                                 , @_BranchCode = @_BranchCode
                                                 , @_BizDocName = 'vB30ZQTCostFactorStage'
                                                 , @_PrintExec = 1
                                                 , @_BranchReportId = @_BranchReportId;

         

        UPDATE #ZGV
        SET ExpenditureType = 'GV'
          , Value_ = ISNULL(ZAmount, 0) + ISNULL(ZAmount2, 0)
        FROM #ZGV AS sta
        EXEC dbo.usp_sys_Append @_TableSource = '#ZGV'
                              , @_TableDestination = '#CtTmpGeneralLedger'
    END
    UPDATE #CtTmpGeneralLedger
    SET ProductLineId = NULL
      , ProductGroupId = NULL
      , ProductClassId = NULL
      , ProductLevelId = NULL





    EXEC dbo.usp_sys_Update_Col_By_List_Cats @_CtTmp = '#CtTmpGeneralLedger'
                                           , @_List_Cats = 'Product'
                                           , @_SetString_Other = ',kq.ProductLevelId = Product.ProductLevelId,kq.ProductClassId = Product.ProductClassId,kq.ProductGroupId = Product.ProductGroupId,kq.ProductLineId =  Product.ProductLineId ,kq.Unit = Product.Unit'
    SELECT @_Step = N' Bước 4. Xong Update các trường Code,Name theo danh mục cho bảng #CtTmpGeneralLedger'
    EXEC dbo.usp_sys_CheckDebugTime @_StepName = @_Step
                                  , @_DebugStepTime = @DebugStepTime OUTPUT
    UPDATE #CtTmpGeneralLedger
    SET dataaggregationId = CASE
                                WHEN @_Type_REP_RevenuePlanPN = 'Product' THEN
                                    ProductId
                                WHEN @_Type_REP_RevenuePlanPN = 'ProductLine' THEN
                                    ProductLineId
                                WHEN @_Type_REP_RevenuePlanPN = 'ProductGroup' THEN
                                    ProductGroupId
                                WHEN @_Type_REP_RevenuePlanPN = 'ProductClass' THEN
                                    ProductClassId
                                WHEN @_Type_REP_RevenuePlanPN = 'ProductLevel' THEN
                                    ProductLevelId
                            END
    UPDATE #CtTmpGeneralLedger
    SET M_DocDate = MONTH(DocDate)
      , Y_DocDate = YEAR(DocDate)
    UPDATE #CtTmpGeneralLedger
    SET Thang = cl.ColName
    FROM #CtTmpGeneralLedger AS ge
        INNER JOIN #ColList  AS cl
            ON ge.M_DocDate = cl.Tt
               AND cl.Type = '0'
    BEGIN
        DROP TABLE IF EXISTS #tbl_Gross_Process
        SELECT DISTINCT
               a.dataaggregationId
             , @_MoneyType  AS Value_DT
             , @_MoneyType  AS Value_GV
             , @_MoneyType  AS Value_
             , 'LN'         AS ExpenditureType
             , @_BranchCode AS BranchCode
             , Thang
        INTO #tbl_Gross_Process
        FROM
        (
            SELECT DISTINCT
                   dataaggregationId
                 , Thang
            FROM #CtTmpGeneralLedger
            WHERE ExpenditureType = 'DT'
            UNION
            SELECT DISTINCT
                   dataaggregationId
                 , Thang
            FROM #CtTmpGeneralLedger
            WHERE ExpenditureType = 'GV'
        ) AS a
        --DT
        ;
        WITH cte_dt
        AS (SELECT GE.CreditAmount - GE.DebitAmount AS Value_DT
                 , GE.dataaggregationId
                 , Thang
            FROM #CtTmpGeneralLedger AS GE
            WHERE ExpenditureType = 'DT')
           , cte_dt_summer
        AS (SELECT cte_dt.dataaggregationId
                 , cte_dt.Thang
                 , SUM(cte_dt.Value_DT) AS Value_DT
            FROM cte_dt
            GROUP BY cte_dt.dataaggregationId
                   , cte_dt.Thang)
        UPDATE #tbl_Gross_Process
        SET Value_DT = ISNULL(dt.Value_DT, 0)
        FROM #tbl_Gross_Process     AS t
            LEFT JOIN cte_dt_summer AS dt
                ON ISNULL(t.dataaggregationId, 0) = ISNULL(dt.dataaggregationId, 0)
                   AND t.Thang = dt.Thang
        --GV
        ;
        WITH cte
        AS (SELECT SUM(GE.Value_) AS Value_GV
                 , GE.dataaggregationId
                 , GE.Thang
            FROM #CtTmpGeneralLedger AS GE
            WHERE ExpenditureType = 'GV'
            GROUP BY GE.dataaggregationId
                   , GE.Thang)
        UPDATE #tbl_Gross_Process
        SET Value_GV = ISNULL(gv.Value_GV, 0)
        FROM #tbl_Gross_Process AS t
            LEFT JOIN cte       AS gv
                ON ISNULL(t.dataaggregationId, 0) = ISNULL(gv.dataaggregationId, 0)
                   AND t.Thang = gv.Thang
        UPDATE #tbl_Gross_Process
        SET Value_ = ISNULL(Value_DT, 0) - ISNULL(Value_GV, 0)
        EXEC dbo.usp_sys_Append @_TableSource = '#tbl_Gross_Process'
                              , @_TableDestination = '#CtTmpGeneralLedger'
    END
    UPDATE #CtTmpGeneralLedger
    SET CustomerId = CustomerId0
      , Quantity = IIF(DocGroup = 2, Quantity, -Quantity)
    UPDATE C
    SET C.ProductCode = pro.code
      , C.ProductName = pro.name
    FROM #CtTmpGeneralLedger AS C
        LEFT JOIN b20product AS pro
            ON C.ProductId = pro.Id
    UPDATE #CtTmpGeneralLedger
    SET Type = 'ACTUAL'
      , No_Co = ge.DebitAmount - ge.CreditAmount
      , Co_No = ge.CreditAmount - ge.DebitAmount
      , Value_ = IIF(Value_ = 0, ge.CreditAmount - ge.DebitAmount, Value_)
    FROM #CtTmpGeneralLedger AS ge
    SELECT @_Step = N' Bước 1: Lấy xong dữ liệu sổ cái.'
    EXEC dbo.usp_sys_CheckDebugTime @_StepName = @_Step
                                  , @_DebugStepTime = @DebugStepTime OUTPUT
    DECLARE @_BrowField       NVARCHAR(MAX) = N''
          , @_query           NVARCHAR(MAX) = N''
          , @_bang            VARCHAR(256)
          , @_agg_col         VARCHAR(256)
          , @_on_rows         VARCHAR(256)
          , @_query_ColList   NVARCHAR(MAX) = N' SELECT  ColName FROM #ColList  '
          , @_on_cols_ColList NVARCHAR(MAX) = N'ColName'
    DECLARE @_ColName_Total NVARCHAR(128) =
            (
                SELECT TOP (1) ColName FROM #ColList WHERE Tt = 0 ORDER BY Tt ASC
            )
    -- ========================================================    
    -- 6. XỬ LÝ PIVOT DỮ LIỆU CHO BẢNG  #kq_DoanhThu_Thanhtien
    -- ========================================================								 
    DROP TABLE IF EXISTS #kq_DoanhThu_Thanhtien
    CREATE TABLE #kq_DoanhThu_Thanhtien
    (
        BranchCode1 NVARCHAR(256)
      , BranchCode NVARCHAR(256)
      , Id INT
      , ProductLevelId INT
      , ProductLevelCode NVARCHAR(24)
      , ProductLevelName NVARCHAR(512)
      , ProductClassId INT
      , ProductClassCode NVARCHAR(24)
      , ProductClassName NVARCHAR(512)
      , ProductGroupId INT
      , ProductGroupCode NVARCHAR(24)
      , ProductGroupName NVARCHAR(512)
      , ProductLineId INT
      , ProductLineCode NVARCHAR(24)
      , ProductLineName NVARCHAR(512)
      --
      , ItemId INT
      , ProductId INT
      , ProductCode NVARCHAR(512)
      , ProductDescription NVARCHAR(512)
      , MESGroupCode VARCHAR(24)
      --
      , dataaggregationId INT
      ---
      , ParentId INT
      , IsGroup INT
      , IsPrint INT
            DEFAULT 1
      --cột dựng cây
      , Id_Tree INT IDENTITY
      , ParentId_Tree INT
      , IsGroup_Tree INT
            DEFAULT 0
      , Id_Rep INT
      , _GroupOrder NVARCHAR(48)
      --
      , ItemNo VARCHAR(24)
      , Formula VARCHAR(MAX)
      , ItemLevel INT
            DEFAULT 9
      , ExpenditureType VARCHAR(24)
    )
    SELECT @_query   = N'SELECT * FROM #CtTmpGeneralLedger  WHERE ExpenditureType<> '''' '
         , @_agg_col = 'ISNULL(Value_,0)'
         , @_bang    = '#kq_DoanhThu_Thanhtien'
         , @_on_rows = 'BranchCode,ExpenditureType,ProductDescription'
    IF @_Type_REP_RevenuePlanPN <> ''
    BEGIN
        SELECT @_on_rows = @_on_rows + ',dataaggregationId'
    END
    DECLARE @_jsonData NVARCHAR(MAX) =
            (
                SELECT * FROM #ColList AS cl FOR JSON AUTO
            );

    EXEC dbo.usp_pivot_KHTC_Final @query_ColList = @_query_ColList
                                , @on_cols_ColList = @_on_cols_ColList
                                , @_ColName_Total = @_ColName_Total
                                , @query = @_query
                                , @on_rows = @_on_rows
                                , @on_cols = 'Thang'
                                , @agg_func = 'SUM'
                                , @agg_col = @_agg_col
                                , @bang = @_bang
                                , @brow_str = @_BrowField
                                , @_PrintExec = 0
                                , @_jsonData = @_jsonData
                                , @_DocDate2 = @_DocDate2




    UPDATE #kq_DoanhThu_Thanhtien
    SET ProductId = IIF(@_Type_REP_RevenuePlanPN = 'Product', dataaggregationId, ProductId)
    UPDATE #kq_DoanhThu_Thanhtien
    SET ProductGroupId = IIF(@_Type_REP_RevenuePlanPN = 'ProductGroup', dataaggregationId, ProductGroupId)
    UPDATE #kq_DoanhThu_Thanhtien
    SET ProductLineId = IIF(@_Type_REP_RevenuePlanPN = 'ProductLine', dataaggregationId, ProductLineId)
    UPDATE #kq_DoanhThu_Thanhtien
    SET ProductClassId = IIF(@_Type_REP_RevenuePlanPN = 'ProductClass', dataaggregationId, ProductClassId)
    UPDATE #kq_DoanhThu_Thanhtien
    SET ProductLevelId = IIF(@_Type_REP_RevenuePlanPN = 'ProductClass', dataaggregationId, ProductClassId)

    IF @_Type_REP_RevenuePlanPN = 'Product'
        UPDATE dt
        SET ProductGroupId = pro.ProductGroupId
          , ProductLineId = pro.ProductLineId
          , ProductClassId = pro.ProductClassId
          , ProductLevelId = pro.ProductLevelId
        FROM #kq_DoanhThu_Thanhtien AS dt
            INNER JOIN b20product   AS pro (NOLOCK)
                ON dt.ProductId = pro.Id

    EXEC dbo.usp_sys_Update_Col_By_List_Cats @_CtTmp = '#kq_DoanhThu_Thanhtien'
                                           , @_List_Cats = 'ProductGroup'
    EXEC dbo.usp_sys_Update_Col_By_List_Cats @_CtTmp = '#kq_DoanhThu_Thanhtien'
                                           , @_List_Cats = 'ProductLine'
    EXEC dbo.usp_sys_Update_Col_By_List_Cats @_CtTmp = '#kq_DoanhThu_Thanhtien'
                                           , @_List_Cats = 'ProductClass'
    EXEC dbo.usp_sys_Update_Col_By_List_Cats @_CtTmp = '#kq_DoanhThu_Thanhtien'
                                           , @_List_Cats = 'ProductLevel'


    SELECT @_StrExec
        = N'UPDATE kq
		 SET kq.ProductDescription = dm.Name,
			kq.ProductCode = ISNULL(dm.Code,N'''')
		 FROM #kq_DoanhThu_Thanhtien kq LEFT JOIN dbo.B20' + @_Type_REP_RevenuePlanPN
          + N' AS dm ON kq.dataaggregationId = dm.Id'
    EXEC (@_StrExec)

    CREATE CLUSTERED INDEX IX_Rank_kq_DoanhThu_Thanhtien
    ON #kq_DoanhThu_Thanhtien (BranchCode)
    SELECT @_Step = N' Bước 6. Xử lý xong dữ liệu bảng (#kq_DoanhThu_Thanhtien)'
    EXEC dbo.usp_sys_CheckDebugTime @_StepName = @_Step
                                  , @_DebugStepTime = @DebugStepTime OUTPUT
    -- ========================================================    
    -- 7. XỬ LÝ dựng cây cho bảng (#kq_DoanhThu_SanLuong)
    -- ========================================================		
    DECLARE @tabl TABLE
    (
        Id_Tree INT
      , ParentId_Tree INT
      , IsGroup_Tree INT
      , Id_Rep INT
      , ItemNo VARCHAR(128)
            DEFAULT ''
    )
    -- ========================================================    
    -- 8. XỬ LÝ dựng cây cho bảng (#kq_DoanhThu_Thanhtien)
    -- ========================================================	
    BEGIN
        INSERT INTO #kq_DoanhThu_Thanhtien
        (
            BranchCode
          , IsGroup
          , ParentId_Tree
          , IsGroup_Tree
          , Id_Rep
          , ProductDescription
          , IsPrint
          , ItemNo
          , Formula
          , ItemLevel
          , ExpenditureType
        )
        OUTPUT Inserted.Id_Tree
             , Inserted.ParentId_Tree
             , Inserted.IsGroup_Tree
             , Inserted.Id_Rep
             , Inserted.ItemNo
        INTO @tabl
        (
            Id_Tree
          , ParentId_Tree
          , IsGroup_Tree
          , Id_Rep
          , ItemNo
        )
        SELECT t.BranchCode
             , 1
             , -1
             , 1
             , t.Id           AS Id_Rep
             , Description
             , IsPrint
             , t.ItemNo
             , Formula
             , ItemLevel
             , ExpenditureType
        FROM #tblTmp1 AS t
        ORDER BY BuiltinOrder ASC
        UPDATE ctt
        SET ctt.ParentId_Tree = IIF(ISNULL(ctt.ParentId_Tree, 0) <> -1, tblcus.Id_Tree, ctt.ParentId_Tree)
        FROM #kq_DoanhThu_Thanhtien AS ctt
            INNER JOIN
            (
                SELECT c.Id_Tree
                     , t.VarKey
                     , t.VarValue
                     , t.BranchCode
                     , t.ExpenditureType
                FROM #tblTmp1        AS t
                    INNER JOIN @tabl AS c
                        ON c.Id_Rep IS NOT NULL
                           AND t.Id = c.Id_Rep
            )                       AS tblcus
                ON PATINDEX('%,' + TRIM((ctt.ExpenditureType)) + ',%', ',' + tblcus.ExpenditureType + ',') <> 0
                   AND ctt.BranchCode = tblcus.BranchCode
        EXEC dbo.usp_sys_Update_GroupOrder @_TableName = '#kq_DoanhThu_Thanhtien'
        SELECT @_Step = N' Bước 8. Kết thúc Xử lý dựng cây cho bảng (#kq_DoanhThu_Thanhtien)'
        EXEC dbo.usp_sys_CheckDebugTime @_StepName = @_Step
                                      , @_DebugStepTime = @DebugStepTime OUTPUT
    END
    UPDATE #kq_DoanhThu_Thanhtien
    SET Id = Id_Tree
    BEGIN
        DECLARE @_LAYOUT_XML1 NVARCHAR(MAX) = N''
        SELECT @_LAYOUT_XML1 = @_LAYOUT_XML
        BEGIN
            DECLARE @_CalSum VARCHAR(MAX) = ''
            SELECT @_CalSum = STRING_AGG(ColName, ',')
            FROM #ColList
            SELECT *
            FROM #kq_DoanhThu_Thanhtien AS kdtt
            WHERE kdtt.IsPrint = 1
            ORDER BY kdtt._GroupOrder ASC
                   , kdtt.ProductDescription ASC
            -- ========================================================    
            -- 10. Bắt đầu XỬ LÝ LAYOUT
            -- ========================================================	
            SET @_LAYOUT_XML
                = N'<panelReporter>' + @_nl + N'   <Controls> ' + @_nl + N'			'    + CONCAT(@_LAYOUT_XML1, '')
                  + @_nl + N'   </Controls> ' + @_nl + N'</panelReporter>' + @_nl
        END
        SELECT @_Step = N' Bước 10. Kết thúc Xử lý LAYOUT'
        EXEC dbo.usp_sys_CheckDebugTime @_StepName = @_Step
                                      , @_DebugStepTime = @DebugStepTime OUTPUT
    END
    SET @_StrTime = RTRIM(LTRIM(dbo.ufn_sys_StrExcuteTime(@_Time1, GETDATE())))
    SET @_DebugMsg
        = N'--- TỔNG THỜI GIAN CHẠY SP: ' + CAST(DATEDIFF(ms, @_Time1, GETDATE()) AS VARCHAR) + N' ms ---' + @_nl
          + N'--- TỔNG THỜI GIAN CHẠY SP: ' + CAST(DATEDIFF(ss, @_Time1, GETDATE()) AS VARCHAR) + N' ss ---'
    PRINT @_DebugMsg
    DROP TABLE IF EXISTS #CtTmpGeneralLedger
                       , #kq_DoanhThu_Thanhtien
                       , #CtTmp
                       , #ColList
                       , #FinPlan
                       , #tblTmp1
                       , #tblTmp2
END
GO


SET DATEFORMAT DMY
EXEC usp_Gross_profit_report_byproduct_bygroup_byline_test @_DocDate1 = '01/10/2026 00:00:00.000'
                                                         , @_DocDate2 = '31/10/2026 00:00:00.000'
                                                         , @_Account_511 = '511,521'
                                                         , @_Account_632 = '632'
                                                         , @_BranchCode = 'I04'
                                                         , @_nUserId = 1213
                                                         , @_LangId = 0
                                                         , @_CurrencyCode0 = 'VND'
                                                         , @_IsRound = 0
                                                         , @_RepId1 = 'I040000071'
                                                         , @_StrTime = '00:00:06'
                                                         , @_IsGetPlan = 0
                                                         , @_Type_REP_RevenuePlanPN = 'Product'