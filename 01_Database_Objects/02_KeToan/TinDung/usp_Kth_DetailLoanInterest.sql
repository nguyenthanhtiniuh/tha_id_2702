-- Coder: TINNT
-- Manager: TRUNGHT
-- =============================================
ALTER PROCEDURE dbo.usp_Kth_DetailLoanInterest 
    @_DocDate1 DATE = '' OUTPUT
  , @_DocDate2 DATE = ''
  , @_DocDatePlan2 DATE = '2027-12-31'
  , @_Account VARCHAR(24) = '341'
  , @_BizDocId_LC UniqueKeyType = ''
  , @_Id INT = NULL
  , @_TYPELC CHAR(1) = '0'
  , @_nUserId AS INT = 0
  , @_LangId INT = 0
  , @_CurrencyCode0 VARCHAR(3) = 'VND'
  , @_CurrencyCode VARCHAR(3) = 'VND' OUTPUT
  , @_BranchCode VARCHAR(3) = 'A01'
  , @_IsCheckInterestAmount BIT = 0
  , @_IsGetPlan INT = 0
  , @_TableName NVARCHAR(256) = ''
AS
BEGIN
    SET NOCOUNT ON
    SET @_nUserId = dbo.ufn_sys_GetValueFromAppName('UserId', @_nUserId)
    SET @_BranchCode = dbo.ufn_sys_GetValueFromAppName('BranchCode', @_BranchCode)

    DECLARE @_SOMONTHDocDate2 DATE = dbo.ufn_sys_StartOfMonth(@_DocDate2)

    DECLARE @_EOMONTHDocDate2 DATE = EOMONTH(@_DocDate2)

    SELECT @_DocDatePlan2 = EOMONTH(@_DocDatePlan2)

    SELECT @_DocDate1 = IIF(ISNULL(@_DocDate1, '') = '', dbo.ufn_sys_StartOfMonth(GETDATE()), @_DocDate1)

    DECLARE @_Ngay_Bd_Ht_Ct DATE = dbo.ufn_B00FiscalYear_GetStartedUsingDate(@_BranchCode)

    DECLARE @_Ngay_Bd_Ht_Ct0 DATE           = DATEADD(DAY, -1, @_Ngay_Bd_Ht_Ct)
          , @_DataCode       VARCHAR(8)     = ''
          , @_MoneyType      NUMERIC(18, 2) = 0
          , @_strExec        NVARCHAR(MAX)  = ''
    SELECT @_DataCode = DataCode
    FROM dbo.B00Branch
    WHERE BranchCode = @_BranchCode

    IF ISNULL(@_BizDocId_LC, '') = ''
       AND (ISNULL(@_Id, 0) <> 0)
    BEGIN

        SELECT @_strExec = '
        SELECT TOP 1
               @_BizDocId_LC = BizDocId
        FROM B3' + @_DataCode + 'BizDoc
        WHERE Id = ' + CAST(@_Id AS VARCHAR(24)) + ''
        --EXEC (@_strExec)

        EXECUTE sys.sp_executesql @_strExec
                                , N'@_BizDocId_LC VARCHAR(16) OUTPUT'
                                , @_BizDocId_LC = @_BizDocId_LC OUTPUT
    END

    -- Ngày bắt đầu sử dụng chương trình  
    DECLARE @_Key NVARCHAR(MAX) = N'(Account LIKE ''' + RTRIM(@_Account) + N'%'')'
    DECLARE @_Key2  NVARCHAR(MAX) = @_Key
          , @_KeyLk NVARCHAR(MAX) = @_Key
          , @_KeyCd VARCHAR(MAX)  = ''
    IF @_BizDocId_LC <> ''
        SELECT @_Key2  = @_Key2 + N' AND (BizDocId_LC = ''' + RTRIM(@_BizDocId_LC) + N''')'
             , @_Key   = @_Key + N' AND (BizDocId = ''' + RTRIM(@_BizDocId_LC) + N''')'
             , @_KeyLk = @_KeyLk + N' AND (BizDocId_LC = ''' + RTRIM(@_BizDocId_LC) + N''')'
    ELSE
        SELECT @_KeyLk
                     = @_KeyLk + N' AND BizDocId_LC IN (SELECT BizDocId FROM #BizDoc_Contract) AND (BizDocId_LC <> N'''')' -- Lấy số dư theo chi tiết
             , @_Key = @_Key + N' AND (LoanContractType = ''0'')'
    DROP TABLE IF EXISTS #BcTmp
    CREATE TABLE #BcTmp
    (
        BizDocId VARCHAR(16)
      , BranchCode VARCHAR(3)
      , Date1 DATE
      , Date2 DATE
      , DocDate DATE
      , OpeningAmount NUMERIC(18, 2)
            DEFAULT 0
      , OriginalIncreaseAmount NUMERIC(18, 2)
            DEFAULT 0
      , OriginalDecreaseAmount NUMERIC(18, 2)
            DEFAULT 0
      , InterestRate NUMERIC(8, 6)
            DEFAULT 0
      , ClosingAmount NUMERIC(18, 2)
            DEFAULT 0
      , NumberOfDaysInterest INT
            DEFAULT 0
      , DaysOfYear INT
            DEFAULT 0
      , InterestAmount FLOAT
            DEFAULT 0
      , IsOpening TINYINT
      , IsClosing TINYINT
      , _FormatStyleKey NVARCHAR(64)
      , BuiltinOrder INT
      , CustomerId INT
      , Id INT
      , CustomerCode VARCHAR(24)
            DEFAULT ''
      , CustomerName NVARCHAR(256)
            DEFAULT ''
      , DocNo NVARCHAR(128)
      , DocCode NVARCHAR(4)
      , ExplorerCommandKey VARCHAR(24)
      , IsPlan INT
            DEFAULT 0
    )

    EXECUTE dbo.usp_sys_DefaultTable @_Table = '#BcTmp'

    DROP TABLE IF EXISTS #BizDoc_Contract
    SELECT TOP (0)
           BranchCode
         , Id
         , BizDocId
         , DocDate
         , CurrencyCode
         , ExchangeRate
         , Amount              AS LoanAmount
         , OriginalAmount      AS LoanOriginalAmount
         , Account
         , CAST(0 AS SMALLINT) AS DueDate
         , CAST(NULL AS DATE)  AS DueDate_Tt
         , CAST(0 AS BIT)      AS IsCalculated
         , CAST(0 AS INT)      AS DaysOfYear
    INTO #BizDoc_Contract
    FROM dbo.B00CtTmp
    EXECUTE dbo.usp_B30BizDoc_LoanContract_GetData @_Date1 = ''
                                                 , @_Date2 = @_DocDate2
                                                 , @_Key = @_Key
                                                 , @_CtTmp = N'#BizDoc_Contract'
                                                 , @_nUserId = @_nUserId
                                                 , @_LangId = @_LangId
                                                 , @_BranchCode = @_BranchCode
                                                 , @_CurrencyCode0 = @_CurrencyCode0

    DROP TABLE IF EXISTS #K_CtTmp0
    SELECT TOP (0)
           CAST(NULL AS DATE)  AS DocDate
         , DocNo
         , DocCode
         , BizDocId
         , BizDocId            AS BizDocId_LC
         , CustomerId
         , Account
         , CurrencyCode
         , DebitAmount
         , CreditAmount
         , OriginalDebitAmount
         , OriginalCreditAmount
         , RowId
    INTO #K_CtTmp0
    FROM dbo.B00CtTmp

    EXECUTE dbo.usp_B30GeneralLedger_GetData @_DocDate1 = @_Ngay_Bd_Ht_Ct0
                                           , @_DocDate2 = @_DocDate2
                                           , @_Key1 = N''
                                           , @_Key2 = @_Key2
                                           , @_CtTmp = N'#K_CtTmp0'
                                           , @_nUserId = @_nUserId
                                           , @_LangId = @_LangId
                                           , @_BranchCode = @_BranchCode
                                           , @_CurrencyCode0 = @_CurrencyCode0
                                           , @_PrintExec = 0

    --SELECT * FROM #K_CtTmp0 RETURN 

    UPDATE #K_CtTmp0
    SET BizDocId = BizDocId_LC

    UPDATE #K_CtTmp0
    SET DebitAmount = IIF(tb.CurrencyCode = c.CurrencyCode, ISNULL(tb.OriginalDebitAmount, 0), 0)
      , CreditAmount = IIF(tb.CurrencyCode = c.CurrencyCode, ISNULL(tb.OriginalCreditAmount, 0), 0)
    FROM #K_CtTmp0                       AS tb
        LEFT OUTER JOIN #BizDoc_Contract AS c
            ON tb.BizDocId = c.BizDocId
    WHERE c.CurrencyCode <> @_CurrencyCode0

    DELETE #K_CtTmp0
    WHERE ABS(DebitAmount) + ABS(CreditAmount) = 0

    UPDATE #K_CtTmp0
    SET OriginalDebitAmount = IIF(CurrencyCode = @_CurrencyCode0, DebitAmount, OriginalDebitAmount)

    UPDATE #K_CtTmp0
    SET OriginalCreditAmount = IIF(CurrencyCode = @_CurrencyCode0, CreditAmount, OriginalCreditAmount)
    CREATE CLUSTERED INDEX idx ON dbo.#K_CtTmp0 (BizDocId, DocDate)

    -- Lấy phát sinh quá khứ làm PS tăng + Giảm
    DROP TABLE IF EXISTS #K_CtQkTmp
    SELECT TOP (0)
           Account
         , BizDocId
         , BizDocId            AS BizDocId_LC
         , DocDate
         , CurrencyCode
         , DebitAmount
         , CreditAmount
         , OriginalDebitAmount
         , OriginalCreditAmount
    INTO #K_CtQkTmp
    FROM dbo.B00CtTmp
    EXECUTE dbo.usp_sys_DefaultTable N'#K_CtQkTmp'

    --2026-10-23 thêm hàm lấy dữ liệu đầu kỳ khế ước vay
    BEGIN
        DROP TABLE IF EXISTS #OpenBiz
        SELECT TOP (0)
               Account
             , CustomerId
             , CustomerId0
             , BizDocId
             , DocCode
             , DocDate
             , BizDocId       AS BizDocId_LC
             , BizDocId       AS BizDocId_CR
             , BizDocId       AS BizDocId_C1
             , BizDocId       AS BizDocId_C2
             , BizDocId       AS BizDocId_DA
             , BranchCode
             , Amount         AS DebitBiz1
             , Amount         AS CreditBiz1
             , OriginalAmount AS OriginalDebitBiz1
             , OriginalAmount AS OriginalCreditBiz1
             , Stt
             , RowId
             , ProductId
             , ProductCatgId
             , @_MoneyType    AS DebitAmount
             , @_MoneyType    AS CreditAmount
             , @_MoneyType    AS OriginalDebitAmount
             , @_MoneyType    AS OriginalCreditAmount
        INTO #OpenBiz
        FROM dbo.B00CtTmp
        EXECUTE dbo.usp_sys_DefaultTable @_Table = '#OpenBiz'
        SELECT @_KeyCd = N' AND ( EXISTS ( SELECT * FROM #BizDoc_Contract c WHERE sc.BizDocId = c.BizDocId ) ) '
             , @_Key2
                       = @_Key2
                         + N' AND ( EXISTS ( SELECT * FROM #BizDoc_Contract c WHERE sc.BizDocId_LC = c.BizDocId ) )
						 AND ( NOT EXISTS ( SELECT * FROM #K_CtTmp0 ctt WHERE sc.RowId = ctt.RowId ) )'

        EXECUTE dbo.usp_B30OpenBizDoc_GetData_ToCalculateInterest @_DocDate0 = @_DocDate1
                                                                , @_Key = @_KeyCd
                                                                , @_Key2 = @_Key2
                                                                , @_CtTmp = N'#OpenBiz'
                                                                , @_nUserId = @_nUserId
                                                                , @_LangId = @_LangId
                                                                , @_BranchCode = @_BranchCode
                                                                , @_CurrencyCode0 = @_CurrencyCode0
                                                                , @_PrintExec = 0

        UPDATE #OpenBiz
        SET DebitAmount = DebitBiz1
          , CreditAmount = CreditBiz1
          , OriginalDebitAmount = OriginalDebitBiz1
          , OriginalCreditAmount = OriginalCreditBiz1
          , DocDate = IIF(ISNULL(DocDate, '') = '', @_Ngay_Bd_Ht_Ct, DocDate)
        EXEC dbo.usp_sys_Append @_TableSource = '#OpenBiz'        -- nvarchar(128)
                              , @_TableDestination = '#K_CtQkTmp' -- nvarchar(128)

    END

    UPDATE #K_CtQkTmp
    SET BizDocId = BizDocId_LC
    WHERE ISNULL(BizDocId, '') = ''

    UPDATE #K_CtQkTmp
    SET DebitAmount = tb.OriginalDebitAmount
      , CreditAmount = tb.OriginalCreditAmount
    FROM #K_CtQkTmp                      AS tb
        LEFT OUTER JOIN #BizDoc_Contract AS c
            ON tb.BizDocId_LC = c.BizDocId
    WHERE c.CurrencyCode <> @_CurrencyCode0


    BEGIN
        SELECT @_Key2 = N'   ( EXISTS ( SELECT * FROM #BizDoc_Contract c WHERE sc.BizDocId = c.BizDocId ) ) '

        DROP TABLE IF EXISTS #BizDocPayment
        SELECT TOP (0)
               CAST(0 AS INT) AS Id
             , DocCode
             , BizDocId
             , BranchCode
             , IsActive
             , DocNo
             , DocInfo
             , PostGL
             , RowId
             , Description
             , CurrencyCode
             , EstimatedPaymentDate
             , OriginalAmount
             , Amount
             , OriginalPaid
             , PaymentPercent
             , Paid
             , BuiltinOrder
             , DocDate
             , CustomerId
        INTO #BizDocPayment
        FROM vB30BizDocPayment_GetData
        EXECUTE dbo.usp_sys_DefaultTable @_Table = '#BizDocPayment';
        EXECUTE dbo.usp_BizDoc_GetData @_DocDate1 = @_DocDate2
                                     , @_DocDate2 = @_DocDatePlan2
                                     , @_UsingDateKey = 1
                                     , @_DateCol = 'EstimatedPaymentDate'
                                     , @_Key = @_Key2
                                     , @_CtTmp = N'#BizDocPayment'
                                     , @_nUserId = @_nUserId
                                     , @_LangId = @_LangId
                                     , @_BizDocName = 'dbo.vB30BizDocPayment_GetData'
                                     , @_BranchCode = @_BranchCode
                                     , @_PrintExec = 0;

        IF @_IsGetPlan = 1
           AND @_BizDocId_LC <> ''
        BEGIN

            DECLARE @_MINEstimatedPaymentDate DATE;
            DECLARE @_MAXEstimatedPaymentDate DATE;

            ;WITH cte
            AS (SELECT MIN(EstimatedPaymentDate) AS MINEstimatedPaymentDate
                     , MAX(EstimatedPaymentDate) AS MAXEstimatedPaymentDate
                FROM #BizDocPayment)
            SELECT @_MINEstimatedPaymentDate = MINEstimatedPaymentDate
                 , @_MAXEstimatedPaymentDate = MAXEstimatedPaymentDate
            FROM cte;


            ;WITH m
            AS (SELECT DATEFROMPARTS(YEAR(@_MINEstimatedPaymentDate), MONTH(@_MINEstimatedPaymentDate), 25) AS DocDate
                UNION ALL
                SELECT DATEADD(MONTH, 1, m.DocDate)
                FROM m
                WHERE m.DocDate < DATEFROMPARTS(YEAR(@_MAXEstimatedPaymentDate), MONTH(@_MAXEstimatedPaymentDate), 1))
            INSERT INTO #BizDocPayment
            (
                EstimatedPaymentDate
              , BizDocId
              , BranchCode
              , IsActive
            )
            SELECT DocDate
                 , @_BizDocId_LC
                 , @_BranchCode
                 , 1
            FROM m
            WHERE m.DocDate NOT IN
                  (
                      SELECT EstimatedPaymentDate FROM #BizDocPayment
                  )


        END

    END

    EXECUTE dbo.usp_sys_ContractInterest_Calculate @_DocDate1 = @_DocDate1
                                                 , @_DocDate2 = @_DocDate2
                                                 , @_DocDatePlan2 = @_DocDatePlan2
                                                 , @_TYPELC = @_TYPELC
                                                 , @_CurrencyCode0 = @_CurrencyCode0
                                                 , @_nUserId = @_nUserId
                                                 , @_TableName = '#BcTmp'
                                                 , @_LangId = @_LangId
                                                 , @_DataCode = @_DataCode
    DELETE #BcTmp
    WHERE ABS(OpeningAmount) + ABS(OriginalIncreaseAmount) + ABS(OriginalDecreaseAmount) + ABS(ClosingAmount)
          + ABS(InterestAmount) = 0

    UPDATE #BcTmp
    SET NumberOfDaysInterest = 0
      , DaysOfYear = 0
      , InterestRate = 0
    WHERE ISNULL(ClosingAmount, 0) = 0

    INSERT INTO #BcTmp
    (
        BizDocId
      , Date1
      , Date2
      , OpeningAmount
      , OriginalIncreaseAmount
      , OriginalDecreaseAmount
      , ClosingAmount
      , InterestAmount
      , _FormatStyleKey
      , BuiltinOrder
    )
    SELECT BizDocId
         , NULL
         , NULL
         , 0
         , SUM(OriginalIncreaseAmount)
         , SUM(OriginalDecreaseAmount)
         , 0
         , SUM(InterestAmount)
         , 'BOLDYCOLOR'
         , 1
    FROM #BcTmp
    GROUP BY BizDocId

    SELECT @_strExec
        = '
		UPDATE #BcTmp
	SET CustomerId = biz.CustomerId
	, DocNo = biz.DocNo
	, DocDate = biz.DocDate
	, DocCode = biz.DocCode
	, Id = biz.Id
	FROM #BcTmp ctmp INNER JOIN dbo.B3' + @_DataCode + 'BizDoc biz
	ON ctmp.BizDocId = biz.BizDocId '
    EXECUTE sys.sp_executesql @_strExec

    UPDATE #BcTmp
    SET CustomerCode = cus.code
      , CustomerName = cus.NAME
    FROM #BcTmp                    AS t
        INNER JOIN dbo.B20Customer AS cus
            ON t.CustomerId = cus.Id

    UPDATE #BcTmp
    SET ExplorerCommandKey = cus.ExplorerCommandKey
    FROM #BcTmp                AS t
        INNER JOIN dbo.B00DmCt AS cus
            ON t.DocCode = cus.Ma_Ct

    --2026-10-27 nếu ko còn tính tiền lãi => thì xóa luôn

    IF ISNULL(@_IsCheckInterestAmount, 0) = 1
    BEGIN

        DELETE #BcTmp
        WHERE BizDocId IN
              (
                  SELECT BizDocId
                  FROM #BcTmp
                  WHERE BuiltinOrder = 0
                        AND
                        (
                            ISNULL(ClosingAmount, 0) = 0
                            AND InterestAmount = 0
                        )
              )

    END

    IF ISNULL(@_TableName, '') <> ''
    BEGIN
        EXECUTE dbo.usp_sys_Append @_TableSource = '#BcTmp'
                                 , @_TableDestination = @_TableName
                                 , @_Where_TableSource = ' '
                                 --, @_Where_TableSource = ' IsPlan = 1 '
                                 , @_AllowNullValue = NULL
                                 , @_InsertIntersectColumn = NULL
                                 , @_ColumnList = NULL
                                 , @_Print_Exec = 1
        RETURN
    END

    SELECT *
    FROM #BcTmp
    WHERE InterestAmount <> 0
          OR ClosingAmount <> 0
    ORDER BY DocDate
           , BizDocId
           , BuiltinOrder ASC

    DROP TABLE IF EXISTS #OpenBiz
                       , #K_CtQkTmp
                       , #K_CtTmp0
                       , #BizDoc_Contract
                       , #BcTmp
END
GO


SET DATEFORMAT DMY
EXEC usp_Kth_DetailLoanInterest_test @_DocDate1 = '01/11/2026 00:00:00.000'
                              , @_DocDate2 = '30/11/2026 00:00:00.000'
                              , @_DocDatePlan2 = '31/12/2027 00:00:00.000'
                              , @_BizDocId_LC = 'I112229590LC'
                              , @_TYPELC = '0'
                              , @_nUserId = 1213
                              , @_LangId = 0
                              , @_CurrencyCode0 = 'VND'
                              , @_CurrencyCode = 'VND'
                              , @_BranchCode = 'I25'
                              , @_IsCheckInterestAmount = True
                              , @_IsGetPlan = 1