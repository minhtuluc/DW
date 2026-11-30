-- ============================================================================
-- 04_etl.sql
-- Tao 4 bang dieu khien ETL trong schema etl:
-- FileLog, BatchLog, Watermark, RejectLog.
-- ============================================================================
USE [PJICO_DWH];
GO

-- 1. etl.BatchLog
IF OBJECT_ID(N'etl.BatchLog', N'U') IS NULL
BEGIN
    CREATE TABLE etl.BatchLog (
        BatchId      BIGINT        IDENTITY(1,1) NOT NULL CONSTRAINT PK_etl_BatchLog PRIMARY KEY,
        JobName      NVARCHAR(100) NOT NULL,
        StartedAt    DATETIME2(0)  NOT NULL CONSTRAINT DF_etl_BatchLog_StartedAt DEFAULT (SYSUTCDATETIME()),
        EndedAt      DATETIME2(0)  NULL,
        Status       NVARCHAR(20)  NOT NULL, -- RUNNING, SUCCESS, FAILED
        RowsRead     INT           NOT NULL CONSTRAINT DF_etl_BatchLog_Read DEFAULT (0),
        RowsInserted INT           NOT NULL CONSTRAINT DF_etl_BatchLog_Ins  DEFAULT (0),
        RowsUpdated  INT           NOT NULL CONSTRAINT DF_etl_BatchLog_Upd  DEFAULT (0),
        RowsSkipped  INT           NOT NULL CONSTRAINT DF_etl_BatchLog_Skip DEFAULT (0),
        RowsRejected INT           NOT NULL CONSTRAINT DF_etl_BatchLog_Rej  DEFAULT (0),
        ErrorMessage NVARCHAR(MAX) NULL
    );
END;
GO

-- 2. etl.FileLog (Lop 1 chong nap trung: UNIQUE SourceCode + FileHash)
IF OBJECT_ID(N'etl.FileLog', N'U') IS NULL
BEGIN
    CREATE TABLE etl.FileLog (
        FileId        BIGINT        IDENTITY(1,1) NOT NULL CONSTRAINT PK_etl_FileLog PRIMARY KEY,
        SourceCode    NVARCHAR(20)  NOT NULL,
        FileName      NVARCHAR(260) NOT NULL,
        FileHash      CHAR(40)      NOT NULL, -- SHA-1 hex (40 ky tu)
        FileSize      BIGINT        NOT NULL,
        WindowFromUtc DATETIME2(0)  NULL,
        WindowToUtc   DATETIME2(0)  NULL,
        DownloadedAt  DATETIME2(0)  NOT NULL CONSTRAINT DF_etl_FileLog_DlAt DEFAULT (SYSUTCDATETIME()),
        Status        NVARCHAR(20)  NOT NULL, -- NEW, LOADED, DUPLICATE, ERROR
        BatchId       BIGINT        NULL CONSTRAINT FK_etl_FileLog_Batch FOREIGN KEY REFERENCES etl.BatchLog(BatchId),
        RowsRead      INT           NOT NULL CONSTRAINT DF_etl_FileLog_Rows DEFAULT (0),
        Channel       NVARCHAR(30)  NULL,     -- N'Định kỳ' | N'Lịch sử' (luu kenh ngay luc tai de tranh heuristic theo so ngay)
        CONSTRAINT UQ_etl_FileLog_Hash UNIQUE (SourceCode, FileHash)
    );
END;
GO

IF COL_LENGTH(N'etl.FileLog', N'Channel') IS NULL
    ALTER TABLE etl.FileLog ADD Channel NVARCHAR(30) NULL;
GO

-- 3. etl.Watermark (Lop 4: moc nuoc theo nguon + diem)
IF OBJECT_ID(N'etl.Watermark', N'U') IS NULL
BEGIN
    CREATE TABLE etl.Watermark (
        SourceCode         NVARCHAR(20) NOT NULL,
        LocationCode       NVARCHAR(20) NOT NULL,
        LastDataUtc        DATETIME2(0) NOT NULL,
        LastSuccessBatchId BIGINT       NULL,
        UpdatedAt          DATETIME2(0) NOT NULL CONSTRAINT DF_etl_Watermark_Upd DEFAULT (SYSUTCDATETIME()),
        CONSTRAINT PK_etl_Watermark PRIMARY KEY (SourceCode, LocationCode)
    );
END;
GO

-- 4. etl.RejectLog
IF OBJECT_ID(N'etl.RejectLog', N'U') IS NULL
BEGIN
    CREATE TABLE etl.RejectLog (
        RejectId   BIGINT        IDENTITY(1,1) NOT NULL CONSTRAINT PK_etl_RejectLog PRIMARY KEY,
        BatchId    BIGINT        NULL,
        SourceCode NVARCHAR(20)  NOT NULL,
        FileName   NVARCHAR(260) NULL,
        RowContent NVARCHAR(MAX) NULL,
        Reason     NVARCHAR(500) NOT NULL,
        LoggedAt   DATETIME2(0)  NOT NULL CONSTRAINT DF_etl_RejectLog_At DEFAULT (SYSUTCDATETIME())
    );
END;
GO

SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

-- 5. Cac bang staging tam theo BatchId (ETL2 ghi vao day roi commit atomic vao Core)
IF OBJECT_ID(N'etl.StgLocation', N'U') IS NULL
BEGIN
    CREATE TABLE etl.StgLocation (
        BatchId                 BIGINT        NOT NULL,
        LocationCode            NVARCHAR(20)  NOT NULL,
        LocationName            NVARCHAR(100) NOT NULL,
        Lat                     DECIMAL(9,6)  NOT NULL,
        Long                    DECIMAL(9,6)  NOT NULL,
        StationIcao             CHAR(4)       NOT NULL,
        StationDistance_km      DECIMAL(8,2)  NOT NULL,
        IsStationRepresentative BIT           NOT NULL,
        CatalogVersion          NVARCHAR(10)  NOT NULL,
        ProvinceCode            INT           NOT NULL,
        ProvinceName            NVARCHAR(100) NOT NULL,
        DivisionType            NVARCHAR(50)  NOT NULL,
        RegionName              NVARCHAR(20)  NOT NULL,
        ProvinceRegion          NVARCHAR(130) NOT NULL,
        ProvinceCodePrev        INT           NULL,
        ProvinceNamePrev        NVARCHAR(100) NULL,
        EffectiveDate           DATE          NOT NULL,
        ExpiryDate              DATE          NOT NULL,
        IsCurrent               BIT           NOT NULL
    );
END;
GO

IF OBJECT_ID(N'etl.StgContract', N'U') IS NULL
BEGIN
    CREATE TABLE etl.StgContract (
        BatchId        BIGINT        NOT NULL,
        ContractNo     NVARCHAR(50)  NOT NULL,
        CustomerName   NVARCHAR(150) NOT NULL,
        LocationCode   NVARCHAR(20)  NOT NULL,
        ProductCode    NVARCHAR(10)  NOT NULL,
        SumInsured_VND DECIMAL(18,0) NOT NULL,
        PolicyStartDate DATE         NOT NULL,
        PolicyEndDate   DATE         NOT NULL,
        EffectiveDate   DATE         NOT NULL
    );
END;
GO

IF OBJECT_ID(N'etl.StgWeatherHourly', N'U') IS NULL
BEGIN
    CREATE TABLE etl.StgWeatherHourly (
        BatchId        BIGINT        NOT NULL,
        FileId         BIGINT        NULL,
        SourceCode     NVARCHAR(20)  NOT NULL,
        LocationCode   NVARCHAR(20)  NOT NULL,
        ObservationUtc DATETIME2(0)  NOT NULL,
        DateKey        INT           NOT NULL,
        HourKey        INT           NOT NULL,
        Temperature_C  DECIMAL(6,2)  NULL,
        Dewpoint_C     DECIMAL(6,2)  NULL,
        Humidity_Pct   DECIMAL(6,2)  NULL,
        Precip_mm      DECIMAL(8,2)  NULL,
        WindSpeed_ms   DECIMAL(6,2)  NULL,
        Channel        NVARCHAR(30)  NOT NULL,
        ReportType     NVARCHAR(30)  NOT NULL,
        Completeness   NVARCHAR(30)  NOT NULL,
        IsCor          BIT           NOT NULL,
        MinutePart     TINYINT       NOT NULL,
        RowOrder       INT           NOT NULL
    );
