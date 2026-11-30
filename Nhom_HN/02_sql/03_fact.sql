-- ============================================================================
-- 03_fact.sql
-- Tao 3 bang Fact bat buoc (FactWeatherHourly, FactWeatherDaily, FactPayoutEvent)
-- va 1 bang Factless Fact nang cao (FactContractCoverage - diem cong +5).
-- ============================================================================
USE [PJICO_DWH];
GO

-- 1. FactWeatherHourly (Periodic snapshot theo gio)
IF OBJECT_ID(N'core.FactWeatherHourly', N'U') IS NULL
BEGIN
    CREATE TABLE core.FactWeatherHourly (
        FactWeatherHourlyId BIGINT        IDENTITY(1,1) NOT NULL CONSTRAINT PK_FactWeatherHourly PRIMARY KEY,
        DateKey             INT           NOT NULL CONSTRAINT FK_FWH_Date     FOREIGN KEY REFERENCES core.DimDate(DateKey),
        HourKey             INT           NOT NULL CONSTRAINT FK_FWH_Hour     FOREIGN KEY REFERENCES core.DimHour(HourKey),
        LocationKey         INT           NOT NULL CONSTRAINT FK_FWH_Location FOREIGN KEY REFERENCES core.DimLocation(LocationKey),
        SourceKey           INT           NOT NULL CONSTRAINT FK_FWH_Source   FOREIGN KEY REFERENCES core.DimSource(SourceKey),
        DataFlagKey         INT           NOT NULL CONSTRAINT FK_FWH_Flag     FOREIGN KEY REFERENCES core.DimDataFlag(DataFlagKey),
        LoadDateKey         INT           NOT NULL CONSTRAINT FK_FWH_LoadDate FOREIGN KEY REFERENCES core.DimDate(DateKey),
        Temperature_C       DECIMAL(6,2)  NULL,
        Dewpoint_C          DECIMAL(6,2)  NULL,
        Humidity_Pct        DECIMAL(6,2)  NULL,
        Precip_mm           DECIMAL(8,2)  NULL,
        WindSpeed_ms        DECIMAL(6,2)  NULL,
        BatchId_DD          BIGINT        NOT NULL,
        FileId_DD           BIGINT        NULL,
        ObservationUtc      DATETIME2(0)  NOT NULL,
        UpdatedAt           DATETIME2(0)  NOT NULL CONSTRAINT DF_FWH_UpdatedAt DEFAULT (SYSUTCDATETIME())
    );
END;
GO

-- 2. FactWeatherDaily (Periodic snapshot theo ngay - bang tong hop)
IF OBJECT_ID(N'core.FactWeatherDaily', N'U') IS NULL
BEGIN
    CREATE TABLE core.FactWeatherDaily (
        FactWeatherDailyId BIGINT       IDENTITY(1,1) NOT NULL CONSTRAINT PK_FactWeatherDaily PRIMARY KEY,
        DateKey            INT          NOT NULL CONSTRAINT FK_FWD_Date     FOREIGN KEY REFERENCES core.DimDate(DateKey),
        LocationKey        INT          NOT NULL CONSTRAINT FK_FWD_Location FOREIGN KEY REFERENCES core.DimLocation(LocationKey),
        SourceKey          INT          NOT NULL CONSTRAINT FK_FWD_Source   FOREIGN KEY REFERENCES core.DimSource(SourceKey),
        Tmax_C             DECIMAL(6,2) NULL,
        Tmin_C             DECIMAL(6,2) NULL,
        Tavg_C             DECIMAL(6,2) NULL,
        Precip_mm          DECIMAL(9,2) NULL,
        HoursObserved      TINYINT      NOT NULL,
        UpdatedAt          DATETIME2(0) NOT NULL CONSTRAINT DF_FWD_UpdatedAt DEFAULT (SYSUTCDATETIME())
    );
END;
GO

-- 3. FactPayoutEvent (Accumulating snapshot)
IF OBJECT_ID(N'core.FactPayoutEvent', N'U') IS NULL
BEGIN
    CREATE TABLE core.FactPayoutEvent (
        FactPayoutEventId  BIGINT        IDENTITY(1,1) NOT NULL CONSTRAINT PK_FactPayoutEvent PRIMARY KEY,
        EventType          NVARCHAR(20)  NOT NULL, -- 'MUA' | 'NANG' | 'MUA_THAM_DINH'
        EventStartDateKey  INT           NOT NULL CONSTRAINT FK_FPE_StartDate    FOREIGN KEY REFERENCES core.DimDate(DateKey),
        EventEndDateKey    INT           NOT NULL CONSTRAINT FK_FPE_EndDate      FOREIGN KEY REFERENCES core.DimDate(DateKey),
        DetectedDateKey    INT           NOT NULL CONSTRAINT FK_FPE_DetectedDate FOREIGN KEY REFERENCES core.DimDate(DateKey),
        ClosedDateKey      INT           NOT NULL CONSTRAINT FK_FPE_ClosedDate   FOREIGN KEY REFERENCES core.DimDate(DateKey),
        ContractKey        INT           NOT NULL CONSTRAINT FK_FPE_Contract     FOREIGN KEY REFERENCES core.DimContract(ContractKey),
        LocationKey        INT           NOT NULL CONSTRAINT FK_FPE_Location     FOREIGN KEY REFERENCES core.DimLocation(LocationKey),
        PayoutTierKey      INT           NOT NULL CONSTRAINT FK_FPE_PayoutTier   FOREIGN KEY REFERENCES core.DimPayoutTier(PayoutTierKey),
        EventDays          INT           NOT NULL,
        ConfirmedRain_mm   DECIMAL(9,2)  NULL,
        MaxTemp_C          DECIMAL(6,2)  NULL,
        PayoutRate         DECIMAL(5,4)  NOT NULL,
        PayoutAmount_VND   DECIMAL(18,0) NOT NULL,
        Status             NVARCHAR(30)  NOT NULL, -- N'Đã chi trả' | N'Đang theo dõi' | N'Cần thẩm định' | N'Vượt trần 100%'
        ContractNo_DD      NVARCHAR(50)  NOT NULL,
        BatchId_DD         BIGINT        NOT NULL,
        UpdatedAt          DATETIME2(0)  NOT NULL CONSTRAINT DF_FPE_UpdatedAt DEFAULT (SYSUTCDATETIME())
    );
END;
GO

-- 4. FactContractCoverage (Factless fact - diem cong +5: hop dong hieu luc theo diem/ngay)
IF OBJECT_ID(N'core.FactContractCoverage', N'U') IS NULL
BEGIN
    CREATE TABLE core.FactContractCoverage (
        DateKey     INT NOT NULL CONSTRAINT FK_FCC_Date     FOREIGN KEY REFERENCES core.DimDate(DateKey),
        ContractKey INT NOT NULL CONSTRAINT FK_FCC_Contract FOREIGN KEY REFERENCES core.DimContract(ContractKey),
        LocationKey INT NOT NULL CONSTRAINT FK_FCC_Location FOREIGN KEY REFERENCES core.DimLocation(LocationKey),
        CONSTRAINT PK_FactContractCoverage PRIMARY KEY (DateKey, ContractKey, LocationKey)
    );
END;
GO
