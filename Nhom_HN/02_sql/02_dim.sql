-- ============================================================================
-- 02_dim.sql
-- Tao 7 bang Dimension trong schema core, cac View role-playing cho DimDate,
-- va nap du lieu tinh (DimDate, DimHour, DimSource, DimPayoutTier, dong -1).
-- ============================================================================
USE [PJICO_DWH];
GO

-- 1. DimDate (SCD Type 0)
IF OBJECT_ID(N'core.DimDate', N'U') IS NULL
BEGIN
    CREATE TABLE core.DimDate (
        DateKey       INT          NOT NULL CONSTRAINT PK_DimDate PRIMARY KEY,
        FullDate      DATE         NOT NULL,
        DayOfMonth    TINYINT      NOT NULL,
        DayOfWeekNum  TINYINT      NOT NULL, -- 1 = Thu Hai .. 7 = Chu Nhat
        DayName       NVARCHAR(20) NOT NULL,
        WeekOfYear    TINYINT      NOT NULL,
        MonthNumber   TINYINT      NOT NULL,
        MonthName     NVARCHAR(20) NOT NULL,
        QuarterNumber TINYINT      NOT NULL,
        YearNumber    SMALLINT     NOT NULL,
        YearQuarter   NVARCHAR(10) NOT NULL,
        YearMonth     CHAR(7)      NOT NULL,
        IsWeekend     BIT          NOT NULL,
        IsHoliday     BIT          NOT NULL,
        HolidayName   NVARCHAR(100) NULL
    );
END;
GO

-- Dong dac biet 19000101 "Khong xac dinh"
IF NOT EXISTS (SELECT 1 FROM core.DimDate WHERE DateKey = 19000101)
BEGIN
    INSERT INTO core.DimDate (
        DateKey, FullDate, DayOfMonth, DayOfWeekNum, DayName, WeekOfYear,
        MonthNumber, MonthName, QuarterNumber, YearNumber, YearQuarter, YearMonth,
        IsWeekend, IsHoliday, HolidayName
    )
    VALUES (
        19000101, '1900-01-01', 1, 1, N'Không xác định', 1,
        1, N'Không xác định', 1, 1900, N'1900-Q1', '1900-01',
        0, 0, NULL
    );
END;
GO

-- Nap truoc 2020-01-01 den 2030-12-31 (4018 ngay)
;WITH D0 AS (SELECT 0 AS n UNION ALL SELECT 1),
      D1 AS (SELECT a.n FROM D0 a CROSS JOIN D0 b CROSS JOIN D0 c CROSS JOIN D0 d),
      Nums AS (
          SELECT TOP (4018) ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) - 1 AS idx
          FROM D1 a CROSS JOIN D1 b CROSS JOIN D1 c
      ),
      Dates AS (
          SELECT DATEADD(DAY, idx, CAST('2020-01-01' AS DATE)) AS d
          FROM Nums
      ),
      TetDates AS (
          SELECT CAST(v AS DATE) AS HolidayDate, N'Tết Nguyên Đán' AS HolidayName
          FROM (VALUES
              ('2020-01-25'),('2020-01-26'),('2020-01-27'),('2020-01-28'),('2020-01-29'),
              ('2021-02-12'),('2021-02-13'),('2021-02-14'),('2021-02-15'),('2021-02-16'),
              ('2022-02-01'),('2022-02-02'),('2022-02-03'),('2022-02-04'),('2022-02-05'),
              ('2023-01-22'),('2023-01-23'),('2023-01-24'),('2023-01-25'),('2023-01-26'),
              ('2024-02-10'),('2024-02-11'),('2024-02-12'),('2024-02-13'),('2024-02-14'),
              ('2025-01-29'),('2025-01-30'),('2025-01-31'),('2025-02-01'),('2025-02-02'),
              ('2026-02-17'),('2026-02-18'),('2026-02-19'),('2026-02-20'),('2026-02-21'),
              ('2027-02-06'),('2027-02-07'),('2027-02-08'),('2027-02-09'),('2027-02-10'),
              ('2028-01-26'),('2028-01-27'),('2028-01-28'),('2028-01-29'),('2028-01-30'),
              ('2029-02-13'),('2029-02-14'),('2029-02-15'),('2029-02-16'),('2029-02-17'),
              ('2030-02-03'),('2030-02-04'),('2030-02-05'),('2030-02-06'),('2030-02-07')
          ) AS t(v)
      ),
      Enriched AS (
          SELECT
              CONVERT(INT, CONVERT(CHAR(8), d, 112)) AS DateKey,
              d AS FullDate,
              CAST(DAY(d) AS TINYINT) AS DayOfMonth,
              CAST(((DATEDIFF(DAY, '19000101', d) % 7) + 7) % 7 + 1 AS TINYINT) AS DowIso,
              CAST(DATEPART(ISO_WEEK, d) AS TINYINT) AS WeekOfYear,
              CAST(MONTH(d) AS TINYINT) AS MonthNumber,
              CAST(DATEPART(QUARTER, d) AS TINYINT) AS QuarterNumber,
              CAST(YEAR(d) AS SMALLINT) AS YearNumber,
              t.HolidayName AS TetName
          FROM Dates
          LEFT JOIN TetDates t ON t.HolidayDate = d
      )
