-- ============================================================================
-- 05_mart_views.sql
-- 8 View Data Mart trong schema mart cho Dashboard va nguoi dung nghiep vu.
-- Khong dung SELECT *, co mo ta nghiep vu va grain cho tung View.
-- ============================================================================
USE [PJICO_DWH];
GO

-- 1. mart.vw_ChiTra
-- Cau hoi nghiep vu: Hom nay phai chi bao nhieu, cho hop dong nao, vi su kien gi?
--   Da chi luy ke bao nhieu trong nam?
-- Grain: 1 su kien x 1 hop dong (moi dong FactPayoutEvent)
CREATE OR ALTER VIEW mart.vw_ChiTra AS
SELECT
    f.FactPayoutEventId                                   AS MaSuKienChiTra,
    l.LocationCode                                        AS MaDiem,
    l.LocationName                                        AS TenDiem,
    l.ProvinceName                                        AS TinhThanh,
    l.RegionName                                          AS Vung,
    dStart.YearNumber                                     AS Nam,
    dStart.FullDate                                       AS TuNgay,
    dEnd.FullDate                                         AS DenNgay,
    dDet.FullDate                                         AS NgayPhatHien,
    CASE WHEN f.ClosedDateKey = 19000101 THEN NULL ELSE dCls.FullDate END AS NgayDongSuKien,
    f.ContractNo_DD                                       AS SoHopDong,
    c.CustomerName                                        AS KhachHang,
    c.ProductCode                                         AS SanPham,
    f.EventType                                           AS LoaiSuKien,
    f.EventDays                                           AS SoNgay,
    f.ConfirmedRain_mm                                    AS LuongMuaXacNhan_mm,
    f.MaxTemp_C                                           AS TmaxCaoNhat_C,
    pt.TierName                                           AS MucKichHoat,
    f.PayoutRate                                          AS TyLeChiTra,
    c.SumInsured_VND                                      AS SoTienBaoHiem_VND,
    f.PayoutAmount_VND                                    AS TienChiTra_VND,
    SUM(f.PayoutAmount_VND) OVER (
        PARTITION BY f.ContractNo_DD, dStart.YearNumber
        ORDER BY f.EventStartDateKey, f.FactPayoutEventId
        ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW
    )                                                     AS LuyKeNam_VND,
    f.Status                                              AS TrangThai,
    f.BatchId_DD                                          AS MaLoNap,
    f.UpdatedAt                                           AS CapNhatLucUtc,
    c.EffectiveDate                                       AS HopDongHieuLucTu,
    c.ExpiryDate                                          AS HopDongHieuLucDen,
    c.IsCurrent                                           AS HopDongHienHanh
FROM core.FactPayoutEvent f
INNER JOIN core.DimContract c           ON f.ContractKey       = c.ContractKey
INNER JOIN core.DimLocation l           ON f.LocationKey       = l.LocationKey
INNER JOIN core.DimPayoutTier pt        ON f.PayoutTierKey     = pt.PayoutTierKey
INNER JOIN core.vDimDate_EventStart dStart ON f.EventStartDateKey = dStart.DateKey
INNER JOIN core.vDimDate_EventEnd   dEnd   ON f.EventEndDateKey   = dEnd.DateKey
INNER JOIN core.vDimDate_Detected   dDet   ON f.DetectedDateKey   = dDet.DateKey
INNER JOIN core.vDimDate_Closed     dCls   ON f.ClosedDateKey     = dCls.DateKey;
GO

