USE B10THACOIDACC
GO

CREATE OR ALTER PROC usp_GetAssetSummaryB10
    @_LstBranchCodeB10 NVARCHAR(MAX) = 'I01'
  , @_DocDate1 DATE = ''
  , @_DocDate2 DATE = ''
  , @_StrTime NVARCHAR(128) = NULL OUTPUT
AS
BEGIN
    SET NOCOUNT ON

    DECLARE @_Time1 DATETIME = GETUTCDATE()
          , @_Time2 DATETIME

    --Biến global khởi tạo => áp dụng toàn phạm vi 
    --DECLARE @_StartDocDate DATE = DATEFROMPARTS(YEAR(GETDATE()), '01', '01')



    -- => Nhập mã đơn vị  
    DROP TABLE IF EXISTS #T_Dvcs_B10
    SELECT BranchCode
    INTO #T_Dvcs_B10
    FROM dbo.B00Branch
    WHERE BranchCode IN
          (
              SELECT * FROM STRING_SPLIT(@_LstBranchCodeB10, ',')
          )



    WHILE EXISTS (SELECT * FROM #T_Dvcs_B10)
    BEGIN

        DROP TABLE IF EXISTS #T_Date;
        WITH cte
        AS (SELECT EOMONTH(@_DocDate1) AS DocDate
            UNION ALL
            SELECT EOMONTH(DATEADD(MONTH, 1, DocDate))
            FROM cte
            WHERE EOMONTH(DATEADD(MONTH, 1, DocDate)) <= EOMONTH(@_DocDate2))
        SELECT DocDate
        INTO #T_Date
        FROM cte
        OPTION (MAXRECURSION 0);



        --chỉ lấy dữ liệu tới tháng trước tháng hiện tại
        DELETE #T_Date
        WHERE DocDate >= EOMONTH(GETDATE())

        --Biển scope => tùy chỉnh trong vòng lặp
        DECLARE @_DocDate1_Filter DATE = ''
        DECLARE @_DocDate2_Filter DATE = ''
        DECLARE @_DocDate_Filter    DATE = ''
              , @_BranchCode_Filter NVARCHAR(3)

        SELECT TOP (1)
               @_BranchCode_Filter = BranchCode
        FROM #T_Dvcs_B10
        ORDER BY BranchCode ASC

        DROP TABLE IF EXISTS #temptable
        CREATE TABLE #temptable
        (
            Id INT
          , DataSourceVer NVARCHAR(24)
          , CreatedAt SMALLDATETIME
          , DocDate1 DATE
          , DocDate2 DATE
        )

        WHILE EXISTS (SELECT * FROM #T_Date)
        BEGIN

            SELECT @_DocDate_Filter = ''
            SELECT TOP (1)
                   @_DocDate_Filter = DocDate
            FROM #T_Date
            ORDER BY DocDate ASC

            SELECT @_DocDate2_Filter = EOMONTH(@_DocDate_Filter)
            SELECT @_DocDate1_Filter = DATEFROMPARTS(YEAR(@_DocDate2_Filter), MONTH(@_DocDate2_Filter), '01')


            SET DATEFORMAT DMY
            EXEC usp_Tth_AssetSummaryTable @_DocDate1 = @_DocDate1_Filter
                                         , @_DocDate2 = @_DocDate2_Filter
                                         , @_ShownIncreaseDeprColumn = 0
                                         , @_GroupByExprs = ''
                                         , @_nUserId = 1213
                                         , @_LangId = 0
                                         , @_BranchCode = @_BranchCode_Filter
                                         , @_CurrencyCode0 = 'VND'
                                         , @_ProductionCapacityVisible = 1
                                         , @_CtTmp = '#temptable'

            -----------------
            UPDATE #temptable
            SET CreatedAt = GETUTCDATE()
              , DataSourceVer = 'B10'
              , DocDate1 = @_DocDate1_Filter
              , DocDate2 = @_DocDate2_Filter

            EXEC usp_sys_CreateTable @_Table = '#temptable'
                                   , @_BaseTable = 'B40AssetSummary'


            DELETE B40AssetSummary
            WHERE BranchCode = @_BranchCode_Filter
                  AND
                  (
                      DocDate1 = @_DocDate1_Filter
                      AND DocDate2 = @_DocDate2_Filter
                  )

            EXEC dbo.usp_sys_Append @_TableSource = '#temptable'           -- nvarchar(128)
                                  , @_TableDestination = 'B40AssetSummary' -- nvarchar(128)
            TRUNCATE TABLE #temptable

            DELETE #T_Date
            WHERE DocDate = @_DocDate_Filter

        END

        DELETE #T_Dvcs_B10
        WHERE BranchCode = @_BranchCode_Filter
    END

    DROP TABLE #temptable
             , #T_Date
             , #T_Dvcs_B10

    SELECT @_Time2 = GETUTCDATE()
    SET @_StrTime = RTRIM(LTRIM(dbo.ufn_sys_StrExcuteTime(@_Time1, @_Time2))) --
    SELECT @_StrTime
END

GO
SET DATEFORMAT DMY
EXEC usp_GetAssetSummaryB7B10 @_DocDate1 = '01/01/2026 00:00:00.000'
                            , @_DocDate2 = '31/07/2026 00:00:00.000'
                            --, @_LstBranchCodeB10 = 'I01'
                            , @_LstBranchCodeB7 = 'A46'