INSERT INTO core.DimDate (
    DateKey, FullDate, DayOfMonth, DayOfWeekNum, DayName, WeekOfYear,
    MonthNumber, MonthName, QuarterNumber, YearNumber, YearQuarter, YearMonth,
    IsWeekend, IsHoliday, HolidayName
)
SELECT
    e.DateKey,
    e.FullDate,
    e.DayOfMonth,
    e.DowIso,
    CASE e.DowIso
        WHEN 1 THEN N'Thứ Hai'
        WHEN 2 THEN N'Thứ Ba'
        WHEN 3 THEN N'Thứ Tư'
        WHEN 4 THEN N'Thứ Năm'
        WHEN 5 THEN N'Thứ Sáu'
        WHEN 6 THEN N'Thứ Bảy'
        ELSE N'Chủ Nhật'
    END,
    e.WeekOfYear,
    e.MonthNumber,
    CONCAT(N'Tháng ', e.MonthNumber),
    e.QuarterNumber,
    e.YearNumber,
    CONCAT(e.YearNumber, N'-Q', e.QuarterNumber),
    CONVERT(CHAR(7), e.FullDate, 120),
    CASE WHEN e.DowIso IN (6, 7) THEN 1 ELSE 0 END,
    CASE
        WHEN e.TetName IS NOT NULL THEN 1
        WHEN e.MonthNumber = 1 AND e.DayOfMonth = 1 THEN 1
        WHEN e.MonthNumber = 4 AND e.DayOfMonth = 30 THEN 1
        WHEN e.MonthNumber = 5 AND e.DayOfMonth = 1 THEN 1
        WHEN e.MonthNumber = 9 AND e.DayOfMonth = 2 THEN 1
        ELSE 0
    END,
    COALESCE(
        e.TetName,
        CASE
            WHEN e.MonthNumber = 1 AND e.DayOfMonth = 1 THEN N'Tết Dương lịch'
            WHEN e.MonthNumber = 4 AND e.DayOfMonth = 30 THEN N'Ngày Giải phóng miền Nam'
            WHEN e.MonthNumber = 5 AND e.DayOfMonth = 1 THEN N'Ngày Quốc tế Lao động'
            WHEN e.MonthNumber = 9 AND e.DayOfMonth = 2 THEN N'Ngày Quốc khánh'
            ELSE NULL
        END
    )
FROM Enriched e
WHERE NOT EXISTS (SELECT 1 FROM core.DimDate d WHERE d.DateKey = e.DateKey);
GO

-- Role-playing views cho DimDate
CREATE OR ALTER VIEW core.vDimDate_Load AS
SELECT DateKey, FullDate, DayOfMonth, DayOfWeekNum, DayName, WeekOfYear,
       MonthNumber, MonthName, QuarterNumber, YearNumber, YearQuarter, YearMonth,
       IsWeekend, IsHoliday, HolidayName
FROM core.DimDate;
GO

CREATE OR ALTER VIEW core.vDimDate_EventStart AS
SELECT DateKey, FullDate, DayOfMonth, DayOfWeekNum, DayName, WeekOfYear,
       MonthNumber, MonthName, QuarterNumber, YearNumber, YearQuarter, YearMonth,
       IsWeekend, IsHoliday, HolidayName
FROM core.DimDate;
GO

CREATE OR ALTER VIEW core.vDimDate_EventEnd AS
SELECT DateKey, FullDate, DayOfMonth, DayOfWeekNum, DayName, WeekOfYear,
       MonthNumber, MonthName, QuarterNumber, YearNumber, YearQuarter, YearMonth,
       IsWeekend, IsHoliday, HolidayName