-- 2. mart.vw_MuaLon
-- Cau hoi nghiep vu: Ngay nao mua rat to? Hai nguon OM va NP co thong nhat khong?
-- Grain: 1 ngay x 1 diem quan trac
CREATE OR ALTER VIEW mart.vw_MuaLon AS
WITH DailyRain AS (
    SELECT
        d.DateKey,
        d.FullDate                                        AS Ngay,
        d.YearNumber                                      AS Nam,
        d.MonthNumber                                     AS Thang,
        l.LocationCode                                    AS MaDiem,
        l.LocationName                                    AS TenDiem,
        l.ProvinceName                                    AS TinhThanh,
        MAX(CASE WHEN s.SourceCode = N'OM' THEN f.Precip_mm END) AS MuaOM_mm,
        MAX(CASE WHEN s.SourceCode = N'NP' THEN f.Precip_mm END) AS MuaNP_mm
    FROM core.FactWeatherDaily f
    INNER JOIN core.DimDate d     ON f.DateKey     = d.DateKey
    INNER JOIN core.DimLocation l ON f.LocationKey = l.LocationKey
    INNER JOIN core.DimSource s   ON f.SourceKey   = s.SourceKey
    WHERE s.SourceCode IN (N'OM', N'NP')
      AND l.LocationKey <> -1
    GROUP BY d.DateKey, d.FullDate, d.YearNumber, d.MonthNumber, l.LocationCode, l.LocationName, l.ProvinceName
)
SELECT
    DateKey,
    Ngay,
    Nam,
    Thang,
    MaDiem,
    TenDiem,
    TinhThanh,
    MuaOM_mm,
    MuaNP_mm,
    CASE
        WHEN MuaOM_mm IS NOT NULL AND MuaNP_mm IS NOT NULL
            THEN CASE WHEN MuaOM_mm <= MuaNP_mm THEN MuaOM_mm ELSE MuaNP_mm END
        ELSE NULL
    END                                                   AS LuongMuaXacNhan_mm,
    CASE
        WHEN MuaOM_mm > 100.0 AND MuaNP_mm > 100.0 THEN N'Kích hoạt'
        WHEN (MuaOM_mm > 100.0 AND (MuaNP_mm <= 100.0 OR MuaNP_mm IS NULL))
          OR (MuaNP_mm > 100.0 AND (MuaOM_mm <= 100.0 OR MuaOM_mm IS NULL)) THEN N'Cần thẩm định'
        ELSE N'Không kích hoạt'
    END                                                   AS TrangThaiDoiSoat,
    CASE
        WHEN COALESCE(MuaOM_mm, 0) > 100.0 OR COALESCE(MuaNP_mm, 0) > 100.0 THEN N'Mưa rất to (>100mm)'
        WHEN COALESCE(MuaOM_mm, 0) > 50.0  OR COALESCE(MuaNP_mm, 0) > 50.0  THEN N'Mưa to (51–100mm)'
        WHEN COALESCE(MuaOM_mm, 0) >= 16.0 OR COALESCE(MuaNP_mm, 0) >= 16.0 THEN N'Mưa vừa (16–50mm)'
        ELSE N'Không mưa / Mưa nhỏ'
    END                                                   AS PhanCapMua
FROM DailyRain;
GO