END;
GO

-- 6. Stored Procedures dieu khien Batch va Commit Atomic
CREATE OR ALTER PROCEDURE etl.usp_StartBatch
    @JobName NVARCHAR(100)
AS
BEGIN
    SET NOCOUNT ON;

    -- Tu dong phuc hoi cac batch RUNNING bi treo do mat ket noi SQL Server giua chung (TC08)
    UPDATE etl.BatchLog
    SET Status       = N'FAILED',
        EndedAt      = COALESCE(EndedAt, SYSUTCDATETIME()),
        ErrorMessage = COALESCE(ErrorMessage, N'Interrupted before commit (SQL Server stopped / connection lost)')
    WHERE Status = N'RUNNING';

    DELETE FROM etl.StgWeatherHourly
    WHERE BatchId IN (SELECT BatchId FROM etl.BatchLog WHERE Status = N'FAILED');

    DELETE FROM etl.StgLocation
    WHERE BatchId IN (SELECT BatchId FROM etl.BatchLog WHERE Status = N'FAILED');

    DELETE FROM etl.StgContract
    WHERE BatchId IN (SELECT BatchId FROM etl.BatchLog WHERE Status = N'FAILED');

    INSERT INTO etl.BatchLog (JobName, StartedAt, Status)
    VALUES (@JobName, SYSUTCDATETIME(), N'RUNNING');
    SELECT CAST(SCOPE_IDENTITY() AS BIGINT) AS BatchId;
END;
GO

CREATE OR ALTER PROCEDURE etl.usp_FailBatch
    @BatchId      BIGINT,
    @ErrorMessage NVARCHAR(MAX)
AS
BEGIN
    SET NOCOUNT ON;
    UPDATE etl.BatchLog
    SET EndedAt = SYSUTCDATETIME(),
        Status = N'FAILED',
        ErrorMessage = @ErrorMessage
    WHERE BatchId = @BatchId;
END;
GO