FROM core.DimDate;
GO

CREATE OR ALTER VIEW core.vDimDate_Detected AS
SELECT DateKey, FullDate, DayOfMonth, DayOfWeekNum, DayName, WeekOfYear,
       MonthNumber, MonthName, QuarterNumber, YearNumber, YearQuarter, YearMonth,
       IsWeekend, IsHoliday, HolidayName
FROM core.DimDate;
GO

CREATE OR ALTER VIEW core.vDimDate_Closed AS
SELECT DateKey, FullDate, DayOfMonth, DayOfWeekNum, DayName, WeekOfYear,
       MonthNumber, MonthName, QuarterNumber, YearNumber, YearQuarter, YearMonth,
       IsWeekend, IsHoliday, HolidayName
FROM core.DimDate;
GO

-- 2. DimHour (SCD Type 0)
IF OBJECT_ID(N'core.DimHour', N'U') IS NULL
BEGIN
    CREATE TABLE core.DimHour (
        HourKey   INT          NOT NULL CONSTRAINT PK_DimHour PRIMARY KEY,
        HourLabel NVARCHAR(20) NOT NULL,
        TimeOfDay NVARCHAR(20) NOT NULL
    );
END;
GO

IF NOT EXISTS (SELECT 1 FROM core.DimHour WHERE HourKey = -1)
    INSERT INTO core.DimHour (HourKey, HourLabel, TimeOfDay) VALUES (-1, N'Không xác định', N'Không xác định');

;WITH H AS (
    SELECT 0 AS hr
    UNION ALL
    SELECT hr + 1 FROM H WHERE hr < 23
)
INSERT INTO core.DimHour (HourKey, HourLabel, TimeOfDay)
SELECT
    hr,
    RIGHT('0' + CAST(hr AS VARCHAR(2)), 2) + ':00',
    CASE
        WHEN hr BETWEEN 0 AND 5 THEN N'Đêm'
        WHEN hr BETWEEN 6 AND 11 THEN N'Sáng'
        WHEN hr BETWEEN 12 AND 17 THEN N'Chiều'
        ELSE N'Tối'
    END
FROM H
WHERE NOT EXISTS (SELECT 1 FROM core.DimHour d WHERE d.HourKey = H.hr);
GO

-- 3. DimLocation (SCD Type 1 + Type 2 + Type 3, phang Diem -> Tinh -> Vung)
IF OBJECT_ID(N'core.DimLocation', N'U') IS NULL
BEGIN
    CREATE TABLE core.DimLocation (
        LocationKey             INT            IDENTITY(1,1) NOT NULL CONSTRAINT PK_DimLocation PRIMARY KEY,
        LocationCode            NVARCHAR(20)   NOT NULL,
        LocationName            NVARCHAR(100)  NOT NULL,
        Lat                     DECIMAL(9,6)   NOT NULL,
        Long                    DECIMAL(9,6)   NOT NULL,
        StationIcao             CHAR(4)        NOT NULL,
        StationDistance_km      DECIMAL(8,2)   NOT NULL,
        IsStationRepresentative BIT            NOT NULL,
        CatalogVersion          NVARCHAR(10)   NOT NULL, -- 'v1' | 'v2' | 'UNK'
        ProvinceCode            INT            NOT NULL,
        ProvinceName            NVARCHAR(100)  NOT NULL,
        DivisionType            NVARCHAR(50)   NOT NULL,
        RegionName              NVARCHAR(20)   NOT NULL,
        ProvinceRegion          NVARCHAR(130)  NOT NULL,
        ProvinceCodePrev        INT            NULL,
        ProvinceNamePrev        NVARCHAR(100)  NULL,
        EffectiveDate           DATE           NOT NULL,
        ExpiryDate              DATE           NOT NULL,
        IsCurrent               BIT            NOT NULL,
        CONSTRAINT UQ_DimLocation_NaturalEff UNIQUE (LocationCode, EffectiveDate)
    );
END;
GO