-- 3. mart.vw_DotNangNong
-- Cau hoi nghiep vu: Cac dot nang nong gay gat keo dai bao lau, Tmax cao nhat bao nhieu?
--   Quy tac: Tmax lay tu METAR neu san bay dai dien (<=50km) va co so lieu, nguoc lai lay OM.
-- Grain: 1 dot nang nong (>= 3 ngay lien tiep co Tmax >= 37 C) x 1 diem quan trac
CREATE OR ALTER VIEW mart.vw_DotNangNong AS
WITH DailyTmax AS (
    SELECT
        d.DateKey,
        d.FullDate                                        AS Ngay,
        d.YearNumber                                      AS Nam,
        l.LocationCode,
        l.LocationName,
        l.ProvinceName,
        MAX(CASE WHEN s.SourceCode = N'METAR' THEN f.Tmax_C END) AS TmaxMetar,
        MAX(CASE WHEN s.SourceCode = N'OM'    THEN f.Tmax_C END) AS TmaxOM,
        MAX(CAST(l.IsStationRepresentative AS INT))       AS IsRep
    FROM core.FactWeatherDaily f
    INNER JOIN core.DimDate d     ON f.DateKey     = d.DateKey
    INNER JOIN core.DimLocation l ON f.LocationKey = l.LocationKey
    INNER JOIN core.DimSource s   ON f.SourceKey   = s.SourceKey
    WHERE s.SourceCode IN (N'METAR', N'OM')
      AND l.LocationKey <> -1
    GROUP BY d.DateKey, d.FullDate, d.YearNumber, l.LocationCode, l.LocationName, l.ProvinceName
),
EffectiveDay AS (
    SELECT
        DateKey,
        Ngay,
        Nam,
        LocationCode,
        LocationName,
        ProvinceName,
        CASE
            WHEN IsRep = 1 AND TmaxMetar IS NOT NULL THEN TmaxMetar
            ELSE TmaxOM
        END                                               AS TmaxHieuLuc_C,
        CASE
            WHEN IsRep = 1 AND TmaxMetar IS NOT NULL THEN N'METAR'
            WHEN TmaxOM IS NOT NULL THEN N'OM'
            ELSE N'Thiếu'
        END                                               AS NguonTmax
    FROM DailyTmax
),
Islands AS (
    SELECT
        DateKey,
        Ngay,
        Nam,
        LocationCode,
        LocationName,
        ProvinceName,
        TmaxHieuLuc_C,
        NguonTmax,
        DATEADD(DAY, -CAST(ROW_NUMBER() OVER (PARTITION BY LocationCode ORDER BY Ngay) AS INT), Ngay) AS GrpId
    FROM EffectiveDay
    WHERE TmaxHieuLuc_C >= 37.0
),
Episodes AS (
    SELECT
        LocationCode                                      AS MaDiem,
        MAX(LocationName)                                 AS TenDiem,
        MAX(ProvinceName)                                 AS TinhThanh,
        MIN(Nam)                                          AS Nam,
        MIN(Ngay)                                         AS TuNgay,
        MAX(Ngay)                                         AS DenNgay,
        COUNT(*)                                          AS SoNgay,
        MAX(TmaxHieuLuc_C)                                AS TmaxCaoNhat_C,
        STRING_AGG(NguonTmax, N', ') WITHIN GROUP (ORDER BY Ngay) AS ChuoiNguon
    FROM Islands
    GROUP BY LocationCode, GrpId
    HAVING COUNT(*) >= 3
)
SELECT
    e.MaDiem,
    e.TenDiem,
    e.TinhThanh,
    e.Nam,
    e.TuNgay,
    e.DenNgay,
    e.SoNgay,
    e.TmaxCaoNhat_C,
    CASE
        WHEN e.ChuoiNguon LIKE N'%METAR%' AND e.ChuoiNguon LIKE N'%OM%' THEN N'METAR + OM'
        WHEN e.ChuoiNguon LIKE N'%METAR%' THEN N'METAR'
        ELSE N'OM'
    END                                                   AS NguonSuDung,
    pt.TierName                                           AS MucChiTra,
    pt.PayoutRate                                         AS TyLeChiTra,
    CASE
        WHEN e.DenNgay >= DATEADD(DAY, -1, CAST(DATEADD(HOUR, 7, SYSUTCDATETIME()) AS DATE))
            THEN N'Đang theo dõi'
        ELSE N'Đã kết thúc'
    END                                                   AS TrangThaiDot
FROM Episodes e
LEFT JOIN core.DimPayoutTier pt
    ON pt.ProductCode = N'NANG'
   AND e.SoNgay >= pt.LowerBound
   AND (pt.UpperBound IS NULL OR e.SoNgay <= pt.UpperBound);
GO

