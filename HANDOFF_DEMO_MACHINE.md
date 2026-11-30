# Handoff Guide for AI Agent on Demo Machine (`DESKTOP-KEMKN2L`)

This file lives at the repository root (outside `Nhom_HN/` so it does not clutter the submission folder). It tells you **what was already fixed on `MINH-TU` (commit `58f5fff`)** and **exactly what you must execute and verify on `DESKTOP-KEMKN2L`** (the machine with SQL Server Express `localhost\SQLEXPRESS`, Pentaho PDI `C:\data-integration`, and licensed Microsoft Excel).

---

## 1. What Was Already Fixed (Do NOT Undo)

1. **SQL (`Nhom_HN/02_sql/`):**
   - `04_etl.sql`:
     - Added `Channel NVARCHAR(30) NULL` to `etl.FileLog` (idempotent `ALTER TABLE` included) so TC07 no longer guesses channel by date span (`> 45` days).
     - `etl.usp_StartBatch`: auto-marks orphaned `Status = N'RUNNING'` batches as `FAILED` and cleans orphaned `etl.Stg*` rows after a mid-run SQL Server crash (TC08).
     - `etl.usp_CommitWeatherBatch`: blocks `Gốc` from overwriting `Sửa – COR` (`NOT (s.ReportType = N'Gốc' AND tf.ReportType = N'Sửa – COR')`), updates `DataFlagKey` when `Completeness` upgrades from `Thiếu một phần` to `Đủ` or `Channel` upgrades to `Định kỳ`, and populates `etl.BatchLog.RowsRejected` from `etl.RejectLog`.
     - Added `etl.usp_RecalculatePayouts` + wired `etl.usp_UpsertDimContract` to sync `FactContractCoverage` and recalculate `FactPayoutEvent` in-place when SCD2 contract amendments occur (TC09). Matched `FactPayoutEvent` by `(ContractNo_DD, EventType, EventStartDateKey)` so changing `ContractKey` NEVER creates duplicate payouts.
   - `06_index.sql` & `07_kiemthu.sql`: Added `UX_FactPayoutEvent_ContractNoGrain` and Check `4b`.
   - `05_mart_views.sql`:
     - `vw_ChatLuongDuLieu`: computes `GioMoiNhatUtc` only across non-NULL observations (`Temperature_C IS NOT NULL OR Precip_mm IS NOT NULL`), fixing fake low NP lag from `-999` hours.
     - `vw_BatThuongThang`: excludes incomplete months (`SoNgayCoTmax >= DAY(EOMONTH(DATEFROMPARTS(YearNumber, MonthNumber, 1)))`), dropping partial Month 11/2026.
     - `vw_ThongKeNam`: uses `IsCurrent = 1` province name consistently for 2025.
     - `vw_ChiTra`: appends `HopDongHieuLucTu`, `HopDongHieuLucDen`, `HopDongHienHanh` at the end.
2. **Pentaho (`Nhom_HN/03_pentaho/`):**
   - Deleted leftover `J_OM_LAY_1_LAN.kjb` (now 19 files: 7 `.kjb`, 12 `.ktr`).
   - `J_LOAD_CORE.kjb`: `Abort on Error` changed from `EVAL (false;)` to `<type>ABORT</type>` so Kitchen returns non-zero exit code on failure.
   - All 10 JS `.ktr` files now read `DWH_JDBC_URL` and `STAGING_DIR` via `getVariable(...)` with safe fallbacks.
   - `J_EXTRACT_REF.kjb`, `T_GEN_EXTRACT_TASKS.ktr`, `T_GEN_LEGACY_WARD_TASKS.ktr`: replaced hardcoded `v1Codes = [1, 27, 26, 30]` with dynamic `resolveV1CodesFromConfig()`, split `REF` & `REF_DEPTH3`, added Watermark lookback to `AWC`.
   - `T_LOAD_AWC.ktr`: added `awcRowSeq` incrementing `RowOrder` (fixes multiple `COR` tie-breaker).
   - `T_VALIDATE_AND_LOG_FILE.ktr`, `T_LOAD_OM.ktr`, `T_LOAD_NP.ktr`: persist/read `Channel` in `etl.FileLog` and mark malformed JSON as `ERROR`.
   - `T_LOAD_DIM_LOCATION.ktr`: logs unmatched provinces to `etl.RejectLog`.
   - `setup_scheduler.ps1` & `run_kitchen.bat`: replaced old hardcoded Unicode folder path with `$PSScriptRoot` and `%PENTAHO_HOME%`.
3. **Configs & Catalogs (`Nhom_HN/04_staging_mau/`):**
   - Added missing `stations.csv`, `province_abbrev.csv`, `province_region.csv`, `dm_v1_20261126_20261126T1013.json` (63 rows), `dm_v2_20261126_20261126T1013.json` (34 rows).