IF NOT EXISTS (SELECT 1 FROM core.DimLocation WHERE LocationKey = -1)
BEGIN
    SET IDENTITY_INSERT core.DimLocation ON;
    INSERT INTO core.DimLocation (
        LocationKey, LocationCode, LocationName, Lat, Long, StationIcao,
        StationDistance_km, IsStationRepresentative, CatalogVersion,
        ProvinceCode, ProvinceName, DivisionType, RegionName, ProvinceRegion,
        ProvinceCodePrev, ProvinceNamePrev, EffectiveDate, ExpiryDate, IsCurrent
    )
    VALUES (
        -1, N'UNK', N'Không xác định', 0, 0, 'UNKN',
        0, 0, N'UNK',
        -1, N'Chưa xác định', N'Không xác định', N'Không xác định', N'Chưa xác định – Không xác định',
        -1, N'Chưa xác định', '1900-01-01', '2100-01-01', 1
    );
    SET IDENTITY_INSERT core.DimLocation OFF;
END;
GO

-- 4. DimSource (SCD Type 0)
IF OBJECT_ID(N'core.DimSource', N'U') IS NULL
BEGIN
    CREATE TABLE core.DimSource (
        SourceKey        INT           NOT NULL CONSTRAINT PK_DimSource PRIMARY KEY,
        SourceCode       NVARCHAR(20)  NOT NULL CONSTRAINT UQ_DimSource_Code UNIQUE,
        SourceName       NVARCHAR(100) NOT NULL,
        DataNature       NVARCHAR(120) NOT NULL,
        DataFormat       NVARCHAR(50)  NOT NULL,
        Resolution       NVARCHAR(50)  NOT NULL,
        HasPrecipitation BIT           NOT NULL
    );
END;
GO

MERGE core.DimSource AS tgt
USING (VALUES
    (-1, N'UNK',   N'Không xác định',            N'Không xác định',                              N'N/A',          N'N/A',     0),
    ( 1, N'OM',    N'Open-Meteo',                N'Mô hình dự báo kết hợp tái phân tích ERA5', N'JSON',         N'1 giờ',   1),
    ( 2, N'METAR', N'METAR (AWC / IEM)',         N'Quan trắc thực tế tại sân bay',               N'XML / CSV',    N'30 phút', 0),
    ( 3, N'NP',    N'NASA POWER',                N'Tái phân tích vệ tinh MERRA-2',               N'CSV',          N'1 giờ',   1)
) AS src (SourceKey, SourceCode, SourceName, DataNature, DataFormat, Resolution, HasPrecipitation)
ON tgt.SourceKey = src.SourceKey
WHEN MATCHED THEN
    UPDATE SET SourceCode = src.SourceCode, SourceName = src.SourceName,
               DataNature = src.DataNature, DataFormat = src.DataFormat,
               Resolution = src.Resolution, HasPrecipitation = src.HasPrecipitation
WHEN NOT MATCHED THEN
    INSERT (SourceKey, SourceCode, SourceName, DataNature, DataFormat, Resolution, HasPrecipitation)
    VALUES (src.SourceKey, src.SourceCode, src.SourceName, src.DataNature, src.DataFormat, src.Resolution, src.HasPrecipitation);
GO

-- 5. DimDataFlag (Junk dimension; chi sinh to hop co that trong du lieu)
IF OBJECT_ID(N'core.DimDataFlag', N'U') IS NULL
BEGIN
    CREATE TABLE core.DimDataFlag (
        DataFlagKey  INT          IDENTITY(1,1) NOT NULL CONSTRAINT PK_DimDataFlag PRIMARY KEY,
        Channel      NVARCHAR(30) NOT NULL, -- 'Định kỳ' | 'Lịch sử' | 'Không xác định'
        ReportType   NVARCHAR(30) NOT NULL, -- 'Gốc' | 'Sửa – COR' | 'Không xác định'
        Completeness NVARCHAR(30) NOT NULL, -- 'Đủ' | 'Thiếu một phần' | 'Không xác định'
        CONSTRAINT UQ_DimDataFlag_Combo UNIQUE (Channel, ReportType, Completeness)
    );
END;
GO

IF NOT EXISTS (SELECT 1 FROM core.DimDataFlag WHERE DataFlagKey = -1)
BEGIN
    SET IDENTITY_INSERT core.DimDataFlag ON;
    INSERT INTO core.DimDataFlag (DataFlagKey, Channel, ReportType, Completeness)
    VALUES (-1, N'Không xác định', N'Không xác định', N'Không xác định');
    SET IDENTITY_INSERT core.DimDataFlag OFF;
END;
GO