-- 4. mart.vw_SoSanhNguon
-- Cau hoi nghiep vu: Ba nguon lech nhau bao nhieu theo tung gio? Gio nao lech qua 3 C?
--   So lieu lay tu tep nao, lo nao?
-- Grain: 1 ngay x 1 gio x 1 diem quan trac
CREATE OR ALTER VIEW mart.vw_SoSanhNguon AS
WITH HourlyPivot AS (
    SELECT
        d.DateKey,
        d.FullDate                                        AS NgayVN,
        d.YearNumber                                      AS Nam,
        h.HourKey                                         AS GioVN,
        h.HourLabel                                       AS NhanGio,
        l.LocationCode                                    AS MaDiem,
        l.LocationName                                    AS TenDiem,
        MAX(CASE WHEN s.SourceCode = N'OM'    THEN f.Temperature_C END) AS NhietDo_OM,
        MAX(CASE WHEN s.SourceCode = N'METAR' THEN f.Temperature_C END) AS NhietDo_METAR,
        MAX(CASE WHEN s.SourceCode = N'NP'    THEN f.Temperature_C END) AS NhietDo_NP,
        MAX(CASE WHEN s.SourceCode = N'OM'    THEN f.Precip_mm     END) AS Mua_OM,
        MAX(CASE WHEN s.SourceCode = N'NP'    THEN f.Precip_mm     END) AS Mua_NP,
        MAX(CASE WHEN s.SourceCode = N'OM'    THEN fl.FileName     END) AS TepNguon_OM,
        MAX(CASE WHEN s.SourceCode = N'METAR' THEN fl.FileName     END) AS TepNguon_METAR,
        MAX(CASE WHEN s.SourceCode = N'NP'    THEN fl.FileName     END) AS TepNguon_NP,
        MAX(CASE WHEN s.SourceCode = N'OM'    THEN f.BatchId_DD    END) AS LoNap_OM,
        MAX(CASE WHEN s.SourceCode = N'METAR' THEN f.BatchId_DD    END) AS LoNap_METAR,
        MAX(CASE WHEN s.SourceCode = N'NP'    THEN f.BatchId_DD    END) AS LoNap_NP
    FROM core.FactWeatherHourly f
    INNER JOIN core.DimDate d      ON f.DateKey     = d.DateKey
    INNER JOIN core.DimHour h      ON f.HourKey     = h.HourKey
    INNER JOIN core.DimLocation l  ON f.LocationKey = l.LocationKey
    INNER JOIN core.DimSource s    ON f.SourceKey   = s.SourceKey
    LEFT  JOIN etl.FileLog fl      ON f.FileId_DD   = fl.FileId
    WHERE l.LocationKey <> -1
      AND s.SourceCode IN (N'OM', N'METAR', N'NP')
    GROUP BY d.DateKey, d.FullDate, d.YearNumber, h.HourKey, h.HourLabel, l.LocationCode, l.LocationName
),
SpreadCalc AS (
    SELECT
        DateKey, NgayVN, Nam, GioVN, NhanGio, MaDiem, TenDiem,
        NhietDo_OM, NhietDo_METAR, NhietDo_NP,
        NhietDo_OM - NhietDo_METAR                        AS Lech_OM_METAR_C,
        NhietDo_NP - NhietDo_METAR                        AS Lech_NP_METAR_C,
        NhietDo_OM - NhietDo_NP                           AS Lech_OM_NP_C,
        (
            SELECT MAX(v.val) - MIN(v.val)
            FROM (VALUES (NhietDo_OM), (NhietDo_METAR), (NhietDo_NP)) AS v(val)
            WHERE v.val IS NOT NULL
        )                                                 AS BienDoLechNhietDo_C,
        Mua_OM, Mua_NP,
        TepNguon_OM, TepNguon_METAR, TepNguon_NP,
        LoNap_OM, LoNap_METAR, LoNap_NP
    FROM HourlyPivot
)
SELECT
    DateKey,
    NgayVN,
    Nam,
    GioVN,
    NhanGio,
    MaDiem,
    TenDiem,
    NhietDo_OM,
    NhietDo_METAR,
    NhietDo_NP,
    Lech_OM_METAR_C,
    Lech_NP_METAR_C,
    Lech_OM_NP_C,
    BienDoLechNhietDo_C,
    CASE WHEN BienDoLechNhietDo_C > 3.0 THEN 1 ELSE 0 END AS VuotNguong3Do,
    Mua_OM,
    Mua_NP,
    TepNguon_OM,
    TepNguon_METAR,
    TepNguon_NP,
    LoNap_OM,
    LoNap_METAR,
    LoNap_NP
