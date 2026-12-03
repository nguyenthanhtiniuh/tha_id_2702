CREATE OR ALTER PROCEDURE [dbo].[usp_B20Asset_GetDataInfo_ForResign] @_BranchCode dbo.CodeType = '', @_DocDate date= null, @_LangId INT = 0, @_nUserId INT = 0, @_FiscalYear VARCHAR(8) = '', @_AssetId VARCHAR(24) = '3350993', @_StageId INT = NULL OUTPUT, @_ProfitCenterId INT = NULL OUTPUT, @_DeptId INT = NULL OUTPUT, @_ExpenseCatgId INT = NULL OUTPUT, @_EquityId INT = NULL OUTPUT, @_DeprDebitAccount VARCHAR(24) = NULL OUTPUT, @_DeprCreditAccount VARCHAR(24) = NULL OUTPUT
AS
BEGIN
    SET NOCOUNT ON;
    -- Tự động lấy thông tin theo AppName khi thực hiện trong chương trình, không theo tham số truyền vào    
    --SET @_nUserId = dbo.ufn_sys_GetValueFromAppName('UserId', @_nUserId)
    --SET @_BranchCode = dbo.ufn_sys_GetValueFromAppName('BranchCode', @_BranchCode)

    IF ISNULL(@_BranchCode, '') = ''
        RETURN

    DECLARE @_DocDate1 DATE
    DECLARE @_DocDate2 DATE

    DECLARE @_Message NVARCHAR(MAX), @_docHandle INT, @_Type INT = NULL, @_DataCode_Tmp NVARCHAR(8) = N'', @_Declare VARCHAR(MAX) = '', @_StrTmp NVARCHAR(MAX) = N''

    SELECT TOP 1 @_DataCode_Tmp = DataCode
    FROM dbo.B00Branch
    WHERE BranchCode = @_BranchCode

    SELECT @_DocDate1 = dbo.ufn_sys_StartOfMonth(@_DocDate)
    SELECT @_DocDate2 = EOMONTH(@_DocDate1)

    DROP TABLE IF EXISTS #Tmp
    SELECT TOP 0 AssetId,
        AssetCode,
        AssetName,
        StageId,
        ProfitCenterId,
        DeptId,
        ExpenseCatgId,
        EquityId,
        DeprDebitAccount,
        DeprCreditAccount
    INTO #Tmp
    FROM dbo.vB30AssetDoc

    SELECT @_StrTmp = N' SELECT TOP 1 @_Type = Type FROM dbo.B2' + @_DataCode_Tmp + N'Asset WHERE Id =  ' + STR(@_AssetId) + N' '

    EXEC sys.sp_executesql @_StrTmp, N'@_Type  INT  OUTPUT', @_Type OUTPUT

    IF @_Type = 1
    BEGIN
        EXEC dbo.usp_Tth_ToolInstrumentAllocationCalc @_DocDate1 = @_DocDate1, @_DocDate2 = @_DocDate2, @_AssetId = @_AssetId, @_nUserId = @_nUserId, @_LangId = @_LangId, @_BranchCode = @_BranchCode, @_TableTemp = '#Tmp'
    END

    IF @_Type = 0
    BEGIN
        EXEC dbo.usp_Tth_AssetSummaryTable @_DocDate1 = @_DocDate1, @_DocDate2 = @_DocDate2, @_AssetId = @_AssetId, @_nUserId = @_nUserId, @_LangId = @_LangId, @_BranchCode = @_BranchCode, @_CtTmp = '#Tmp'
    END

    SELECT TOP 1 @_StageId = StageId,
        @_ProfitCenterId = ProfitCenterId,
        @_DeptId = DeptId,
        @_ExpenseCatgId = ExpenseCatgId,
        @_EquityId = EquityId,
        @_DeprDebitAccount = DeprDebitAccount,
        @_DeprCreditAccount = DeprCreditAccount
    FROM #Tmp

    --SELECT * FROM #Tmp AS t
    DROP TABLE IF EXISTS #Tmp

END
GO