4. **Dashboard, PDF & Helper Scripts:**
   - `PJICO_DWH_Dashboard.xlsx` OOXML-patched (`02_MuaLon_NangNong!G6:G9 = SUM(D6:F6)..SUM(D9:F9)`, `PivotMuaLon_DrillDown` `rowGrandTotals="0"`, slicers & Chart 1 de-overlapped, `Connection5` dynamic 14-day window, Month 11/2026 removed from `03_DinhPhi`).
   - Added root helper scripts: `apply_and_verify_demo.ps1`, `upgrade_and_export_dashboard.py`, `build_report_pdf.py`.

---

## 2. Step-by-Step Tasks to Execute on `DESKTOP-KEMKN2L`

### Step 1 — Pull & Inspect Environment
```powershell
git pull origin main
```
Verify:
- `MSSQL$SQLEXPRESS` is `Running` and `sqlcmd` is available (if `sqlcmd` is not in `PATH`, locate `SQLCMD.EXE` or update `apply_and_verify_demo.ps1` to use `.NET SqlClient`).
- Pentaho PDI exists at `C:\data-integration\Kitchen.bat` (or set `$env:PENTAHO_HOME`).
- `C:\staging\_config` receives all 4 CSVs (`locations.csv`, `stations.csv`, `province_abbrev.csv`, `province_region.csv`).