FROM SpreadCalc;
GO

-- 5. mart.vw_ThongKeNam
-- Cau hoi nghiep vu: Moi nam, moi diem co bao nhieu ngay mua to, ngay nang nong, so tien da chi?
--   Truy van drill-across: tong hop rieng tung Fact theo Nam va Diem qua DimDate, DimLocation roi moi noi.
-- Grain: 1 nam x 1 diem quan trac
CREATE OR ALTER VIEW mart.vw_ThongKeNam AS
WITH WeatherByDay AS (
    SELECT
        d.YearNumber,
        d.DateKey,
        l.LocationCode,
        MAX(CASE WHEN l.IsCurrent = 1 THEN l.LocationName END) AS LocationNameCurr,
        MAX(l.LocationName)                                    AS LocationNameAny,
        MAX(CASE WHEN l.IsCurrent = 1 THEN l.ProvinceName END) AS ProvinceNameCurr,
        MAX(l.ProvinceName)                                    AS ProvinceNameAny,
        MAX(CASE WHEN s.SourceCode = N'OM' THEN f.Precip_mm END) AS PrecipOM,
        MAX(CASE
                WHEN l.IsStationRepresentative = 1 AND s.SourceCode = N'METAR' THEN f.Tmax_C
            END)                                          AS TmaxMetarRep,
        MAX(CASE WHEN s.SourceCode = N'OM' THEN f.Tmax_C END) AS TmaxOM
    FROM core.FactWeatherDaily f
    INNER JOIN core.DimDate d     ON f.DateKey     = d.DateKey
    INNER JOIN core.DimLocation l ON f.LocationKey = l.LocationKey
    INNER JOIN core.DimSource s   ON f.SourceKey   = s.SourceKey
    WHERE l.LocationKey <> -1
      AND s.SourceCode IN (N'OM', N'METAR')
    GROUP BY d.YearNumber, d.DateKey, l.LocationCode
),
WeatherYearAgg AS (
    SELECT
        YearNumber,
        LocationCode,
        COALESCE(MAX(LocationNameCurr), MAX(LocationNameAny)) AS LocationName,
        COALESCE(MAX(ProvinceNameCurr), MAX(ProvinceNameAny)) AS ProvinceName,
        SUM(CASE WHEN PrecipOM > 50.0  THEN 1 ELSE 0 END) AS SoNgayMuaTren50mm,
        SUM(CASE WHEN PrecipOM > 100.0 THEN 1 ELSE 0 END) AS SoNgayMuaTren100mm,
        SUM(CASE WHEN COALESCE(TmaxMetarRep, TmaxOM) >= 35.0 THEN 1 ELSE 0 END) AS SoNgayTmaxTu35C,
        SUM(CASE WHEN COALESCE(TmaxMetarRep, TmaxOM) >= 37.0 THEN 1 ELSE 0 END) AS SoNgayTmaxTu37C,
        SUM(COALESCE(PrecipOM, 0.0))                      AS TongLuongMuaOM_mm
    FROM WeatherByDay
    GROUP BY YearNumber, LocationCode
),
PayoutYearAgg AS (
    SELECT
        d.YearNumber,
        l.LocationCode,
        MAX(l.LocationName)                               AS LocationName,
        MAX(l.ProvinceName)                               AS ProvinceName,
        COUNT(CASE WHEN f.PayoutAmount_VND > 0 THEN 1 END) AS SoSuKienChiTra,
        SUM(f.PayoutAmount_VND)                           AS TongTienChiTra_VND
    FROM core.FactPayoutEvent f
    INNER JOIN core.vDimDate_EventStart d ON f.EventStartDateKey = d.DateKey
    INNER JOIN core.DimLocation l         ON f.LocationKey       = l.LocationKey
    WHERE l.LocationKey <> -1
    GROUP BY d.YearNumber, l.LocationCode
)
SELECT
    COALESCE(w.YearNumber, p.YearNumber)                  AS Nam,
    COALESCE(w.LocationCode, p.LocationCode)              AS MaDiem,
    COALESCE(w.LocationName, p.LocationName)              AS TenDiem,
    COALESCE(w.ProvinceName, p.ProvinceName)              AS TinhThanh,
    COALESCE(w.SoNgayMuaTren50mm, 0)                      AS SoNgayMuaTren50mm,
    COALESCE(w.SoNgayMuaTren100mm, 0)                     AS SoNgayMuaTren100mm,
    COALESCE(w.SoNgayTmaxTu35C, 0)                        AS SoNgayTmaxTu35C,
    COALESCE(w.SoNgayTmaxTu37C, 0)                        AS SoNgayTmaxTu37C,
    w.TongLuongMuaOM_mm                                   AS TongLuongMuaOM_mm,
    COALESCE(p.SoSuKienChiTra, 0)                         AS SoSuKienChiTra,
    COALESCE(p.TongTienChiTra_VND, 0)                     AS TongTienChiTra_VND