CREATE OR ALTER PROCEDURE etl.usp_UpsertDimLocation
    @BatchId BIGINT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    BEGIN TRAN;

    DECLARE @TodayVn DATE = CAST(DATEADD(HOUR, 7, SYSUTCDATETIME()) AS DATE);

    -- SCD Type 1: sua ten diem / toa do / khoang cach cho cac phien ban da ton tai
    UPDATE d
    SET d.LocationName            = s.LocationName,
        d.Lat                     = s.Lat,
        d.Long                    = s.Long,
        d.StationIcao             = s.StationIcao,
        d.StationDistance_km      = s.StationDistance_km,
        d.IsStationRepresentative = s.IsStationRepresentative,
        d.RegionName              = s.RegionName,
        d.ProvinceRegion          = s.ProvinceRegion
    FROM core.DimLocation d
    INNER JOIN etl.StgLocation s
        ON d.LocationCode = s.LocationCode
       AND d.EffectiveDate = s.EffectiveDate
    WHERE s.BatchId = @BatchId
      AND (
             d.LocationName            <> s.LocationName
          OR d.Lat                     <> s.Lat
          OR d.Long                    <> s.Long
          OR d.StationIcao             <> s.StationIcao
          OR d.StationDistance_km      <> s.StationDistance_km
          OR d.IsStationRepresentative <> s.IsStationRepresentative
          OR d.RegionName              <> s.RegionName
          OR d.ProvinceRegion          <> s.ProvinceRegion
      );

    -- Xu ly SCD Type 2 neu ban hien hanh (v2) co thay doi ma/ten/loai tinh (TC11)
    ;WITH IncomingCurr AS (
        SELECT *
        FROM etl.StgLocation
        WHERE BatchId = @BatchId AND IsCurrent = 1
    ),
    ChangedCurr AS (
        SELECT
            cur.LocationKey AS OldKey,
            cur.ProvinceCode AS OldProvCode,
            cur.ProvinceName AS OldProvName,
            inc.*
        FROM IncomingCurr inc
        INNER JOIN core.DimLocation cur
            ON cur.LocationCode = inc.LocationCode
           AND cur.IsCurrent = 1
        WHERE cur.CatalogVersion = inc.CatalogVersion
          AND (
                 cur.ProvinceCode <> inc.ProvinceCode
              OR cur.ProvinceName <> inc.ProvinceName
              OR cur.DivisionType <> inc.DivisionType
          )
    )
    SELECT * INTO #ChangedCurr FROM ChangedCurr;

    IF EXISTS (SELECT 1 FROM #ChangedCurr)
    BEGIN
        UPDATE d
        SET d.ExpiryDate = @TodayVn,
            d.IsCurrent  = 0
        FROM core.DimLocation d
        INNER JOIN #ChangedCurr c ON d.LocationKey = c.OldKey;

        INSERT INTO core.DimLocation (
            LocationCode, LocationName, Lat, Long, StationIcao,
            StationDistance_km, IsStationRepresentative, CatalogVersion,
            ProvinceCode, ProvinceName, DivisionType, RegionName, ProvinceRegion,
            ProvinceCodePrev, ProvinceNamePrev, EffectiveDate, ExpiryDate, IsCurrent
        )
        SELECT
            LocationCode, LocationName, Lat, Long, StationIcao,
            StationDistance_km, IsStationRepresentative, CatalogVersion,
            ProvinceCode, ProvinceName, DivisionType, RegionName, ProvinceRegion,
            OldProvCode, OldProvName, @TodayVn, '2100-01-01', 1
        FROM #ChangedCurr;
    END;

    -- Chen cac phien ban lich su / ban dau chua ton tai (truoc va sau 01/07/2025)
    INSERT INTO core.DimLocation (
        LocationCode, LocationName, Lat, Long, StationIcao,
        StationDistance_km, IsStationRepresentative, CatalogVersion,
        ProvinceCode, ProvinceName, DivisionType, RegionName, ProvinceRegion,
        ProvinceCodePrev, ProvinceNamePrev, EffectiveDate, ExpiryDate, IsCurrent
    )
    SELECT
        s.LocationCode, s.LocationName, s.Lat, s.Long, s.StationIcao,
        s.StationDistance_km, s.IsStationRepresentative, s.CatalogVersion,
        s.ProvinceCode, s.ProvinceName, s.DivisionType, s.RegionName, s.ProvinceRegion,
        s.ProvinceCodePrev, s.ProvinceNamePrev, s.EffectiveDate, s.ExpiryDate,
        CASE
            WHEN s.IsCurrent = 1 AND EXISTS (
                SELECT 1 FROM core.DimLocation d2
                WHERE d2.LocationCode = s.LocationCode AND d2.IsCurrent = 1
            ) THEN 0
            ELSE s.IsCurrent
        END
    FROM etl.StgLocation s
    WHERE s.BatchId = @BatchId
      AND NOT EXISTS (
          SELECT 1 FROM core.DimLocation d
          WHERE d.LocationCode = s.LocationCode
            AND d.EffectiveDate = s.EffectiveDate
      )
    ORDER BY s.LocationCode, s.EffectiveDate ASC;

    DELETE FROM etl.StgLocation WHERE BatchId = @BatchId;
    COMMIT TRAN;
END;
GO

CREATE OR ALTER PROCEDURE etl.usp_RecalculatePayouts
    @BatchId      BIGINT,
    @LocationCode NVARCHAR(20) = NULL,
    @FromYear     SMALLINT     = NULL,
    @ToYear       SMALLINT     = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @NowUtc DATETIME2(0) = SYSUTCDATETIME();
    DECLARE @TodayVn DATE = CAST(DATEADD(HOUR, 7, @NowUtc) AS DATE);
    DECLARE @LoadDateKey INT = CONVERT(INT, CONVERT(CHAR(8), @TodayVn, 112));

    SELECT DISTINCT
        l.LocationCode,
        dt.YearNumber
    INTO #ScopeLocYears
    FROM core.FactWeatherDaily f
    INNER JOIN core.DimLocation l ON f.LocationKey = l.LocationKey
    INNER JOIN core.DimDate dt    ON f.DateKey     = dt.DateKey
    WHERE l.LocationKey <> -1
      AND dt.DateKey    <> 19000101
      AND (@LocationCode IS NULL OR l.LocationCode = @LocationCode)
      AND (@FromYear     IS NULL OR dt.YearNumber >= @FromYear)
      AND (@ToYear       IS NULL OR dt.YearNumber <= @ToYear);

    IF NOT EXISTS (SELECT 1 FROM #ScopeLocYears)
        RETURN;

    -- 5a. Su kien MUA (> 100mm)
    ;WITH DayRain AS (
        SELECT
            dt.DateKey,
            dt.FullDate,
            dt.YearNumber,
            l.LocationCode,
            MAX(l.LocationKey) AS LocationKey,
            MAX(CASE WHEN s.SourceCode = N'OM' THEN f.Precip_mm END) AS RainOM,
            MAX(CASE WHEN s.SourceCode = N'NP' THEN f.Precip_mm END) AS RainNP
        FROM core.FactWeatherDaily f
        INNER JOIN core.DimDate dt     ON f.DateKey     = dt.DateKey
        INNER JOIN core.DimLocation l  ON f.LocationKey = l.LocationKey
        INNER JOIN core.DimSource s    ON f.SourceKey   = s.SourceKey
        INNER JOIN #ScopeLocYears a    ON l.LocationCode = a.LocationCode AND dt.YearNumber = a.YearNumber
        WHERE s.SourceCode IN (N'OM', N'NP')
        GROUP BY dt.DateKey, dt.FullDate, dt.YearNumber, l.LocationCode
    ),
    RainEvents AS (
        SELECT
            N'MUA' AS EventType,
            DateKey AS EventStartDateKey,
            DateKey AS EventEndDateKey,
            FullDate AS EventStartDate,
            FullDate AS EventEndDate,
            YearNumber,
            LocationCode,
            LocationKey,
            1 AS EventDays,
            CASE
                WHEN RainOM > 100.0 AND RainNP > 100.0
                    THEN CASE WHEN RainOM <= RainNP THEN RainOM ELSE RainNP END
                ELSE NULL
            END AS ConfirmedRain_mm,
            CAST(NULL AS DECIMAL(6,2)) AS MaxTemp_C,
            CASE
                WHEN RainOM > 100.0 AND RainNP > 100.0 THEN N'Đã chi trả'
                ELSE N'Cần thẩm định'
            END AS BaseStatus
        FROM DayRain
        WHERE RainOM > 100.0 OR RainNP > 100.0
    ),
    -- 5b. Su kien NANG (>= 3 ngay lien tiep Tmax >= 37 C; METAR neu <=50km & co so lieu, nguoc lai OM)
    DayTemp AS (
        SELECT
            dt.DateKey,
            dt.FullDate,
            dt.YearNumber,
            l.LocationCode,
            MAX(l.LocationKey) AS LocationKey,
            COALESCE(
                MAX(CASE WHEN l.IsStationRepresentative = 1 AND s.SourceCode = N'METAR' THEN f.Tmax_C END),
                MAX(CASE WHEN s.SourceCode = N'OM' THEN f.Tmax_C END)
            ) AS EffTmax
        FROM core.FactWeatherDaily f
        INNER JOIN core.DimDate dt     ON f.DateKey     = dt.DateKey
        INNER JOIN core.DimLocation l  ON f.LocationKey = l.LocationKey
        INNER JOIN core.DimSource s    ON f.SourceKey   = s.SourceKey
        INNER JOIN #ScopeLocYears a    ON l.LocationCode = a.LocationCode AND dt.YearNumber = a.YearNumber
        WHERE s.SourceCode IN (N'METAR', N'OM')
        GROUP BY dt.DateKey, dt.FullDate, dt.YearNumber, l.LocationCode
    ),
    HotSeq AS (
        SELECT
            DateKey, FullDate, YearNumber, LocationCode, LocationKey, EffTmax,
            DATEADD(DAY, -CAST(ROW_NUMBER() OVER (PARTITION BY LocationCode ORDER BY FullDate) AS INT), FullDate) AS GrpId
        FROM DayTemp
        WHERE EffTmax >= 37.0
    ),
    HeatAgg AS (
        SELECT
            MIN(DateKey)    AS EventStartDateKey,
            MAX(DateKey)    AS EventEndDateKey,
            MIN(FullDate)   AS EventStartDate,
            MAX(FullDate)   AS EventEndDate,
            MIN(YearNumber) AS YearNumber,
            LocationCode,
            COUNT(*)        AS EventDays,
            MAX(EffTmax)    AS MaxTemp_C
        FROM HotSeq
        GROUP BY LocationCode, GrpId
        HAVING COUNT(*) >= 3
    ),
    HeatEvents AS (
        SELECT
            N'NANG' AS EventType,
            h.EventStartDateKey,
            h.EventEndDateKey,
            h.EventStartDate,
            h.EventEndDate,
            h.YearNumber,
            h.LocationCode,
            COALESCE(locStart.LocationKey, -1) AS LocationKey,
            h.EventDays,
            CAST(NULL AS DECIMAL(9,2)) AS ConfirmedRain_mm,
            h.MaxTemp_C,
            CASE
                WHEN h.EventEndDate >= DATEADD(DAY, -1, @TodayVn) THEN N'Đang theo dõi'
                ELSE N'Đã chi trả'
            END AS BaseStatus
        FROM HeatAgg h
        OUTER APPLY (
            SELECT TOP (1) l.LocationKey
            FROM core.DimLocation l
            WHERE l.LocationCode = h.LocationCode
              AND h.EventStartDate >= l.EffectiveDate
              AND h.EventStartDate <  l.ExpiryDate
            ORDER BY l.EffectiveDate DESC
        ) locStart
    ),
    AllCandidates AS (
        SELECT * FROM RainEvents
        UNION ALL
        SELECT * FROM HeatEvents
    ),
    MatchedContracts AS (
        SELECT
            e.EventType,
            e.EventStartDateKey,
            e.EventEndDateKey,
            e.EventStartDate,
            e.EventEndDate,
            e.YearNumber,
            c.ContractKey,
            c.ContractNo,
            e.LocationKey,
            e.EventDays,
            e.ConfirmedRain_mm,
            e.MaxTemp_C,
            e.BaseStatus,
            c.SumInsured_VND,
            COALESCE(pt.PayoutTierKey, -1) AS PayoutTierKey,
            COALESCE(pt.PayoutRate, 0.0000) AS PayoutRate,
            CAST(ROUND(c.SumInsured_VND * COALESCE(pt.PayoutRate, 0.0000), 0) AS DECIMAL(18,0)) AS RawAmount
        FROM AllCandidates e
        INNER JOIN core.DimContract c
            ON c.LocationCode = e.LocationCode
           AND c.ProductCode  = e.EventType
           AND e.EventStartDate >= c.PolicyStartDate
           AND e.EventStartDate <= c.PolicyEndDate
           AND e.EventStartDate >= c.EffectiveDate
           AND e.EventStartDate <  c.ExpiryDate
           AND c.ContractKey <> -1
        LEFT JOIN core.DimPayoutTier pt
            ON pt.ProductCode = e.EventType
           AND (
                  (e.EventType = N'MUA' AND e.ConfirmedRain_mm IS NOT NULL
                   AND e.ConfirmedRain_mm > pt.LowerBound
                   AND (pt.UpperBound IS NULL OR e.ConfirmedRain_mm <= pt.UpperBound))
               OR (e.EventType = N'NANG'
                   AND e.EventDays >= pt.LowerBound
                   AND (pt.UpperBound IS NULL OR e.EventDays <= pt.UpperBound))
               )
    ),
    -- Tran chi tra 100% STBH trong nam (tong tien chi truoc do trong cung ContractNo + Nam)
    CappedPayouts AS (
        SELECT
            *,
            SUM(RawAmount) OVER (
                PARTITION BY ContractNo, YearNumber
                ORDER BY EventStartDateKey, EventType
                ROWS BETWEEN UNBOUNDED PRECEDING AND 1 PRECEDING
            ) AS PrevYearPaid
        FROM MatchedContracts
    )
    SELECT
        EventType,
        EventStartDateKey,
        EventEndDateKey,
        @LoadDateKey AS DetectedDateKey,
        CASE WHEN BaseStatus = N'Đã chi trả' THEN EventEndDateKey ELSE 19000101 END AS ClosedDateKey,
        ContractKey,
        LocationKey,
        PayoutTierKey,
        EventDays,
        ConfirmedRain_mm,
        MaxTemp_C,
        PayoutRate,
        CASE
            WHEN RawAmount = 0 THEN 0
            WHEN COALESCE(PrevYearPaid, 0) >= SumInsured_VND THEN 0
            WHEN COALESCE(PrevYearPaid, 0) + RawAmount > SumInsured_VND
                THEN SumInsured_VND - COALESCE(PrevYearPaid, 0)
            ELSE RawAmount
        END AS PayoutAmount_VND,
        CASE
            WHEN RawAmount > 0 AND COALESCE(PrevYearPaid, 0) >= SumInsured_VND THEN N'Vượt trần 100%'
            ELSE BaseStatus
        END AS Status,
        ContractNo AS ContractNo_DD
    INTO #PayoutUpsert
    FROM CappedPayouts;

    -- Khop theo ContractNo_DD + EventType + EventStartDateKey de SDBS SCD2 doi ContractKey van cap nhat tai cho, khong chi tra kep
    UPDATE fp
    SET fp.ContractKey      = p.ContractKey,
        fp.LocationKey      = p.LocationKey,
        fp.EventEndDateKey  = p.EventEndDateKey,
        fp.ClosedDateKey    = p.ClosedDateKey,
        fp.PayoutTierKey    = p.PayoutTierKey,
        fp.EventDays        = p.EventDays,
        fp.ConfirmedRain_mm = p.ConfirmedRain_mm,
        fp.MaxTemp_C        = p.MaxTemp_C,
        fp.PayoutRate       = p.PayoutRate,
        fp.PayoutAmount_VND = p.PayoutAmount_VND,
        fp.Status           = p.Status,
        fp.BatchId_DD       = @BatchId,
        fp.UpdatedAt        = @NowUtc
    FROM core.FactPayoutEvent fp
    INNER JOIN #PayoutUpsert p
        ON fp.ContractNo_DD     = p.ContractNo_DD
       AND fp.EventType         = p.EventType
       AND fp.EventStartDateKey = p.EventStartDateKey
    WHERE fp.ContractKey                    <> p.ContractKey
       OR fp.LocationKey                    <> p.LocationKey
       OR fp.EventEndDateKey                <> p.EventEndDateKey
       OR fp.ClosedDateKey                  <> p.ClosedDateKey
       OR fp.PayoutTierKey                  <> p.PayoutTierKey
       OR fp.EventDays                      <> p.EventDays
       OR COALESCE(fp.ConfirmedRain_mm, -1) <> COALESCE(p.ConfirmedRain_mm, -1)
       OR COALESCE(fp.MaxTemp_C, -999)      <> COALESCE(p.MaxTemp_C, -999)
       OR fp.PayoutRate                     <> p.PayoutRate
       OR fp.PayoutAmount_VND               <> p.PayoutAmount_VND
       OR fp.Status                         <> p.Status;

    INSERT INTO core.FactPayoutEvent (
        EventType, EventStartDateKey, EventEndDateKey, DetectedDateKey, ClosedDateKey,
        ContractKey, LocationKey, PayoutTierKey, EventDays, ConfirmedRain_mm, MaxTemp_C,
        PayoutRate, PayoutAmount_VND, Status, ContractNo_DD, BatchId_DD, UpdatedAt
    )
    SELECT
        p.EventType, p.EventStartDateKey, p.EventEndDateKey, p.DetectedDateKey, p.ClosedDateKey,
        p.ContractKey, p.LocationKey, p.PayoutTierKey, p.EventDays, p.ConfirmedRain_mm, p.MaxTemp_C,
        p.PayoutRate, p.PayoutAmount_VND, p.Status, p.ContractNo_DD, @BatchId, @NowUtc
    FROM #PayoutUpsert p
    WHERE NOT EXISTS (
        SELECT 1 FROM core.FactPayoutEvent fp
        WHERE fp.ContractNo_DD     = p.ContractNo_DD
          AND fp.EventType         = p.EventType
          AND fp.EventStartDateKey = p.EventStartDateKey
    );
END;
GO

CREATE OR ALTER PROCEDURE etl.usp_UpsertDimContract
    @BatchId BIGINT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    BEGIN TRAN;

    -- Theo doi cac diem/nam bi anh huong boi hop dong moi hoac SDBS de dong bo FactContractCoverage & FactPayoutEvent
    DECLARE @ChangedContracts TABLE (
        ContractNo    NVARCHAR(50) NOT NULL,
        LocationCode  NVARCHAR(20) NOT NULL,
        EffectiveDate DATE         NOT NULL
    );

    -- SCD Type 1: cap nhat ten khach hang theo ban moi nhat
    ;WITH LatestCust AS (
        SELECT ContractNo, CustomerName,
               ROW_NUMBER() OVER (PARTITION BY ContractNo ORDER BY EffectiveDate DESC) AS Rn
        FROM etl.StgContract
        WHERE BatchId = @BatchId
    )
    UPDATE c
    SET c.CustomerName = lc.CustomerName
    FROM core.DimContract c
    INNER JOIN LatestCust lc ON c.ContractNo = lc.ContractNo AND lc.Rn = 1
    WHERE c.CustomerName <> lc.CustomerName;

    -- Duyet tung dong trong StgContract theo thu tu EffectiveDate tang dan
    DECLARE @ContractNo NVARCHAR(50),
            @CustomerName NVARCHAR(150),
            @LocationCode NVARCHAR(20),
            @ProductCode NVARCHAR(10),
            @SumInsured DECIMAL(18,0),
            @PolicyStart DATE,
            @PolicyEnd DATE,
            @EffDate DATE;

    DECLARE cur CURSOR LOCAL FAST_FORWARD FOR
        SELECT ContractNo, CustomerName, LocationCode, ProductCode,
               SumInsured_VND, PolicyStartDate, PolicyEndDate, EffectiveDate
        FROM etl.StgContract
        WHERE BatchId = @BatchId
        ORDER BY ContractNo, EffectiveDate ASC;

    OPEN cur;
    FETCH NEXT FROM cur INTO @ContractNo, @CustomerName, @LocationCode, @ProductCode,
                             @SumInsured, @PolicyStart, @PolicyEnd, @EffDate;

    WHILE @@FETCH_STATUS = 0
    BEGIN
        IF EXISTS (SELECT 1 FROM core.DimContract WHERE ContractNo = @ContractNo AND EffectiveDate = @EffDate)
        BEGIN
            UPDATE core.DimContract
            SET CustomerName    = @CustomerName,
                LocationCode    = @LocationCode,
                ProductCode     = @ProductCode,
                SumInsured_VND  = @SumInsured,
                PolicyStartDate = @PolicyStart,
                PolicyEndDate   = @PolicyEnd
            WHERE ContractNo = @ContractNo
              AND EffectiveDate = @EffDate
              AND (
                     CustomerName    <> @CustomerName
                  OR LocationCode    <> @LocationCode
                  OR ProductCode     <> @ProductCode
                  OR SumInsured_VND  <> @SumInsured
                  OR PolicyStartDate <> @PolicyStart
                  OR PolicyEndDate   <> @PolicyEnd
              );

            IF @@ROWCOUNT > 0
                INSERT INTO @ChangedContracts (ContractNo, LocationCode, EffectiveDate)
                VALUES (@ContractNo, @LocationCode, @EffDate);
        END
        ELSE
        BEGIN
            -- Kiem tra phien ban bao phu @EffDate (neu co)
            DECLARE @CoverKey INT = NULL,
                    @CoverSum DECIMAL(18,0) = NULL,
                    @CoverExpiry DATE = NULL,
                    @NextEff DATE = NULL;

            SELECT TOP (1)
                @CoverKey = ContractKey,
                @CoverSum = SumInsured_VND,
                @CoverExpiry = ExpiryDate
            FROM core.DimContract
            WHERE ContractNo = @ContractNo
              AND EffectiveDate < @EffDate
              AND ExpiryDate > @EffDate
            ORDER BY EffectiveDate DESC;

            SELECT TOP (1) @NextEff = EffectiveDate
            FROM core.DimContract
            WHERE ContractNo = @ContractNo
              AND EffectiveDate > @EffDate
            ORDER BY EffectiveDate ASC;

            -- Chi tao phien ban SCD2 moi neu chua co hoac co thay doi gia tri
            IF @CoverKey IS NULL OR @CoverSum <> @SumInsured
            BEGIN
                DECLARE @NewExpiry DATE = COALESCE(@NextEff, '2100-01-01');
                DECLARE @NewIsCurr BIT = CASE WHEN @NextEff IS NULL THEN 1 ELSE 0 END;

                IF @CoverKey IS NOT NULL
                BEGIN
                    UPDATE core.DimContract
                    SET ExpiryDate = @EffDate,
                        IsCurrent  = 0
                    WHERE ContractKey = @CoverKey;
                END;

                IF @NewIsCurr = 1
                BEGIN
                    UPDATE core.DimContract
                    SET IsCurrent = 0
                    WHERE ContractNo = @ContractNo AND IsCurrent = 1;
                END;

                INSERT INTO core.DimContract (
                    ContractNo, CustomerName, LocationCode, ProductCode,
                    SumInsured_VND, PolicyStartDate, PolicyEndDate,
                    EffectiveDate, ExpiryDate, IsCurrent
                )
                VALUES (
                    @ContractNo, @CustomerName, @LocationCode, @ProductCode,
                    @SumInsured, @PolicyStart, @PolicyEnd,
                    @EffDate, @NewExpiry, @NewIsCurr
                );

                INSERT INTO @ChangedContracts (ContractNo, LocationCode, EffectiveDate)
                VALUES (@ContractNo, @LocationCode, @EffDate);
            END;
        END;

        FETCH NEXT FROM cur INTO @ContractNo, @CustomerName, @LocationCode, @ProductCode,
                                 @SumInsured, @PolicyStart, @PolicyEnd, @EffDate;
    END;

    CLOSE cur;
    DEALLOCATE cur;

    -- Dong bo FactContractCoverage (cap nhat tai cho, khong xoa) va tinh lai FactPayoutEvent cho SDBS (TC09)
    IF EXISTS (SELECT 1 FROM @ChangedContracts)
    BEGIN
        UPDATE fcc
        SET fcc.ContractKey = cNew.ContractKey
        FROM core.FactContractCoverage fcc
        INNER JOIN core.DimDate dt       ON fcc.DateKey     = dt.DateKey
        INNER JOIN core.DimContract cOld ON fcc.ContractKey = cOld.ContractKey
        INNER JOIN core.DimContract cNew
            ON cNew.ContractNo = cOld.ContractNo
           AND dt.FullDate >= cNew.PolicyStartDate
           AND dt.FullDate <= cNew.PolicyEndDate
           AND dt.FullDate >= cNew.EffectiveDate
           AND dt.FullDate <  cNew.ExpiryDate
           AND cNew.ContractKey <> -1
        WHERE cOld.ContractNo IN (SELECT DISTINCT ContractNo FROM @ChangedContracts)
          AND fcc.ContractKey <> cNew.ContractKey;

        INSERT INTO core.FactContractCoverage (DateKey, ContractKey, LocationKey)
        SELECT DISTINCT wd.DateKey, c.ContractKey, wd.LocationKey
        FROM core.FactWeatherDaily wd
        INNER JOIN core.DimDate dt     ON wd.DateKey     = dt.DateKey
        INNER JOIN core.DimLocation l  ON wd.LocationKey = l.LocationKey
        INNER JOIN core.DimContract c
            ON c.LocationCode = l.LocationCode
           AND dt.FullDate >= c.PolicyStartDate
           AND dt.FullDate <= c.PolicyEndDate
           AND dt.FullDate >= c.EffectiveDate
           AND dt.FullDate <  c.ExpiryDate
           AND c.ContractKey <> -1
        WHERE l.LocationKey <> -1
          AND c.ContractNo IN (SELECT DISTINCT ContractNo FROM @ChangedContracts)
          AND NOT EXISTS (
              SELECT 1 FROM core.FactContractCoverage fcc
              WHERE fcc.DateKey     = wd.DateKey
                AND fcc.ContractKey = c.ContractKey
                AND fcc.LocationKey = wd.LocationKey
          );

        DECLARE @RecLoc NVARCHAR(20), @RecFromYr SMALLINT;
        DECLARE curRec CURSOR LOCAL FAST_FORWARD FOR
            SELECT LocationCode, CAST(MIN(YEAR(EffectiveDate)) AS SMALLINT)
            FROM @ChangedContracts
            GROUP BY LocationCode;

        OPEN curRec;
        FETCH NEXT FROM curRec INTO @RecLoc, @RecFromYr;
        WHILE @@FETCH_STATUS = 0
        BEGIN
            EXEC etl.usp_RecalculatePayouts
                @BatchId      = @BatchId,
                @LocationCode = @RecLoc,
                @FromYear     = @RecFromYr;

            FETCH NEXT FROM curRec INTO @RecLoc, @RecFromYr;
        END;
        CLOSE curRec;
        DEALLOCATE curRec;
    END;

    DELETE FROM etl.StgContract WHERE BatchId = @BatchId;
    COMMIT TRAN;
END;
GO

CREATE OR ALTER PROCEDURE etl.usp_CommitWeatherBatch
    @BatchId BIGINT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    BEGIN TRAN;

    DECLARE @NowUtc DATETIME2(0) = SYSUTCDATETIME();
    DECLARE @TodayVn DATE = CAST(DATEADD(HOUR, 7, @NowUtc) AS DATE);
    DECLARE @LoadDateKey INT = CONVERT(INT, CONVERT(CHAR(8), @TodayVn, 112));
    DECLARE @RowsRead INT = 0,
            @RowsInserted INT = 0,
            @RowsUpdated INT = 0,
            @RowsSkipped INT = 0,
            @RowsRejected INT = 0;

    SELECT @RowsRead = COUNT(*) FROM etl.StgWeatherHourly WHERE BatchId = @BatchId;
    SELECT @RowsRejected = COUNT(*) FROM etl.RejectLog WHERE BatchId = @BatchId;

    -- 1. Junk Dimension DimDataFlag: chi sinh to hop co that
    INSERT INTO core.DimDataFlag (Channel, ReportType, Completeness)
    SELECT DISTINCT s.Channel, s.ReportType, s.Completeness
    FROM etl.StgWeatherHourly s
    WHERE s.BatchId = @BatchId
      AND NOT EXISTS (
          SELECT 1 FROM core.DimDataFlag df
          WHERE df.Channel = s.Channel
            AND df.ReportType = s.ReportType
            AND df.Completeness = s.Completeness
      );

    -- 2. Lop 2 chong trung: khu trung lap trong lo theo quy tac grain & uu tien METAR
    ;WITH Ranked AS (
        SELECT
            s.*,
            ROW_NUMBER() OVER (
                PARTITION BY s.SourceCode, s.LocationCode, s.DateKey, s.HourKey
                ORDER BY
                    CASE
                        WHEN s.SourceCode = N'METAR' AND s.MinutePart = 0  THEN 0
                        WHEN s.SourceCode = N'METAR' AND s.MinutePart = 30 THEN 1
                        ELSE 2
                    END ASC,
                    s.IsCor DESC,
                    COALESCE(s.FileId, 0) DESC,
                    s.RowOrder DESC
            ) AS Rn
        FROM etl.StgWeatherHourly s
        WHERE s.BatchId = @BatchId
    )
    SELECT
        r.FileId,
        r.SourceCode,
        r.LocationCode,
        r.ObservationUtc,
        COALESCE(d.DateKey, 19000101) AS DateKey,
        COALESCE(h.HourKey, -1)       AS HourKey,
        COALESCE(loc.LocationKey, -1) AS LocationKey,
        COALESCE(src.SourceKey, -1)   AS SourceKey,
        COALESCE(df.DataFlagKey, -1)  AS DataFlagKey,
        r.Temperature_C,
        r.Dewpoint_C,
        r.Humidity_Pct,
        r.Precip_mm,
        r.WindSpeed_ms,
        r.Channel,
        r.ReportType,
        r.Completeness
    INTO #Resolved
    FROM Ranked r
    LEFT JOIN core.DimDate d     ON r.DateKey = d.DateKey
    LEFT JOIN core.DimHour h     ON r.HourKey = h.HourKey
    LEFT JOIN core.DimSource src ON r.SourceCode = src.SourceCode
    LEFT JOIN core.DimDataFlag df
        ON r.Channel = df.Channel AND r.ReportType = df.ReportType AND r.Completeness = df.Completeness
    OUTER APPLY (
        SELECT TOP (1) l.LocationKey
        FROM core.DimLocation l
        WHERE l.LocationCode = r.LocationCode
          AND d.FullDate >= l.EffectiveDate
          AND d.FullDate <  l.ExpiryDate
        ORDER BY l.EffectiveDate DESC
    ) loc
    WHERE r.Rn = 1;

    -- 3. Lop 3: Upsert FactWeatherHourly (khong ghi de NULL, Lich su khong de Dinh ky, Goc khong de COR, COR & du lieu bo sung cap nhat)
    UPDATE t
    SET t.Temperature_C = COALESCE(s.Temperature_C, t.Temperature_C),
        t.Dewpoint_C    = COALESCE(s.Dewpoint_C,    t.Dewpoint_C),
        t.Humidity_Pct  = COALESCE(s.Humidity_Pct,  t.Humidity_Pct),
        t.Precip_mm     = COALESCE(s.Precip_mm,     t.Precip_mm),
        t.WindSpeed_ms  = COALESCE(s.WindSpeed_ms,  t.WindSpeed_ms),
        t.DataFlagKey   = CASE
                              WHEN s.ReportType = N'Sửa – COR' THEN s.DataFlagKey
                              WHEN tf.Completeness = N'Thiếu một phần' AND s.Completeness = N'Đủ' THEN s.DataFlagKey
                              WHEN s.Channel = N'Định kỳ' AND tf.Channel = N'Lịch sử' THEN s.DataFlagKey
                              ELSE t.DataFlagKey
                          END,
        t.LoadDateKey   = @LoadDateKey,
        t.BatchId_DD    = @BatchId,
        t.FileId_DD     = COALESCE(s.FileId, t.FileId_DD),
        t.UpdatedAt     = @NowUtc
    FROM core.FactWeatherHourly t
    INNER JOIN #Resolved s
        ON t.DateKey = s.DateKey
       AND t.HourKey = s.HourKey
       AND t.LocationKey = s.LocationKey
       AND t.SourceKey = s.SourceKey
    INNER JOIN core.DimDataFlag tf ON t.DataFlagKey = tf.DataFlagKey
    WHERE NOT (s.Channel = N'Lịch sử' AND tf.Channel = N'Định kỳ')
      AND NOT (s.ReportType = N'Gốc' AND tf.ReportType = N'Sửa – COR')
      AND (
             (s.ReportType = N'Sửa – COR' AND tf.ReportType <> N'Sửa – COR')
          OR (tf.Completeness = N'Thiếu một phần' AND s.Completeness = N'Đủ')
          OR (s.Temperature_C IS NOT NULL AND (t.Temperature_C IS NULL OR t.Temperature_C <> s.Temperature_C))
          OR (s.Dewpoint_C    IS NOT NULL AND (t.Dewpoint_C    IS NULL OR t.Dewpoint_C    <> s.Dewpoint_C))
          OR (s.Humidity_Pct  IS NOT NULL AND (t.Humidity_Pct  IS NULL OR t.Humidity_Pct  <> s.Humidity_Pct))
          OR (s.Precip_mm     IS NOT NULL AND (t.Precip_mm     IS NULL OR t.Precip_mm     <> s.Precip_mm))
          OR (s.WindSpeed_ms  IS NOT NULL AND (t.WindSpeed_ms  IS NULL OR t.WindSpeed_ms  <> s.WindSpeed_ms))
      );

    SET @RowsUpdated = @@ROWCOUNT;

    INSERT INTO core.FactWeatherHourly (
        DateKey, HourKey, LocationKey, SourceKey, DataFlagKey, LoadDateKey,
        Temperature_C, Dewpoint_C, Humidity_Pct, Precip_mm, WindSpeed_ms,
        BatchId_DD, FileId_DD, ObservationUtc, UpdatedAt
    )
    SELECT
        s.DateKey, s.HourKey, s.LocationKey, s.SourceKey, s.DataFlagKey, @LoadDateKey,
        s.Temperature_C, s.Dewpoint_C, s.Humidity_Pct, s.Precip_mm, s.WindSpeed_ms,
        @BatchId, s.FileId, s.ObservationUtc, @NowUtc
    FROM #Resolved s
    WHERE NOT EXISTS (
        SELECT 1 FROM core.FactWeatherHourly t
        WHERE t.DateKey = s.DateKey
          AND t.HourKey = s.HourKey
          AND t.LocationKey = s.LocationKey
          AND t.SourceKey = s.SourceKey
    );

    SET @RowsInserted = @@ROWCOUNT;
    SET @RowsSkipped  = CASE WHEN @RowsRead >= (@RowsInserted + @RowsUpdated)
                             THEN @RowsRead - @RowsInserted - @RowsUpdated
                             ELSE 0 END;

    -- 4. Tinh lai FactWeatherDaily cho cac ngay bi anh huong (< 20 gio khong tinh chi so ngay)
    SELECT DISTINCT DateKey, LocationKey, SourceKey
    INTO #AffectedDays
    FROM #Resolved;

    ;WITH DailyAgg AS (
        SELECT
            a.DateKey,
            a.LocationKey,
            a.SourceKey,
            CAST(COUNT(f.Temperature_C) AS TINYINT) AS HoursObserved,
            CASE WHEN COUNT(f.Temperature_C) >= 20 THEN MAX(f.Temperature_C) END AS Tmax_C,
            CASE WHEN COUNT(f.Temperature_C) >= 20 THEN MIN(f.Temperature_C) END AS Tmin_C,
            CASE WHEN COUNT(f.Temperature_C) >= 20 THEN CAST(AVG(f.Temperature_C) AS DECIMAL(6,2)) END AS Tavg_C,
            CASE
                WHEN s.HasPrecipitation = 1 AND COUNT(f.Precip_mm) >= 20
                    THEN CAST(SUM(f.Precip_mm) AS DECIMAL(9,2))
                ELSE NULL
            END AS Precip_mm
        FROM #AffectedDays a
        INNER JOIN core.FactWeatherHourly f
            ON f.DateKey = a.DateKey AND f.LocationKey = a.LocationKey AND f.SourceKey = a.SourceKey
        INNER JOIN core.DimSource s ON a.SourceKey = s.SourceKey
        GROUP BY a.DateKey, a.LocationKey, a.SourceKey, s.HasPrecipitation
    )
    SELECT * INTO #DailyCalc FROM DailyAgg;

    UPDATE d
    SET d.Tmax_C        = c.Tmax_C,
        d.Tmin_C        = c.Tmin_C,
        d.Tavg_C        = c.Tavg_C,
        d.Precip_mm     = c.Precip_mm,
        d.HoursObserved = c.HoursObserved,
        d.UpdatedAt     = @NowUtc
    FROM core.FactWeatherDaily d
    INNER JOIN #DailyCalc c
        ON d.DateKey = c.DateKey AND d.LocationKey = c.LocationKey AND d.SourceKey = c.SourceKey
    WHERE COALESCE(d.Tmax_C, -9999)    <> COALESCE(c.Tmax_C, -9999)
       OR COALESCE(d.Tmin_C, -9999)    <> COALESCE(c.Tmin_C, -9999)
       OR COALESCE(d.Tavg_C, -9999)    <> COALESCE(c.Tavg_C, -9999)
       OR COALESCE(d.Precip_mm, -9999) <> COALESCE(c.Precip_mm, -9999)
       OR d.HoursObserved              <> c.HoursObserved;

    INSERT INTO core.FactWeatherDaily (
        DateKey, LocationKey, SourceKey, Tmax_C, Tmin_C, Tavg_C, Precip_mm, HoursObserved, UpdatedAt
    )
    SELECT c.DateKey, c.LocationKey, c.SourceKey, c.Tmax_C, c.Tmin_C, c.Tavg_C, c.Precip_mm, c.HoursObserved, @NowUtc
    FROM #DailyCalc c
    WHERE NOT EXISTS (
        SELECT 1 FROM core.FactWeatherDaily d
        WHERE d.DateKey = c.DateKey AND d.LocationKey = c.LocationKey AND d.SourceKey = c.SourceKey
    );

    -- 5. Tinh lai FactPayoutEvent (Accumulating Snapshot) cho cac (LocationCode, Nam) anh huong
    SELECT DISTINCT l.LocationCode, dt.YearNumber
    INTO #AffectedLocYears
    FROM #AffectedDays a
    INNER JOIN core.DimLocation l ON a.LocationKey = l.LocationKey
    INNER JOIN core.DimDate dt    ON a.DateKey     = dt.DateKey
    WHERE l.LocationKey <> -1 AND dt.DateKey <> 19000101;

    IF EXISTS (SELECT 1 FROM #AffectedLocYears)
    BEGIN
        -- 5a. Su kien MUA (> 100mm)
        ;WITH DayRain AS (
            SELECT
                dt.DateKey,
                dt.FullDate,
                dt.YearNumber,
                l.LocationCode,
                MAX(l.LocationKey) AS LocationKey,
                MAX(CASE WHEN s.SourceCode = N'OM' THEN f.Precip_mm END) AS RainOM,
                MAX(CASE WHEN s.SourceCode = N'NP' THEN f.Precip_mm END) AS RainNP
            FROM core.FactWeatherDaily f
            INNER JOIN core.DimDate dt     ON f.DateKey     = dt.DateKey
            INNER JOIN core.DimLocation l  ON f.LocationKey = l.LocationKey
            INNER JOIN core.DimSource s    ON f.SourceKey   = s.SourceKey
            INNER JOIN #AffectedLocYears a ON l.LocationCode = a.LocationCode AND dt.YearNumber = a.YearNumber
            WHERE s.SourceCode IN (N'OM', N'NP')
            GROUP BY dt.DateKey, dt.FullDate, dt.YearNumber, l.LocationCode
        ),
        RainEvents AS (
            SELECT
                N'MUA' AS EventType,
                DateKey AS EventStartDateKey,
                DateKey AS EventEndDateKey,
                FullDate AS EventStartDate,
                FullDate AS EventEndDate,
                YearNumber,
                LocationCode,
                LocationKey,
                1 AS EventDays,
                CASE
                    WHEN RainOM > 100.0 AND RainNP > 100.0
                        THEN CASE WHEN RainOM <= RainNP THEN RainOM ELSE RainNP END
                    ELSE NULL
                END AS ConfirmedRain_mm,
                CAST(NULL AS DECIMAL(6,2)) AS MaxTemp_C,
                CASE
                    WHEN RainOM > 100.0 AND RainNP > 100.0 THEN N'Đã chi trả'
                    ELSE N'Cần thẩm định'
                END AS BaseStatus
            FROM DayRain
            WHERE RainOM > 100.0 OR RainNP > 100.0
        ),
        -- 5b. Su kien NANG (>= 3 ngay lien tiep Tmax >= 37 C; METAR neu <=50km & co so lieu, nguoc lai OM)
        DayTemp AS (
            SELECT
                dt.DateKey,
                dt.FullDate,
                dt.YearNumber,
                l.LocationCode,
                MAX(l.LocationKey) AS LocationKey,
                COALESCE(
                    MAX(CASE WHEN l.IsStationRepresentative = 1 AND s.SourceCode = N'METAR' THEN f.Tmax_C END),
                    MAX(CASE WHEN s.SourceCode = N'OM' THEN f.Tmax_C END)
                ) AS EffTmax
            FROM core.FactWeatherDaily f
            INNER JOIN core.DimDate dt     ON f.DateKey     = dt.DateKey
            INNER JOIN core.DimLocation l  ON f.LocationKey = l.LocationKey
            INNER JOIN core.DimSource s    ON f.SourceKey   = s.SourceKey
            INNER JOIN #AffectedLocYears a ON l.LocationCode = a.LocationCode AND dt.YearNumber = a.YearNumber
            WHERE s.SourceCode IN (N'METAR', N'OM')
            GROUP BY dt.DateKey, dt.FullDate, dt.YearNumber, l.LocationCode
        ),
        HotSeq AS (
            SELECT
                DateKey, FullDate, YearNumber, LocationCode, LocationKey, EffTmax,
                DATEADD(DAY, -CAST(ROW_NUMBER() OVER (PARTITION BY LocationCode ORDER BY FullDate) AS INT), FullDate) AS GrpId
            FROM DayTemp
            WHERE EffTmax >= 37.0
        ),
        HeatAgg AS (
            SELECT
                MIN(DateKey)    AS EventStartDateKey,
                MAX(DateKey)    AS EventEndDateKey,
                MIN(FullDate)   AS EventStartDate,
                MAX(FullDate)   AS EventEndDate,
                MIN(YearNumber) AS YearNumber,
                LocationCode,
                COUNT(*)        AS EventDays,
                MAX(EffTmax)    AS MaxTemp_C
            FROM HotSeq
            GROUP BY LocationCode, GrpId
            HAVING COUNT(*) >= 3
        ),
        HeatEvents AS (
            SELECT
                N'NANG' AS EventType,
                h.EventStartDateKey,
                h.EventEndDateKey,
                h.EventStartDate,
                h.EventEndDate,
                h.YearNumber,
                h.LocationCode,
                COALESCE(locStart.LocationKey, -1) AS LocationKey,
                h.EventDays,
                CAST(NULL AS DECIMAL(9,2)) AS ConfirmedRain_mm,
                h.MaxTemp_C,
                CASE
                    WHEN h.EventEndDate >= DATEADD(DAY, -1, @TodayVn) THEN N'Đang theo dõi'
                    ELSE N'Đã chi trả'
                END AS BaseStatus
            FROM HeatAgg h
            OUTER APPLY (
                SELECT TOP (1) l.LocationKey
                FROM core.DimLocation l
                WHERE l.LocationCode = h.LocationCode
                  AND h.EventStartDate >= l.EffectiveDate
                  AND h.EventStartDate <  l.ExpiryDate
                ORDER BY l.EffectiveDate DESC
            ) locStart
        ),
        AllCandidates AS (
            SELECT * FROM RainEvents
            UNION ALL
            SELECT * FROM HeatEvents
        ),
        MatchedContracts AS (
            SELECT
                e.EventType,
                e.EventStartDateKey,
                e.EventEndDateKey,
                e.EventStartDate,
                e.EventEndDate,
                e.YearNumber,
                c.ContractKey,
                c.ContractNo,
                e.LocationKey,
                e.EventDays,
                e.ConfirmedRain_mm,
                e.MaxTemp_C,
                e.BaseStatus,
                c.SumInsured_VND,
                COALESCE(pt.PayoutTierKey, -1) AS PayoutTierKey,
                COALESCE(pt.PayoutRate, 0.0000) AS PayoutRate,
                CAST(ROUND(c.SumInsured_VND * COALESCE(pt.PayoutRate, 0.0000), 0) AS DECIMAL(18,0)) AS RawAmount
            FROM AllCandidates e
            INNER JOIN core.DimContract c
                ON c.LocationCode = e.LocationCode
               AND c.ProductCode  = e.EventType
               AND e.EventStartDate >= c.PolicyStartDate
               AND e.EventStartDate <= c.PolicyEndDate
               AND e.EventStartDate >= c.EffectiveDate
               AND e.EventStartDate <  c.ExpiryDate
               AND c.ContractKey <> -1
            LEFT JOIN core.DimPayoutTier pt
                ON pt.ProductCode = e.EventType
               AND (
                      (e.EventType = N'MUA' AND e.ConfirmedRain_mm IS NOT NULL
                       AND e.ConfirmedRain_mm > pt.LowerBound
                       AND (pt.UpperBound IS NULL OR e.ConfirmedRain_mm <= pt.UpperBound))
                   OR (e.EventType = N'NANG'
                       AND e.EventDays >= pt.LowerBound
                       AND (pt.UpperBound IS NULL OR e.EventDays <= pt.UpperBound))
                   )
        ),
        CappedPayouts AS (
            SELECT
                *,
                SUM(RawAmount) OVER (
                    PARTITION BY ContractNo, YearNumber
                    ORDER BY EventStartDateKey, EventType
                    ROWS BETWEEN UNBOUNDED PRECEDING AND 1 PRECEDING
                ) AS PrevYearPaid
            FROM MatchedContracts
        )
        SELECT
            EventType,
            EventStartDateKey,
            EventEndDateKey,
            @LoadDateKey AS DetectedDateKey,
            CASE WHEN BaseStatus = N'Đã chi trả' THEN EventEndDateKey ELSE 19000101 END AS ClosedDateKey,
            ContractKey,
            LocationKey,
            PayoutTierKey,
            EventDays,
            ConfirmedRain_mm,
            MaxTemp_C,
            PayoutRate,
            CASE
                WHEN RawAmount = 0 THEN 0
                WHEN COALESCE(PrevYearPaid, 0) >= SumInsured_VND THEN 0
                WHEN COALESCE(PrevYearPaid, 0) + RawAmount > SumInsured_VND
                    THEN SumInsured_VND - COALESCE(PrevYearPaid, 0)
                ELSE RawAmount
            END AS PayoutAmount_VND,
            CASE
                WHEN RawAmount > 0 AND COALESCE(PrevYearPaid, 0) >= SumInsured_VND THEN N'Vượt trần 100%'
                ELSE BaseStatus
            END AS Status,
            ContractNo AS ContractNo_DD
        INTO #PayoutUpsert
        FROM CappedPayouts;

        -- Khop theo ContractNo_DD + EventType + EventStartDateKey de SDBS SCD2 doi ContractKey khong sinh chi tra kep
        UPDATE fp
        SET fp.ContractKey      = p.ContractKey,
            fp.LocationKey      = p.LocationKey,
            fp.EventEndDateKey  = p.EventEndDateKey,
            fp.ClosedDateKey    = p.ClosedDateKey,
            fp.PayoutTierKey    = p.PayoutTierKey,
            fp.EventDays        = p.EventDays,
            fp.ConfirmedRain_mm = p.ConfirmedRain_mm,
            fp.MaxTemp_C        = p.MaxTemp_C,
            fp.PayoutRate       = p.PayoutRate,
            fp.PayoutAmount_VND = p.PayoutAmount_VND,
            fp.Status           = p.Status,
            fp.BatchId_DD       = @BatchId,
            fp.UpdatedAt        = @NowUtc
        FROM core.FactPayoutEvent fp
        INNER JOIN #PayoutUpsert p
            ON fp.ContractNo_DD     = p.ContractNo_DD
           AND fp.EventType         = p.EventType
           AND fp.EventStartDateKey = p.EventStartDateKey
        WHERE fp.ContractKey                    <> p.ContractKey
           OR fp.LocationKey                    <> p.LocationKey
           OR fp.EventEndDateKey                <> p.EventEndDateKey
           OR fp.ClosedDateKey                  <> p.ClosedDateKey
           OR fp.PayoutTierKey                  <> p.PayoutTierKey
           OR fp.EventDays                      <> p.EventDays
           OR COALESCE(fp.ConfirmedRain_mm,-1)  <> COALESCE(p.ConfirmedRain_mm,-1)
           OR COALESCE(fp.MaxTemp_C,-999)       <> COALESCE(p.MaxTemp_C,-999)
           OR fp.PayoutRate                     <> p.PayoutRate
           OR fp.PayoutAmount_VND               <> p.PayoutAmount_VND
           OR fp.Status                         <> p.Status;

        INSERT INTO core.FactPayoutEvent (
            EventType, EventStartDateKey, EventEndDateKey, DetectedDateKey, ClosedDateKey,
            ContractKey, LocationKey, PayoutTierKey, EventDays, ConfirmedRain_mm, MaxTemp_C,
            PayoutRate, PayoutAmount_VND, Status, ContractNo_DD, BatchId_DD, UpdatedAt
        )
        SELECT
            p.EventType, p.EventStartDateKey, p.EventEndDateKey, p.DetectedDateKey, p.ClosedDateKey,
            p.ContractKey, p.LocationKey, p.PayoutTierKey, p.EventDays, p.ConfirmedRain_mm, p.MaxTemp_C,
            p.PayoutRate, p.PayoutAmount_VND, p.Status, p.ContractNo_DD, @BatchId, @NowUtc
        FROM #PayoutUpsert p
        WHERE NOT EXISTS (
            SELECT 1 FROM core.FactPayoutEvent fp
            WHERE fp.ContractNo_DD     = p.ContractNo_DD
              AND fp.EventType         = p.EventType
              AND fp.EventStartDateKey = p.EventStartDateKey
        );
    END;

    -- 6. Cap nhat Factless Fact FactContractCoverage (diem cong +5)
    INSERT INTO core.FactContractCoverage (DateKey, ContractKey, LocationKey)
    SELECT DISTINCT a.DateKey, c.ContractKey, a.LocationKey
    FROM #AffectedDays a
    INNER JOIN core.DimDate dt    ON a.DateKey     = dt.DateKey
    INNER JOIN core.DimLocation l ON a.LocationKey = l.LocationKey
    INNER JOIN core.DimContract c
        ON c.LocationCode = l.LocationCode
       AND dt.FullDate >= c.PolicyStartDate
       AND dt.FullDate <= c.PolicyEndDate
       AND dt.FullDate >= c.EffectiveDate
       AND dt.FullDate <  c.ExpiryDate
       AND c.ContractKey <> -1
    WHERE l.LocationKey <> -1
      AND NOT EXISTS (
          SELECT 1 FROM core.FactContractCoverage fcc
          WHERE fcc.DateKey = a.DateKey
            AND fcc.ContractKey = c.ContractKey
            AND fcc.LocationKey = a.LocationKey
      );

    -- 7. Lop 4: cap nhat Watermark (chi lay gio co gia tri khac NULL)
    ;WITH NonNullMax AS (
        SELECT
            SourceCode,
            LocationCode,
            MAX(ObservationUtc) AS MaxValidUtc
        FROM #Resolved
        WHERE Temperature_C IS NOT NULL
           OR Dewpoint_C    IS NOT NULL
           OR Humidity_Pct  IS NOT NULL
           OR Precip_mm     IS NOT NULL
           OR WindSpeed_ms  IS NOT NULL
        GROUP BY SourceCode, LocationCode
    )
    MERGE etl.Watermark AS tgt
    USING NonNullMax AS src
    ON tgt.SourceCode = src.SourceCode AND tgt.LocationCode = src.LocationCode
    WHEN MATCHED AND src.MaxValidUtc > tgt.LastDataUtc THEN
        UPDATE SET LastDataUtc = src.MaxValidUtc,
                   LastSuccessBatchId = @BatchId,
                   UpdatedAt = @NowUtc
    WHEN NOT MATCHED THEN
        INSERT (SourceCode, LocationCode, LastDataUtc, LastSuccessBatchId, UpdatedAt)
        VALUES (src.SourceCode, src.LocationCode, src.MaxValidUtc, @BatchId, @NowUtc);

    -- 8. Cap nhat FileLog & BatchLog, don StgWeatherHourly
    ;WITH FileCounts AS (
        SELECT FileId, COUNT(*) AS Cnt
        FROM etl.StgWeatherHourly
        WHERE BatchId = @BatchId AND FileId IS NOT NULL
        GROUP BY FileId
    )
    UPDATE fl
    SET fl.Status   = N'LOADED',
        fl.BatchId  = @BatchId,
        fl.RowsRead = fc.Cnt
    FROM etl.FileLog fl
    INNER JOIN FileCounts fc ON fl.FileId = fc.FileId;

    UPDATE etl.BatchLog
    SET EndedAt      = @NowUtc,
        Status       = N'SUCCESS',
        RowsRead     = @RowsRead,
        RowsInserted = @RowsInserted,
        RowsUpdated  = @RowsUpdated,
        RowsSkipped  = @RowsSkipped,
        RowsRejected = @RowsRejected
    WHERE BatchId = @BatchId;

    DELETE FROM etl.StgWeatherHourly WHERE BatchId = @BatchId;

    COMMIT TRAN;
END;
GO

IF EXISTS (SELECT 1 FROM sys.key_constraints WHERE name = N'UQ_etl_FileLog_Hash' AND parent_object_id = OBJECT_ID(N'etl.FileLog'))
    ALTER TABLE etl.FileLog DROP CONSTRAINT UQ_etl_FileLog_Hash;
GO
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'UQ_etl_FileLog_Hash' AND object_id = OBJECT_ID(N'etl.FileLog'))
    CREATE UNIQUE NONCLUSTERED INDEX UQ_etl_FileLog_Hash
        ON etl.FileLog (SourceCode, FileHash)
        WHERE Status IN (N'NEW', N'LOADED');
GO