-- 6. DimContract (SCD Type 2 cho SoTienBaoHiem, SCD Type 1 cho KhachHang)
IF OBJECT_ID(N'core.DimContract', N'U') IS NULL
BEGIN
    CREATE TABLE core.DimContract (
        ContractKey     INT           IDENTITY(1,1) NOT NULL CONSTRAINT PK_DimContract PRIMARY KEY,
        ContractNo      NVARCHAR(50)  NOT NULL,
        CustomerName    NVARCHAR(150) NOT NULL,
        LocationCode    NVARCHAR(20)  NOT NULL,
        ProductCode     NVARCHAR(10)  NOT NULL, -- 'MUA' | 'NANG' | 'UNK'
        SumInsured_VND  DECIMAL(18,0) NOT NULL,
        PolicyStartDate DATE          NOT NULL,
        PolicyEndDate   DATE          NOT NULL,
        EffectiveDate   DATE          NOT NULL,
        ExpiryDate      DATE          NOT NULL,
        IsCurrent       BIT           NOT NULL,
        CONSTRAINT UQ_DimContract_NaturalEff UNIQUE (ContractNo, EffectiveDate)
    );
END;
GO

IF NOT EXISTS (SELECT 1 FROM core.DimContract WHERE ContractKey = -1)
BEGIN
    SET IDENTITY_INSERT core.DimContract ON;
    INSERT INTO core.DimContract (
        ContractKey, ContractNo, CustomerName, LocationCode, ProductCode,
        SumInsured_VND, PolicyStartDate, PolicyEndDate, EffectiveDate, ExpiryDate, IsCurrent
    )
    VALUES (
        -1, N'UNK', N'Không xác định', N'UNK', N'UNK',
        0, '1900-01-01', '1900-01-01', '1900-01-01', '2100-01-01', 1
    );
    SET IDENTITY_INSERT core.DimContract OFF;
END;
GO

-- 7. DimPayoutTier (Quy tac chi tra nam trong du lieu)
IF OBJECT_ID(N'core.DimPayoutTier', N'U') IS NULL
BEGIN
    CREATE TABLE core.DimPayoutTier (
        PayoutTierKey INT          NOT NULL CONSTRAINT PK_DimPayoutTier PRIMARY KEY,
        ProductCode   NVARCHAR(10) NOT NULL,
        TierName      NVARCHAR(80) NOT NULL,
        LowerBound    DECIMAL(10,2) NOT NULL, -- > LowerBound (MUA) hoac >= LowerBound (NANG)
        UpperBound    DECIMAL(10,2) NULL,     -- <= UpperBound (NULL = khong gioi han tren)
        PayoutRate    DECIMAL(5,4)  NOT NULL
    );
END;
GO

MERGE core.DimPayoutTier AS tgt
USING (VALUES
    (-1, N'UNK',  N'Không xác định',               0.00,   NULL,   0.0000),
    ( 1, N'MUA',  N'Mưa rất to 100 < R ≤ 150 mm', 100.00, 150.00, 0.2000),
    ( 2, N'MUA',  N'Mưa rất to 150 < R ≤ 200 mm', 150.00, 200.00, 0.4000),
    ( 3, N'MUA',  N'Mưa rất to R > 200 mm',       200.00, NULL,   0.7000),
    ( 4, N'NANG', N'Nắng nóng gay gắt 3–4 ngày',    3.00,   4.00, 0.1000),
    ( 5, N'NANG', N'Nắng nóng gay gắt 5–6 ngày',    5.00,   6.00, 0.2500),
    ( 6, N'NANG', N'Nắng nóng gay gắt từ 7 ngày',   7.00,   NULL, 0.5000)
) AS src (PayoutTierKey, ProductCode, TierName, LowerBound, UpperBound, PayoutRate)
ON tgt.PayoutTierKey = src.PayoutTierKey
WHEN MATCHED THEN
    UPDATE SET ProductCode = src.ProductCode, TierName = src.TierName,
               LowerBound = src.LowerBound, UpperBound = src.UpperBound,
               PayoutRate = src.PayoutRate
WHEN NOT MATCHED THEN
    INSERT (PayoutTierKey, ProductCode, TierName, LowerBound, UpperBound, PayoutRate)
    VALUES (src.PayoutTierKey, src.ProductCode, src.TierName, src.LowerBound, src.UpperBound, src.PayoutRate);
GO
