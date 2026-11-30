-- ============================================================================
-- 07_kiemthu.sql
-- Cac truy van kiem thu bat buoc (Muc 9) va doi chieu ma tran IS237 (Muc 11).
-- ============================================================================
USE [PJICO_DWH];
GO
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

-- 1. Khong co khoa grain trung trong FactWeatherHourly: phai tra ve 0 dong
SELECT DateKey, HourKey, LocationKey, SourceKey, COUNT(*) AS SoDong
FROM core.FactWeatherHourly
GROUP BY DateKey, HourKey, LocationKey, SourceKey
HAVING COUNT(*) > 1;

-- 2. Dau van tay cua FactWeatherHourly: chay truoc va sau khi chay lai ETL, ket qua phai bang nhau
SELECT COUNT(*) AS SoDong,
       SUM(Precip_mm) AS TongLuongMua,
       CHECKSUM_AGG(CHECKSUM(DateKey, HourKey, LocationKey, SourceKey,
                             Temperature_C, Humidity_Pct, Precip_mm, WindSpeed_ms)) AS VanTay
FROM core.FactWeatherHourly;

-- 3. Moi diem chi co mot phien ban hien hanh: phai tra ve 0 dong
SELECT LocationCode
FROM core.DimLocation
WHERE IsCurrent = 1
GROUP BY LocationCode
HAVING COUNT(*) > 1;

-- 4. Khong chi tra hai lan cho mot su kien: phai tra ve 0 dong
SELECT ContractKey, EventType, EventStartDateKey, COUNT(*) AS SoDong
FROM core.FactPayoutEvent
GROUP BY ContractKey, EventType, EventStartDateKey
HAVING COUNT(*) > 1;

-- 4b. Khong chi tra hai lan theo so hop dong goc (ke ca khi SDBS SCD2 doi ContractKey): phai tra ve 0 dong
SELECT ContractNo_DD, EventType, EventStartDateKey, COUNT(*) AS SoDong
FROM core.FactPayoutEvent
GROUP BY ContractNo_DD, EventType, EventStartDateKey
HAVING COUNT(*) > 1;

-- 5. Kiem tra NULL trong Dimension (dong 25 ma tran): dem so dong co FK = -1 hoac 19000101
SELECT
    SUM(CASE WHEN DateKey = 19000101 THEN 1 ELSE 0 END) AS FkDate_KhongXacDinh,
    SUM(CASE WHEN HourKey = -1       THEN 1 ELSE 0 END) AS FkHour_KhongXacDinh,
    SUM(CASE WHEN LocationKey = -1   THEN 1 ELSE 0 END) AS FkLocation_KhongXacDinh,
    SUM(CASE WHEN SourceKey = -1     THEN 1 ELSE 0 END) AS FkSource_KhongXacDinh,
    SUM(CASE WHEN DataFlagKey = -1   THEN 1 ELSE 0 END) AS FkDataFlag_KhongXacDinh
FROM core.FactWeatherHourly;

-- 6. Kiem tra NULL trong Fact (dong 16 ma tran): so sanh AVG dung (bo NULL) vs sai (thay NULL = 0)
SELECT
    s.SourceCode,
    COUNT(*) AS TongDong,
    COUNT(f.Temperature_C) AS SoDongCoNhietDo,
    AVG(f.Temperature_C) AS AvgDung_BoNull,
    AVG(COALESCE(f.Temperature_C, 0.0)) AS AvgSai_ThayNullBang0
FROM core.FactWeatherHourly f
INNER JOIN core.DimSource s ON f.SourceKey = s.SourceKey
GROUP BY s.SourceCode;

-- 7. Kiem tra Junk Dimension DimDataFlag (dong 29 ma tran)
SELECT DataFlagKey, Channel, ReportType, Completeness
FROM core.DimDataFlag
ORDER BY DataFlagKey;

-- 8. Kiem tra Factless Fact FactContractCoverage (dong 22 ma tran):
--    Diem co hop dong con hieu luc nhung khong co su kien chi tra
SELECT DISTINCT
    c.ContractNo,
    l.LocationCode,
    l.LocationName
FROM core.FactContractCoverage fcc
INNER JOIN core.DimContract c ON fcc.ContractKey = c.ContractKey
INNER JOIN core.DimLocation l ON fcc.LocationKey = l.LocationKey
WHERE NOT EXISTS (
    SELECT 1
    FROM core.FactPayoutEvent fpe
    WHERE fpe.ContractKey = fcc.ContractKey
);

-- 9. Do thoi gian truy van tong hop (dong 48 ma tran: Columnstore)
SET STATISTICS TIME, IO ON;
SELECT
    d.YearNumber,
    l.LocationCode,
    s.SourceCode,
    AVG(f.Temperature_C) AS NhietDoTB,
    SUM(f.Precip_mm)     AS TongLuongMua_TheoNguon
FROM core.FactWeatherHourly f
INNER JOIN core.DimDate d     ON f.DateKey     = d.DateKey
INNER JOIN core.DimLocation l ON f.LocationKey = l.LocationKey
INNER JOIN core.DimSource s   ON f.SourceKey   = s.SourceKey
GROUP BY d.YearNumber, l.LocationCode, s.SourceCode;
SET STATISTICS TIME, IO OFF;
GO
