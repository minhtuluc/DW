-- ============================================================================
-- 06_index.sql
-- Tao Unique Index chong trung khoa grain (luoi an toan cuoi cung),
-- Filtered Unique Index cho SCD Type 2, B-tree Index va Columnstore Index.
-- ============================================================================
USE [PJICO_DWH];
GO
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

-- 1. Unique Index tren khoa grain cua 3 bang Fact
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'UX_FactWeatherHourly_Grain' AND object_id = OBJECT_ID(N'core.FactWeatherHourly'))
    CREATE UNIQUE NONCLUSTERED INDEX UX_FactWeatherHourly_Grain
        ON core.FactWeatherHourly (DateKey, HourKey, LocationKey, SourceKey);
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'UX_FactWeatherDaily_Grain' AND object_id = OBJECT_ID(N'core.FactWeatherDaily'))
    CREATE UNIQUE NONCLUSTERED INDEX UX_FactWeatherDaily_Grain
        ON core.FactWeatherDaily (DateKey, LocationKey, SourceKey);
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'UX_FactPayoutEvent_Grain' AND object_id = OBJECT_ID(N'core.FactPayoutEvent'))
    CREATE UNIQUE NONCLUSTERED INDEX UX_FactPayoutEvent_Grain
        ON core.FactPayoutEvent (ContractKey, EventType, EventStartDateKey);
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'UX_FactPayoutEvent_ContractNoGrain' AND object_id = OBJECT_ID(N'core.FactPayoutEvent'))
    CREATE UNIQUE NONCLUSTERED INDEX UX_FactPayoutEvent_ContractNoGrain
        ON core.FactPayoutEvent (ContractNo_DD, EventType, EventStartDateKey);
GO

-- 2. Filtered Unique Index: moi LocationCode / ContractNo chi co toi da 1 dong IsCurrent = 1
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'UX_DimLocation_Current' AND object_id = OBJECT_ID(N'core.DimLocation'))
    CREATE UNIQUE NONCLUSTERED INDEX UX_DimLocation_Current
        ON core.DimLocation (LocationCode)
        WHERE IsCurrent = 1;
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'UX_DimContract_Current' AND object_id = OBJECT_ID(N'core.DimContract'))
    CREATE UNIQUE NONCLUSTERED INDEX UX_DimContract_Current
        ON core.DimContract (ContractNo)
        WHERE IsCurrent = 1;
GO

-- 3. B-tree Index ho tro loc theo ngay nap, lo nap va thoi diem UTC
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_FactWeatherHourly_LoadDate' AND object_id = OBJECT_ID(N'core.FactWeatherHourly'))
    CREATE NONCLUSTERED INDEX IX_FactWeatherHourly_LoadDate
        ON core.FactWeatherHourly (LoadDateKey)
        INCLUDE (LocationKey, SourceKey);
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_FactWeatherHourly_Batch' AND object_id = OBJECT_ID(N'core.FactWeatherHourly'))
    CREATE NONCLUSTERED INDEX IX_FactWeatherHourly_Batch
        ON core.FactWeatherHourly (BatchId_DD);
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_FactWeatherHourly_ObsUtc' AND object_id = OBJECT_ID(N'core.FactWeatherHourly'))
    CREATE NONCLUSTERED INDEX IX_FactWeatherHourly_ObsUtc
        ON core.FactWeatherHourly (SourceKey, LocationKey, ObservationUtc);
GO

-- 4. Nonclustered Columnstore Index tren FactWeatherHourly (tuong duong luu theo cot)
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'NCCI_FactWeatherHourly' AND object_id = OBJECT_ID(N'core.FactWeatherHourly'))
    CREATE NONCLUSTERED COLUMNSTORE INDEX NCCI_FactWeatherHourly
        ON core.FactWeatherHourly (
            DateKey, HourKey, LocationKey, SourceKey, DataFlagKey, LoadDateKey,
            Temperature_C, Dewpoint_C, Humidity_Pct, Precip_mm, WindSpeed_ms
        );
GO