FROM WeatherYearAgg w
FULL OUTER JOIN PayoutYearAgg p
    ON w.YearNumber = p.YearNumber
   AND w.LocationCode = p.LocationCode;
GO

-- 6. mart.vw_BatThuongThang
-- Cau hoi nghiep vu: Thang nay nong hon, mua nhieu hon trung binh cung thang cua 5 nam truoc bao nhieu?
-- Grain: 1 thang x 1 nam x 1 diem quan trac
CREATE OR ALTER VIEW mart.vw_BatThuongThang AS
WITH DailyEff AS (
    SELECT
        d.YearNumber,
        d.MonthNumber,
        d.YearMonth,
        d.DateKey,
        l.LocationCode,
        MAX(l.LocationName)                               AS LocationName,
        MAX(CASE WHEN s.SourceCode = N'OM' THEN f.Precip_mm END) AS PrecipOM,
        COALESCE(
            MAX(CASE WHEN l.IsStationRepresentative = 1 AND s.SourceCode = N'METAR' THEN f.Tmax_C END),
            MAX(CASE WHEN s.SourceCode = N'OM' THEN f.Tmax_C END)
        )                                                 AS TmaxEff
    FROM core.FactWeatherDaily f
    INNER JOIN core.DimDate d     ON f.DateKey     = d.DateKey
    INNER JOIN core.DimLocation l ON f.LocationKey = l.LocationKey
    INNER JOIN core.DimSource s   ON f.SourceKey   = s.SourceKey
    WHERE l.LocationKey <> -1
      AND s.SourceCode IN (N'OM', N'METAR')
    GROUP BY d.YearNumber, d.MonthNumber, d.YearMonth, d.DateKey, l.LocationCode
),
MonthlyAgg AS (
    SELECT
        YearNumber,
        MonthNumber,
        YearMonth,
        LocationCode,
        MAX(LocationName)                                 AS LocationName,
        COUNT(TmaxEff)                                    AS SoNgayCoTmax,
        AVG(TmaxEff)                                      AS TmaxTrungBinh_C,
        SUM(PrecipOM)                                     AS TongMuaOM_mm
    FROM DailyEff
    GROUP BY YearNumber, MonthNumber, YearMonth, LocationCode
),
Baseline5Y AS (
    SELECT
        YearNumber,
        MonthNumber,
        YearMonth,
        LocationCode,
        LocationName,
        SoNgayCoTmax,
        TmaxTrungBinh_C,
        TongMuaOM_mm,
        AVG(TmaxTrungBinh_C) OVER (
            PARTITION BY LocationCode, MonthNumber
            ORDER BY YearNumber
            ROWS BETWEEN 5 PRECEDING AND 1 PRECEDING
        )                                                 AS TmaxTB5NamTruoc_C,
        AVG(TongMuaOM_mm) OVER (
            PARTITION BY LocationCode, MonthNumber
            ORDER BY YearNumber
            ROWS BETWEEN 5 PRECEDING AND 1 PRECEDING
        )                                                 AS MuaTB5NamTruoc_mm
    FROM MonthlyAgg
)
SELECT
    YearNumber                                            AS Nam,
    MonthNumber                                           AS Thang,
    YearMonth                                             AS NamThang,
    LocationCode                                          AS MaDiem,
    LocationName                                          AS TenDiem,
    SoNgayCoTmax,
    TmaxTrungBinh_C,
    TmaxTB5NamTruoc_C,
    TmaxTrungBinh_C - TmaxTB5NamTruoc_C                   AS ChenhLechTmax_C,
    TongMuaOM_mm,
    MuaTB5NamTruoc_mm,
    TongMuaOM_mm - MuaTB5NamTruoc_mm                      AS ChenhLechMua_mm
