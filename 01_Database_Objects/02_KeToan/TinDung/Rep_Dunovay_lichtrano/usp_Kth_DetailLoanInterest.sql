SET QUOTED_IDENTIFIER ON
SET ANSI_NULLS ON
GO
-- Coder: TINNT
-- Manager: TRUNGHT
-- Date: 12/2026
-- Description: Tính số lãi suất theo từng LoanContract
/*
TYPELC	0	Hợp đồng đi vay
TYPELC	1	Hợp đồng cho vay
TYPELC	2	Hợp đồng vay khác
*/
ALTER PROCEDURE dbo.usp_sys_ContractInterest_Calculate
    @_DocDate1 DATE = ''
  , @_DocDate2 DATE = ''
  , @_DocDatePlan2 DATE = ''
  , @_TYPELC CHAR(1) = '0'
  , @_GrossInterest TINYINT = 0
  , @_CurrencyCode0 VARCHAR(3) = N'VND'
  , @_TableName VARCHAR(64) = ''
  , @_nUserId INT = 4
  , @_LangId INT = 0
  , @_DataCode VARCHAR(8) = ''
AS
BEGIN
    SET NOCOUNT ON;
    IF OBJECT_ID('TempDb..#K_CtTmp0') IS NULL
       OR OBJECT_ID('TempDb..#K_CtQkTmp') IS NULL
       OR OBJECT_ID('TempDb..#BizDoc_Contract') IS NULL
        RETURN


    DROP TABLE IF EXISTS #CalculateInterestRate
    SELECT TOP 0
           bizRate.BizDocId
         , bizRate.EffectiveDate
         , bizRate.InterestRate
         , bizRate.InterestRate1
         , bizRate.Id
    INTO #CalculateInterestRate
    FROM dbo.B30BizDocInterestRate  AS bizRate
        INNER JOIN #BizDoc_Contract AS c
            ON bizRate.BizDocId = c.BizDocId
    WHERE bizRate.EffectiveDate <= @_DocDate2
    DECLARE @_Key NVARCHAR(MAX)
        = '  BizDocId IN (SELECT BizDocId FROM #BizDoc_Contract ) AND  EffectiveDate<= '''
          + CAST(@_DocDate2 AS NVARCHAR(11)) + ''''
    DECLARE @_BizDocInterestRate NVARCHAR(128) = REPLACE('B30BizDocInterestRate', '0', @_DataCode)
    EXECUTE dbo.usp_sys_Append @_TableSource = @_BizDocInterestRate
                             , @_TableDestination = '#CalculateInterestRate'
                             , @_Where_TableSource = @_Key
                             , @_Print_Exec = 0

    -- Tạo bảng lãi suất để cập nhật giá trị tính lãi
    DROP TABLE IF EXISTS #CalculateInterest
    CREATE TABLE #CalculateInterest
    (
        Id INT IDENTITY(1, 1) PRIMARY KEY
      , BizDocId VARCHAR(16)
      , Date1 DATE
      , Date2 DATE
      , OpeningAmount NUMERIC(18, 2)
            DEFAULT 0
      , IncreaseAmount NUMERIC(18, 2)
            DEFAULT 0
      , DecreaseAmount NUMERIC(18, 2)
            DEFAULT 0
      , ClosingAmount NUMERIC(18, 2)
            DEFAULT 0 -- 03/12/2025 TT99 VũLA xử lý lấy dữ liệu sang TMBCTC
      , OriginalOpeningAmount NUMERIC(18, 2)
            DEFAULT 0
      , OriginalIncreaseAmount NUMERIC(18, 2)
            DEFAULT 0
      , OriginalDecreaseAmount NUMERIC(18, 2)
            DEFAULT 0
      , OriginalClosingAmount NUMERIC(18, 2)
            DEFAULT 0
      , InterestRate NUMERIC(8, 4)
            DEFAULT 0 --07/07/2025: ThanhVM sửa kiểu dữ liệu theo bảng gốc B30BizDocInterestRate
      , NumberOfDaysInterest INT
            DEFAULT 0
      , DaysOfYear INT
            DEFAULT 0
      , InterestAmount NUMERIC(18, 2)
            DEFAULT 0 -- Dành cho HDTG
      , OriginalDecreaseAmountBeforeDue NUMERIC(18, 2)
            DEFAULT 0
      , InterestRate1 NUMERIC(8, 4)
            DEFAULT 0 --07/07/2025: ThanhVM sửa kiểu dữ liệu theo bảng gốc B30BizDocInterestRate
      , InterestAmount1 NUMERIC(18, 2)
            DEFAULT 0
      , InterestAmount2 NUMERIC(18, 2)
            DEFAULT 0
      , ClosingAmountDecrease NUMERIC(18, 2)
            DEFAULT 0
      , IsOpening TINYINT
      , IsClosing TINYINT
      , IsPlan INT
            DEFAULT 0
    )


    -- Số dư đầu kỳ
    DROP TABLE IF EXISTS #Contact_Opening;
    WITH Cte
    AS (
       --Lấy dữ liệu đầu kỳ openbizdoclc
       SELECT a.DocDate
            , a.BizDocId
            , IIF(@_TYPELC = '0', a.CreditAmount, a.DebitAmount)                 AS IncreaseAmount
            , IIF(@_TYPELC = '0', a.DebitAmount, a.CreditAmount)                 AS DecreaseAmount -- 03/12/2025 TT99 VũLA xử lý lấy dữ liệu sang TMBCTC
            , IIF(@_TYPELC = '0', a.OriginalCreditAmount, a.OriginalDebitAmount) AS OriginalIncreaseAmount
            , IIF(@_TYPELC = '0', a.OriginalDebitAmount, a.OriginalCreditAmount) AS OriginalDecreaseAmount
       FROM #K_CtQkTmp                 AS a
           INNER JOIN #BizDoc_Contract AS LC
               ON a.BizDocId = LC.BizDocId
       UNION ALL
       --lấy dữ liệu phát sinh
       SELECT a.DocDate
            , a.BizDocId
            , IIF(@_TYPELC = '0', a.CreditAmount, a.DebitAmount)                 AS IncreaseAmount
            , IIF(@_TYPELC = '0', a.DebitAmount, a.CreditAmount)                 AS DecreaseAmount -- 03/12/2025 TT99 VũLA xử lý lấy dữ liệu sang TMBCTC
            , IIF(@_TYPELC = '0', a.OriginalCreditAmount, a.OriginalDebitAmount) AS OriginalIncreaseAmount
            , IIF(@_TYPELC = '0', a.OriginalDebitAmount, a.OriginalCreditAmount) AS OriginalDecreaseAmount
       FROM #K_CtTmp0                  AS a
           INNER JOIN #BizDoc_Contract AS LC
               ON a.BizDocId = LC.BizDocId
       WHERE a.DocDate < @_DocDate1)
    SELECT Cte.BizDocId
         , MAX(Cte.DocDate)                                                                        AS DocDate
         , SUM(ISNULL(Cte.IncreaseAmount, 0)) - SUM(ISNULL(Cte.DecreaseAmount, 0))                 AS OpeningAmount -- 03/12/2025 TT99 VũLA xử lý lấy dữ liệu sang TMBCTC
         , SUM(ISNULL(Cte.OriginalIncreaseAmount, 0)) - SUM(ISNULL(Cte.OriginalDecreaseAmount, 0)) AS OriginalOpeningAmount
    INTO #Contact_Opening
    FROM Cte
    GROUP BY Cte.BizDocId


    UPDATE #Contact_Opening
    SET DocDate = @_DocDate1
    WHERE DocDate <> @_DocDate1

    -- Phát sinh trong kỳ
    DROP TABLE IF EXISTS #Contact_Incurred
    SELECT a.DocDate
         , a.BizDocId
         , IIF(@_TYPELC = '0', a.CreditAmount, a.DebitAmount)                 AS IncreaseAmount
         , IIF(@_TYPELC = '0', a.DebitAmount, a.CreditAmount)                 AS DecreaseAmount -- 03/12/2025 TT99 VũLA xử lý lấy dữ liệu sang TMBCTC
         , IIF(@_TYPELC = '0', a.OriginalCreditAmount, a.OriginalDebitAmount) AS OriginalIncreaseAmount
         , IIF(@_TYPELC = '0', a.OriginalDebitAmount, a.OriginalCreditAmount) AS OriginalDecreaseAmount
         , CAST(0 AS INT)                                                     AS IsPlan
    INTO #Contact_Incurred
    FROM #K_CtTmp0                  AS a
        INNER JOIN #BizDoc_Contract AS LC
            ON a.BizDocId = LC.BizDocId
    --AND a.Account LIKE LC.Account + '%'
    WHERE a.DocDate
    BETWEEN @_DocDate1 AND @_DocDate2

 

    --09-11-2026 bổ sung thêm dữ liệu Lịch trả nợ dự kiên
    INSERT INTO #Contact_Incurred
    (
        BizDocId
      , DocDate
      , OriginalDecreaseAmount
      , DecreaseAmount
      , OriginalIncreaseAmount
      , IncreaseAmount
      , IsPlan
    )
    SELECT BizDocId
         , EstimatedPaymentDate AS DocDate
         , OriginalAmount       AS OriginalDecreaseAmount
         , Amount               AS DecreaseAmount
         , 0
         , 0
         , 1
    FROM #BizDocPayment



    --SELECT * FROM #Contact_Opening RETURN

    -- Tổng hợp biến động tăng, giảm gốc và thay đổi lãi suất
    ;
    WITH Cte
    AS (SELECT BizDocId
             , DocDate
             , OpeningAmount
             , CAST(0 AS NUMERIC(18, 2)) AS IncreaseAmount
             , CAST(0 AS NUMERIC(18, 2)) AS DecreaseAmount
             , CAST(0 AS NUMERIC(8, 4))  AS InterestRate -- 03/12/2025 TT99 VũLA xử lý lấy dữ liệu sang TMBCTC
             , OriginalOpeningAmount
             , CAST(0 AS NUMERIC(18, 2)) AS OriginalIncreaseAmount
             , CAST(0 AS NUMERIC(18, 2)) AS OriginalDecreaseAmount
             , 0                         AS IsPlan
        FROM #Contact_Opening
        UNION ALL
        --Bảng lưu: Tiền phát sinh Tăng giảm Dư nợ 
        SELECT BizDocId
             , DocDate
             , 0
             , IncreaseAmount
             , DecreaseAmount
             , 0 -- 03/12/2025 TT99 VũLA xử lý lấy dữ liệu sang TMBCTC
             , 0
             , OriginalIncreaseAmount
             , OriginalDecreaseAmount
             , IsPlan
        FROM #Contact_Incurred
        UNION ALL
        SELECT BizDocId
             , EffectiveDate
             , 0
             , 0
             , 0
             , InterestRate
             , 0
             , 0
             , 0 -- 03/12/2025 TT99 VũLA xử lý lấy dữ liệu sang TMBCTC
             , 0 AS IsPlan
        FROM #CalculateInterestRate
        WHERE EffectiveDate
        BETWEEN @_DocDate1 AND @_DocDate2
        UNION ALL
        SELECT BizDocId
             , DueDate_Tt
             , 0
             , 0
             , 0
             , 0
             , 0
             , 0
             , 0 -- 03/12/2025 TT99 VũLA xử lý lấy dữ liệu sang TMBCTC
             , 0 AS IsPlan
        FROM #BizDoc_Contract
        WHERE DueDate_Tt
        BETWEEN @_DocDate1 AND @_DocDate2)
    INSERT INTO #CalculateInterest
    (
        BizDocId
      , Date1
      , Date2
      , OpeningAmount
      , IncreaseAmount
      , DecreaseAmount
      , DaysOfYear
      , InterestRate
      , ClosingAmount
      , IsOpening
      , IsClosing
      , OriginalOpeningAmount
      , OriginalIncreaseAmount
      , OriginalDecreaseAmount
      , OriginalClosingAmount
   
    ) -- 03/12/2025 TT99 VũLA xử lý lấy dữ liệu sang TMBCTC
    SELECT Cte.BizDocId
         , Cte.DocDate
         , ISNULL(DATEADD(DAY, -1, LEAD(Cte.DocDate) OVER (PARTITION BY Cte.BizDocId ORDER BY Cte.DocDate)), @_DocDate2)
         , SUM(Cte.OpeningAmount)          AS OpeningAmount
         , SUM(Cte.IncreaseAmount)         AS IncreaseAmount
         , SUM(Cte.DecreaseAmount)         AS DecreaseAmount
         , MAX(LC.DaysOfYear)
         , MAX(InterestRate)               AS InterestRate
         , SUM(SUM(Cte.OpeningAmount) + SUM(Cte.IncreaseAmount) - SUM(Cte.DecreaseAmount)) OVER (PARTITION BY Cte.BizDocId
                                                                                                 ORDER BY Cte.DocDate
                                                                                                 ROWS UNBOUNDED PRECEDING
                                                                                                )
         , IIF(ROW_NUMBER() OVER (PARTITION BY Cte.BizDocId ORDER BY Cte.DocDate) = 1, 1, 0)
         , IIF(DATEADD(DAY, -1, LEAD(Cte.DocDate) OVER (PARTITION BY Cte.BizDocId ORDER BY Cte.DocDate)) IS NULL, 1, 0) -- 03/12/2025 TT99 VũLA xử lý lấy dữ liệu sang TMBCTC
         , SUM(Cte.OriginalOpeningAmount)  AS OriginalOpeningAmount
         , SUM(Cte.OriginalIncreaseAmount) AS OriginalIncreaseAmount
         , SUM(Cte.OriginalDecreaseAmount) AS OriginalDecreaseAmount
         , SUM(SUM(Cte.OriginalOpeningAmount) + SUM(Cte.OriginalIncreaseAmount) - SUM(Cte.OriginalDecreaseAmount)) OVER (PARTITION BY Cte.BizDocId
                                                                                                                         ORDER BY Cte.DocDate
                                                                                                                         ROWS UNBOUNDED PRECEDING
                                                                                                                        )
    FROM Cte
        INNER JOIN #BizDoc_Contract AS LC
            ON Cte.BizDocId = LC.BizDocId
    GROUP BY Cte.BizDocId
           , Cte.DocDate

    UPDATE #CalculateInterest
    SET Date2 = IIF(Date2 < Date1, @_DocDatePlan2, Date2)


    --SELECT @_DocDatePlan2,IIF (Date2<Date1,@_DocDatePlan2,Date2), * FROM #CalculateInterest RETURN 


    UPDATE a
    SET OpeningAmount = a.ClosingAmount + a.DecreaseAmount - a.IncreaseAmount
      , InterestRate = ISNULL(tb.InterestRate, 0)
      , InterestRate1 = ISNULL(tb.InterestRate1, 0)
      , NumberOfDaysInterest = DATEDIFF(DAY, a.Date1, a.Date2) + 1 -- 03/12/2025 TT99 VũLA xử lý lấy dữ liệu sang TMBCTC
      , OriginalOpeningAmount = a.OriginalClosingAmount + a.OriginalDecreaseAmount - a.OriginalIncreaseAmount
    FROM #CalculateInterest AS a
        OUTER APPLY
    (
        SELECT TOP 1
               i.InterestRate
             , i.InterestRate1
        FROM #CalculateInterestRate AS i
        WHERE i.BizDocId = a.BizDocId
              AND i.EffectiveDate <= a.Date1
        ORDER BY i.EffectiveDate DESC
    )                       AS tb


    UPDATE #CalculateInterest
    SET InterestAmount = OriginalClosingAmount * InterestRate * NumberOfDaysInterest
                         / IIF(ISNULL(DaysOfYear, 0) = 0, 365, DaysOfYear)
    DECLARE @_OriginalClosingAmount  NUMERIC(18, 2)
          , @_BizDocId               VARCHAR(16)
          , @_DecreaseDate           DATE
          , @_OriginalDecreaseAmount NUMERIC(18, 2)

    --IF @_TYPELC = '0'
    BEGIN
        -- Phát sinh giảm
        DROP TABLE IF EXISTS #Decrease;
        WITH Cte
        AS (SELECT a.DocDate
                 , a.BizDocId
                 , IIF(@_TYPELC = '0', a.OriginalDebitAmount, a.OriginalCreditAmount) AS DecreaseAmount
            FROM #K_CtTmp0                  AS a
                INNER JOIN #BizDoc_Contract AS LC
                    ON a.BizDocId = LC.BizDocId
            WHERE IIF(@_TYPELC = '0', a.DebitAmount, a.CreditAmount) > 0
            UNION ALL
            SELECT a.DocDate
                 , a.BizDocId
                 , IIF(@_TYPELC = '0', a.OriginalDebitAmount, a.OriginalCreditAmount) AS DecreaseAmount
            FROM #K_CtQkTmp                 AS a
                INNER JOIN #BizDoc_Contract AS LC
                    ON a.BizDocId = LC.BizDocId
            WHERE IIF(@_TYPELC = '0', a.DebitAmount, a.CreditAmount) > 0)
        SELECT DocDate
             , BizDocId
             , SUM(DecreaseAmount) AS DecreaseAmount
        INTO #Decrease
        FROM Cte
        GROUP BY DocDate
               , BizDocId
        DROP TABLE IF EXISTS #ContractDecrease
        SELECT a.BizDocId
        INTO #ContractDecrease
        FROM #Decrease                  AS a
            INNER JOIN #BizDoc_Contract AS c
                ON a.BizDocId = c.BizDocId
        WHERE a.DocDate < c.DueDate_TT
        GROUP BY a.BizDocId

        --SELECT * FROM #BizDoc_Contract RETURN 

        --SELECT * FROM #Decrease RETURN 

        WHILE EXISTS (SELECT * FROM #ContractDecrease)
        BEGIN
            SELECT TOP (1)
                   @_BizDocId = BizDocId
            FROM #ContractDecrease
            ORDER BY BizDocId ASC

            DELETE #ContractDecrease
            WHERE BizDocId = @_BizDocId

            WHILE EXISTS (SELECT * FROM #Decrease WHERE BizDocId = @_BizDocId)
            BEGIN

                SELECT TOP (1)
                       @_DecreaseDate           = DocDate
                     , @_OriginalDecreaseAmount = ISNULL(DecreaseAmount, 0)
                FROM #Decrease
                WHERE BizDocId = @_BizDocId
                ORDER BY DocDate ASC

                --SELECT @_DecreaseDate,@_OriginalDecreaseAmount

                DELETE #Decrease
                WHERE BizDocId = @_BizDocId
                      AND DocDate = @_DecreaseDate

                --SELECT ClosingAmountDecrease + @_OriginalDecreaseAmount 
                --FROM #CalculateInterest  WHERE Date2 < @_DecreaseDate AND BizDocId = @_BizDocId

                UPDATE #CalculateInterest
                SET ClosingAmountDecrease = IIF(
                                                ClosingAmountDecrease + @_OriginalDecreaseAmount > OriginalClosingAmount
                                              , OriginalClosingAmount
                                              , ClosingAmountDecrease + @_OriginalDecreaseAmount)
                WHERE Date2 < @_DecreaseDate
                      AND BizDocId = @_BizDocId

            --SELECT * FROM #CalculateInterest

            END
        END




        UPDATE #CalculateInterest
        SET InterestAmount1 = tb.ClosingAmountDecrease * tb.InterestRate * tb.NumberOfDaysInterest
                              / IIF(ISNULL(tb.DaysOfYear, 0) = 0, 365, tb.DaysOfYear)
          , InterestAmount2 = tb.ClosingAmountDecrease * tb.InterestRate1 * tb.NumberOfDaysInterest
                              / IIF(ISNULL(tb.DaysOfYear, 0) = 0, 365, tb.DaysOfYear)
          , OriginalDecreaseAmountBeforeDue = tb.ClosingAmountDecrease
        FROM #CalculateInterest         AS tb
            INNER JOIN #BizDoc_Contract AS c
                ON tb.BizDocId = c.BizDocId
        WHERE tb.Date2 < c.DueDate_TT


        IF ISNULL(@_GrossInterest, 0) = 1
        BEGIN
            WITH Cte
            AS (SELECT a.BizDocId
                     , SUM(a.InterestAmount - a.InterestAmount1 + a.InterestAmount2) AS GrossInterest
                FROM #CalculateInterest         AS a
                    INNER JOIN #BizDoc_Contract AS b
                        ON a.BizDocId = b.BizDocId
                WHERE a.Date1 < b.DueDate_Tt
                GROUP BY a.BizDocId)
            UPDATE #CalculateInterest
            SET OriginalIncreaseAmount = a.OriginalIncreaseAmount + Cte.GrossInterest
            FROM #CalculateInterest         AS a
                INNER JOIN #BizDoc_Contract AS b
                    ON a.BizDocId = b.BizDocId
                INNER JOIN Cte
                    ON Cte.BizDocId = a.BizDocId
            WHERE a.Date1 = b.DueDate_Tt
                  AND a.OriginalClosingAmount <> 0
        END


        SELECT @_OriginalClosingAmount = 0

        -- 03/12/2025 TT99 VũLA xử lý lấy dữ liệu sang TMBCTC
        UPDATE #CalculateInterest
        SET @_OriginalClosingAmount=OriginalClosingAmount = IIF(IsOpening = 1
                                                                , OriginalOpeningAmount
                                                                , ISNULL(@_OriginalClosingAmount, 0))
                                                            + OriginalIncreaseAmount - OriginalDecreaseAmount;

        UPDATE #CalculateInterest
        SET OriginalOpeningAmount = a.OriginalClosingAmount + a.OriginalDecreaseAmount - a.OriginalIncreaseAmount
          , InterestAmount = a.OriginalClosingAmount * a.InterestRate * a.NumberOfDaysInterest
                             / IIF(ISNULL(a.DaysOfYear, 0) = 0, 365, a.DaysOfYear)
        FROM #CalculateInterest         AS a
            INNER JOIN #BizDoc_Contract AS b
                ON a.BizDocId = b.BizDocId
        WHERE a.Date1 >= b.DueDate_Tt


    END

	UPDATE  #CalculateInterest SET IsPlan	 = 1 FROM #CalculateInterest c INNER	 JOIN #BizDocPayment bd ON c.Date1 = bd.EstimatedPaymentDate WHERE Date1 IS NOT NULL 
	and Date1 IN (SELECT EstimatedPaymentDate FROM #BizDocPayment )


    IF ISNULL(@_TableName, '') <> ''
        EXECUTE dbo.usp_sys_Append @_TableSource = '#CalculateInterest'
                                 , @_TableDestination = @_TableName


    DROP TABLE IF EXISTS #CalculateInterestRate
                       , #CalculateInterest
                       , #Contact_Incurred
                       , #Contact_Opening
                       , #ContractDecrease
                       , #Decrease
END
GO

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