### Step 2 — Check/Clean Pre-Existing Synthetic Test Rows Before Final Evidence & Dashboard Capture
Important check in `PJICO_DWH`:
- During earlier testing on `2026-11-26`, synthetic test files (`TC04_2` injecting `HN-01 NP` at `2026-11-26 08:00/09:00Z`, `TC06_cor.xml` injecting `23°C/24°C`, etc.) may have remained in `core.FactWeatherHourly` and `etl.FileLog`, and `PJ-HN-0002` may already have `ContractKey = 19` (`250M` from `2026-01-01`).
- **Before running the clean acceptance suite**, inspect `etl.FileLog` and `core.FactWeatherHourly` around `2026-11-26 08:00/09:00Z` and `core.DimContract` for `PJ-HN-0002`:
  - Ensure `TC04` actually tests **`NULL` (from `TC04_1.csv`) -> `21.50 / 20.80` (from `TC04_2.csv`)** cleanly (if `TC04_2` is already loaded in `etl.FileLog` with `LOADED`, `scanInboxForSource` will move `TC04_2` to `duplicate\` instead of running it!).
  - Same for `TC02`, `TC05`, `TC06`, `TC07`, `TC09`: if their exact file hashes already exist in `etl.FileLog` with `Status = 'LOADED'`, clear or reset those specific test `FileLog` rows (and for `TC04`, reset those 2 test hours to `NULL` or remove the synthetic `2026-11-26 08:00/09:00Z` NP rows if they shouldn't pollute `04_GiamSatDuLieu` chart) so every single test case **actually executes** rather than silently hitting `duplicate\`!
  - **Best practice for `04_GiamSatDuLieu` cleanliness:** After verifying `TC04` and `TC06` pass in `test_evidence.txt`, decide with the user (or keep clean real data + valid COR) whether to refresh the Dashboard with real data or post-test state, and ensure the KPI numbers in `build_report_pdf.py` match the refreshed Dashboard & DB!

### Step 3 — Run `apply_and_verify_demo.ps1` (as Administrator)
```powershell
.\apply_and_verify_demo.ps1
```
Verify **every** acceptance criterion in the generated `Nhom_HN\test_evidence.txt`:
1. **`C1_DUP_HOURLY = 0`**, **`C3_DUP_LOC = 0`**, **`C4_DUP_PAYOUT_KEY = 0`**, **`C4B_DUP_PAYOUT_NO = 0`** across **every** `BEFORE` and `AFTER` block.
2. **`TC02`:** `om_HN-01_TC02_renamed.json` logged as `DUPLICATE` in `etl.FileLog` and moved to `C:\staging\om\duplicate\`; fingerprint unchanged.
3. **`TC03`:** `RowsInserted = 0` on overlap re-run.
4. **`TC04`:** Query prints **`NULL, NULL`** after `TC04_1.csv` AND **`21.50, 20.80`** after `TC04_2.csv` (NOT `(0 rows affected)`!).
5. **`TC05`:** `15.68, 91.35` and `15.37, 91.70` remain unchanged after `TC05_null.csv`.
6. **`TC06`:** All 4 locations (`HN-01..HN-04`) at `2026-11-26 08:00:00` show **`24.00 | Sửa – COR`**, and remain **`24.00 | Sửa – COR`** even AFTER `J_MAIN.kjb` runs later!
7. **`TC07`:** `2026-11-23 00:00:00` for `HN-01 OM` retains **`19.90 | 0.00 | Định kỳ`** (even with short-window history file `om_HN-01_20260101_20261124_TC07_hist.json` or any `<= 45`-day history file).
8. **`TC08` (Run manually with `demo_tc08_stop_sql.ps1` and log/record in video):**
   - Stop `MSSQL$SQLEXPRESS` mid-`J_LOAD_CORE.kjb` -> verify `Kitchen` exits **non-zero** (not `0`!), files remain in `inbox\`, watermark unchanged.
   - Start `MSSQL$SQLEXPRESS`, re-run `J_MAIN.kjb` -> `usp_StartBatch` marks interrupted batch `FAILED`, processes inbox files cleanly, and `C2_FINGERPRINT` matches pre-failure fingerprint.
9. **`TC09`:** `PJ-HN-0002` has 2 SCD2 rows (`200M` `2021-01-01..2026-01-01`, `250M` `2026-01-01..2100-01-01`), 2021–2024 events keep `ContractKey=3` (`200M`), 2026 events automatically update in-place to `ContractKey=19` (`250M`: `62.5M / 25M / 25M`), and `C4B_DUP_PAYOUT_NO = 0`.
10. **`TC01`:** Two consecutive `J_MAIN.kjb` runs -> Run #2 has `RowsInserted = 0, RowsUpdated = 0` and identical `C2_FINGERPRINT`.

### Step 4 — Visual Inspection of Exported Dashboard PNGs & Report Sync
1. `apply_and_verify_demo.ps1` runs `upgrade_and_export_dashboard.py`, which refreshes all 8 `mart.vw_*` connections, adds all rich tables/charts (Table 3 cols M:N + Table 4 SCD2 contracts on `01`, Heatwave calendar matrix on `02`, `$C$3` Location dropdown + Chart 3 Tmax anomaly on `03`, BatchLog cols I:L + Monthly Completeness matrix on `04`, non-overlapping Slicers & `RowGrand=False` on `05`), and exports 5 PNGs to `Nhom_HN/05_dashboard/`.
2. **Visually inspect ALL 5 PNGs (`01..05_*.png`)** to confirm:
   - Zero `#REF!`, `#NAME?`, `#VALUE!`, `#N/A` in visible cells.
   - `02_mualon_nangnong.png`: `Tổng ngày` = `2,156` per location (`8,624` total).
   - `03_dinhphi.png`: Only complete months `1..10` shown; all 3 charts cleanly aligned.
   - `04_giamsat_dulieu.png`: Zero chart overlap over tables; NP min lag reflects actual non-NULL data; BatchLog columns populated.
   - `05_pivottable_olap.png`: `PivotMuaLon_DrillDown` has NO `Grand Total` column on the right; 3 Slicers do NOT overlap each other or `PivotChiTra`.
3. If live DB row counts / payout totals changed (e.g., new dates fetched from APIs during `J_MAIN`), update those numbers in `build_report_pdf.py` and re-run `python build_report_pdf.py` so `Nhom_HN/01_baocao.pdf` matches the live DB, `test_evidence.txt`, and PNG screenshots 100%.

### Step 5 — Final Video & Clean Submission Check
1. Record `Nhom_HN\06_video_demo.mp4` (max 10 minutes) demonstrating:
   - Running `J_MAIN.kjb` twice (TC01 + fingerprint comparison).
   - TC08 using `demo_tc08_stop_sql.ps1` (non-zero exit -> recovery -> matching fingerprint).
   - Opening `PJICO_DWH_Dashboard.xlsx`, clicking **Refresh All**, showing Slicers/Filters & PivotTable drill-down.
2. Verify final `Nhom_HN/` folder structure matches Section 13 of `IS237_DeBai_DWH_ThoiTiet.html`:
   - `01_baocao.pdf`
   - `02_sql/` (`01`..`07_*.sql`)
   - `03_pentaho/` (19 `.kjb`/`.ktr` + `kettle.properties.sample`, `run_kitchen.bat`, `setup_scheduler.ps1`, `demo_tc08_stop_sql.ps1`)
   - `04_staging_mau/` (sample files + `locations.csv`, `stations.csv`, `province_abbrev.csv`, `province_region.csv`, `dm_v1_*`, `dm_v2_*`)
   - `05_dashboard/` (`PJICO_DWH_Dashboard.xlsx` + 5 updated PNGs)
   - `06_video_demo.mp4`
3. Commit and push the updated `test_evidence.txt`, `PJICO_DWH_Dashboard.xlsx`, 5 PNGs, and `01_baocao.pdf`.