FROM Baseline5Y
-- Chi giu cac thang da du so lieu trong thang (quy tac Muc 2 de bai)
WHERE SoNgayCoTmax >= DAY(EOMONTH(DATEFROMPARTS(YearNumber, MonthNumber, 1)));
GO

-- 7. mart.vw_ChatLuongDuLieu
-- Cau hoi nghiep vu: Hom qua moi nguon ve du 24 gio chua? Du lieu tre bao nhieu gio?
--   Moi lo ETL chen, cap nhat, bo qua bao nhieu dong?
-- Grain: 1 ngay x 1 diem quan trac x 1 nguon
CREATE OR ALTER VIEW mart.vw_ChatLuongDuLieu AS
WITH HourlyByDay AS (
    SELECT
        d.DateKey,
        d.FullDate                                        AS NgayQuanTrac,
        d.YearNumber                                      AS Nam,
        d.MonthNumber                                     AS Thang,
        d.YearMonth                                       AS NamThang,
        l.LocationCode                                    AS MaDiem,
        l.LocationName                                    AS TenDiem,
        s.SourceCode                                      AS MaNguon,
        s.SourceName                                      AS TenNguon,
        COUNT(f.Temperature_C)                            AS SoGioCoNhietDo,
        -- Chi tinh gio moi nhat co gia tri do that (bo qua gio -999/NULL cua NASA POWER)
        MAX(CASE WHEN f.Temperature_C IS NOT NULL OR f.Precip_mm IS NOT NULL THEN f.ObservationUtc END) AS GioMoiNhatUtc,
        MAX(f.BatchId_DD)                                 AS BatchIdMoiNhat,
        MAX(dl.FullDate)                                  AS NgayNapMoiNhat
    FROM core.FactWeatherHourly f
    INNER JOIN core.DimDate d       ON f.DateKey     = d.DateKey
    INNER JOIN core.DimLocation l   ON f.LocationKey = l.LocationKey
    INNER JOIN core.DimSource s     ON f.SourceKey   = s.SourceKey
    INNER JOIN core.vDimDate_Load dl ON f.LoadDateKey = dl.DateKey
    WHERE l.LocationKey <> -1
      AND s.SourceKey   <> -1
    GROUP BY d.DateKey, d.FullDate, d.YearNumber, d.MonthNumber, d.YearMonth,
             l.LocationCode, l.LocationName, s.SourceCode, s.SourceName
)
SELECT
    h.DateKey,
    h.NgayQuanTrac,
    h.Nam,
    h.Thang,
    h.NamThang,
    h.MaDiem,
    h.TenDiem,
    h.MaNguon,
    h.TenNguon,
    h.SoGioCoNhietDo,
    CAST(h.SoGioCoNhietDo * 100.0 / 24.0 AS DECIMAL(5,2)) AS TyLeDayDuNgay_Pct,
    CASE WHEN h.SoGioCoNhietDo >= 24 THEN 1 ELSE 0 END    AS DaDu24Gio,
    h.GioMoiNhatUtc,
    CASE WHEN h.GioMoiNhatUtc IS NULL THEN NULL ELSE DATEDIFF(HOUR, h.GioMoiNhatUtc, SYSUTCDATETIME()) END AS DoTreGioSoVoiHienTai,
    h.NgayNapMoiNhat,
    h.BatchIdMoiNhat,
    b.JobName                                             AS TenJobLoNap,
    b.Status                                              AS TrangThaiLoNap,
    b.RowsRead                                            AS SoDongDoc,
    b.RowsInserted                                        AS SoDongChen,
    b.RowsUpdated                                         AS SoDongCapNhat,
    b.RowsSkipped                                         AS SoDongBoQua,
    b.RowsRejected                                        AS SoDongBiLoai
FROM HourlyByDay h
LEFT JOIN etl.BatchLog b ON h.BatchIdMoiNhat = b.BatchId;
GO

-- 8. mart.vw_ThoiTietHienTai
-- Cau hoi nghiep vu: Thoi tiet moi nhat cua tung diem la gi? (Vai tro tuong duong ODS)
-- Grain: 1 diem quan trac x 1 nguon (gio co so lieu moi nhat)
CREATE OR ALTER VIEW mart.vw_ThoiTietHienTai AS
WITH Ranked AS (
    SELECT
        l.LocationCode                                    AS MaDiem,
        l.LocationName                                    AS TenDiem,
        l.ProvinceName                                    AS TinhThanh,
        s.SourceCode                                      AS MaNguon,
        s.SourceName                                      AS TenNguon,
        d.FullDate                                        AS NgayVN,
        h.HourKey                                         AS GioVN,
        h.HourLabel                                       AS NhanGio,
        f.ObservationUtc                                  AS ThoiDiemUtc,
        f.Temperature_C                                   AS NhietDo_C,
        f.Dewpoint_C                                      AS DiemSuong_C,
        f.Humidity_Pct                                    AS DoAm_Pct,
        f.Precip_mm                                       AS LuongMua_mm,
        f.WindSpeed_ms                                    AS TocDoGio_ms,
        df.ReportType                                     AS LoaiBanTin,
        f.UpdatedAt                                       AS CapNhatLucUtc,
        ROW_NUMBER() OVER (
            PARTITION BY l.LocationCode, s.SourceCode
            ORDER BY f.DateKey DESC, f.HourKey DESC
        ) AS Rn
    FROM core.FactWeatherHourly f
    INNER JOIN core.DimDate d      ON f.DateKey     = d.DateKey
    INNER JOIN core.DimHour h      ON f.HourKey     = h.HourKey
    INNER JOIN core.DimLocation l  ON f.LocationKey = l.LocationKey
    INNER JOIN core.DimSource s    ON f.SourceKey   = s.SourceKey
    INNER JOIN core.DimDataFlag df ON f.DataFlagKey = df.DataFlagKey
    WHERE l.LocationKey <> -1
      AND s.SourceKey   <> -1
      AND (f.Temperature_C IS NOT NULL OR f.Precip_mm IS NOT NULL)
)
SELECT
    MaDiem, TenDiem, TinhThanh, MaNguon, TenNguon,
    NgayVN, GioVN, NhanGio, ThoiDiemUtc,
    NhietDo_C, DiemSuong_C, DoAm_Pct, LuongMua_mm, TocDoGio_ms,
    LoaiBanTin, CapNhatLucUtc
FROM Ranked
WHERE Rn = 1;
GO
