<#
.SYNOPSIS
  Dong bo ban sua loi P0+P1 len may demo (SQL Server Express + Pentaho PDI + Excel ban quyen),
  chay lai tron bo kiem thu TC01-TC11 -> Nhom_HN\test_evidence.txt,
  cap nhat Dashboard + 5 anh PNG -> cap nhat lai 01_baocao.pdf.
#>
$ErrorActionPreference = 'Stop'
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8
$OutputEncoding = [System.Text.Encoding]::UTF8

$Root       = $PSScriptRoot
$NhomDir    = Join-Path $Root 'Nhom_HN'
$SqlDir     = Join-Path $NhomDir '02_sql'
$PentahoDir = Join-Path $NhomDir '03_pentaho'
$StageMau   = Join-Path $NhomDir '04_staging_mau'
$TestDir    = Join-Path $NhomDir 'test_files'
$Evidence   = Join-Path $NhomDir 'test_evidence.txt'
$Staging    = 'C:\staging'
$SqlServer  = 'localhost\SQLEXPRESS'
$DbName     = 'PJICO_DWH'
$KitchenBat = Join-Path $PentahoDir 'run_kitchen.bat'

function Invoke-Sql($Query) {
    & sqlcmd -S $SqlServer -d $DbName -E -C -I -f 65001 -Q $Query
    if ($LASTEXITCODE -ne 0) { throw "sqlcmd failed for query" }
}

function Run-Kitchen($KjbName) {
    $fso = New-Object -ComObject Scripting.FileSystemObject
    $kjbSp = $fso.GetFile((Join-Path $PentahoDir $KjbName)).ShortPath
    & cmd.exe /c "`"$KitchenBat`" `"$kjbSp`""
    return $LASTEXITCODE
}

function Log-Check($Label) {
    Add-Content -Path $Evidence -Value "--- $Label ---" -Encoding UTF8
    $q = @"
SET NOCOUNT ON;
SELECT 'C1_DUP_HOURLY' AS K, COUNT(*) AS V FROM (SELECT DateKey, HourKey, LocationKey, SourceKey FROM core.FactWeatherHourly GROUP BY DateKey, HourKey, LocationKey, SourceKey HAVING COUNT(*)>1) t;
SELECT 'C2_FINGERPRINT' AS K, COUNT(*) AS SoDong, SUM(Precip_mm) AS TongLuongMua, CHECKSUM_AGG(CHECKSUM(DateKey, HourKey, LocationKey, SourceKey, Temperature_C, Humidity_Pct, Precip_mm, WindSpeed_ms)) AS VanTay FROM core.FactWeatherHourly;
SELECT 'C3_DUP_LOC' AS K, COUNT(*) AS V FROM (SELECT LocationCode FROM core.DimLocation WHERE IsCurrent=1 GROUP BY LocationCode HAVING COUNT(*)>1) t;
SELECT 'C4_DUP_PAYOUT_KEY' AS K, COUNT(*) AS V FROM (SELECT ContractKey, EventType, EventStartDateKey FROM core.FactPayoutEvent GROUP BY ContractKey, EventType, EventStartDateKey HAVING COUNT(*)>1) t;
SELECT 'C4B_DUP_PAYOUT_NO' AS K, COUNT(*) AS V FROM (SELECT ContractNo_DD, EventType, EventStartDateKey FROM core.FactPayoutEvent GROUP BY ContractNo_DD, EventType, EventStartDateKey HAVING COUNT(*)>1) t;
"@
    $out = & sqlcmd -S $SqlServer -d $DbName -E -C -I -f 65001 -Q $q
    Add-Content -Path $Evidence -Value ($out -join "`r`n") -Encoding UTF8
}

Write-Host "1. Tao thu muc staging & chep du 4 tep cau hinh _config..." -ForegroundColor Cyan
foreach ($src in @('om','awc','iem','np','hopdong','danhmuc')) {
    foreach ($sub in @('inbox','processed','duplicate','error')) {
        New-Item -ItemType Directory -Force -Path (Join-Path $Staging "$src\$sub") | Out-Null
    }
}
New-Item -ItemType Directory -Force -Path (Join-Path $Staging '_config') | Out-Null
foreach ($cfg in @('locations.csv','stations.csv','province_abbrev.csv','province_region.csv')) {
    Copy-Item (Join-Path $StageMau $cfg) (Join-Path $Staging "_config\$cfg") -Force
}

Write-Host "2. Ap dung SQL moi (04_etl.sql, 05_mart_views.sql, 06_index.sql)..." -ForegroundColor Cyan
foreach ($f in @('04_etl.sql','05_mart_views.sql','06_index.sql')) {
    & sqlcmd -S $SqlServer -d $DbName -E -C -I -b -f 65001 -i (Join-Path $SqlDir $f)
    if ($LASTEXITCODE -ne 0) { throw "Failed running $f" }
}

Write-Host "3. Dang ky lai 2 tac vu Windows Task Scheduler..." -ForegroundColor Cyan
& powershell.exe -NoProfile -ExecutionPolicy Bypass -File (Join-Path $PentahoDir 'setup_scheduler.ps1')

Write-Host "4. Chay lai bo kiem thu nghiem thu TC01-TC11 -> $Evidence" -ForegroundColor Cyan
$ts = Get-Date -Format 'yyyy-MM-dd HH:mm:ss'
Set-Content -Path $Evidence -Value ("="*70 + "`r`nIS237 ACCEPTANCE TEST SUITE (TC01 - TC11) - $ts`r`n" + "="*70) -Encoding UTF8

# TC02: Tep trung noi dung doi ten
Add-Content $Evidence "`r`n[TC02] Tep trung noi dung (copy & rename)" -Encoding UTF8
Log-Check "BEFORE TC02"
$sampleOm = Join-Path $StageMau 'om_HN-01_20240101_20241231_20261126T1026.json'
Copy-Item $sampleOm (Join-Path $Staging 'om\inbox\om_HN-01_TC02_renamed.json') -Force
$rc = Run-Kitchen 'J_LOAD_CORE.kjb'
Add-Content $Evidence "Kitchen exit: $rc" -Encoding UTF8
$qTc02 = & sqlcmd -S $SqlServer -d $DbName -E -C -I -f 65001 -Q "SELECT TOP 3 FileId, SourceCode, FileName, Status FROM etl.FileLog ORDER BY FileId DESC;"
Add-Content $Evidence ($qTc02 -join "`r`n") -Encoding UTF8
Log-Check "AFTER TC02"

# TC03: Cua so chong lan
Add-Content $Evidence "`r`n[TC03] Cua so chong lan (J_EXTRACT_DAILY + J_LOAD_CORE)" -Encoding UTF8
Log-Check "BEFORE TC03"
$rcE = Run-Kitchen 'J_EXTRACT_DAILY.kjb'
$rcL = Run-Kitchen 'J_LOAD_CORE.kjb'
Add-Content $Evidence "Extract exit: $rcE, Load exit: $rcL" -Encoding UTF8
$qTc03 = & sqlcmd -S $SqlServer -d $DbName -E -C -I -f 65001 -Q "SELECT TOP 1 BatchId, JobName, Status, RowsRead, RowsInserted, RowsUpdated, RowsSkipped FROM etl.BatchLog ORDER BY BatchId DESC;"
Add-Content $Evidence ($qTc03 -join "`r`n") -Encoding UTF8
Log-Check "AFTER TC03"

# TC04: Du lieu ve muon (-999 -> co so lieu)
Add-Content $Evidence "`r`n[TC04] Du lieu ve muon (-999 -> co so lieu)" -Encoding UTF8
Log-Check "BEFORE TC04"
Invoke-Sql "DELETE f FROM core.FactWeatherHourly f JOIN core.DimLocation l ON f.LocationKey=l.LocationKey JOIN core.DimSource s ON f.SourceKey=s.SourceKey WHERE s.SourceCode='NP' AND l.LocationCode='HN-01' AND f.ObservationUtc IN ('2026-11-26 08:00:00','2026-11-26 09:00:00');"
Copy-Item (Join-Path $TestDir 'np_HN-01_20261126_20261126_TC04_1.csv') (Join-Path $Staging 'np\inbox\') -Force
$rc4a = Run-Kitchen 'J_LOAD_CORE.kjb'
$q4a = & sqlcmd -S $SqlServer -d $DbName -E -C -I -f 65001 -Q "SELECT l.LocationCode, f.ObservationUtc, f.Temperature_C, f.Humidity_Pct FROM core.FactWeatherHourly f JOIN core.DimLocation l ON f.LocationKey=l.LocationKey JOIN core.DimSource s ON f.SourceKey=s.SourceKey WHERE s.SourceCode='NP' AND l.LocationCode='HN-01' AND f.ObservationUtc IN ('2026-11-26 08:00:00','2026-11-26 09:00:00') ORDER BY f.ObservationUtc;"
Copy-Item (Join-Path $TestDir 'np_HN-01_20261126_20261126_TC04_2.csv') (Join-Path $Staging 'np\inbox\') -Force
$rc4b = Run-Kitchen 'J_LOAD_CORE.kjb'
$q4b = & sqlcmd -S $SqlServer -d $DbName -E -C -I -f 65001 -Q "SELECT l.LocationCode, f.ObservationUtc, f.Temperature_C, f.Humidity_Pct FROM core.FactWeatherHourly f JOIN core.DimLocation l ON f.LocationKey=l.LocationKey JOIN core.DimSource s ON f.SourceKey=s.SourceKey WHERE s.SourceCode='NP' AND l.LocationCode='HN-01' AND f.ObservationUtc IN ('2026-11-26 08:00:00','2026-11-26 09:00:00') ORDER BY f.ObservationUtc;"
Add-Content $Evidence "TC04_1 exit=$rc4a`r`n$($q4a -join "`r`n")`r`nTC04_2 exit=$rc4b`r`n$($q4b -join "`r`n")" -Encoding UTF8
Log-Check "AFTER TC04"

# TC05: Khong ghi de bang NULL
Add-Content $Evidence "`r`n[TC05] Khong ghi de bang NULL (-999 cho gio da co so lieu)" -Encoding UTF8
Log-Check "BEFORE TC05"
$q5a = & sqlcmd -S $SqlServer -d $DbName -E -C -I -f 65001 -Q "SELECT f.ObservationUtc, f.Temperature_C, f.Humidity_Pct FROM core.FactWeatherHourly f JOIN core.DimLocation l ON f.LocationKey=l.LocationKey JOIN core.DimSource s ON f.SourceKey=s.SourceKey WHERE s.SourceCode='NP' AND l.LocationCode='HN-01' AND f.ObservationUtc IN ('2026-11-20 00:00:00','2026-11-20 01:00:00') ORDER BY f.ObservationUtc;"
Copy-Item (Join-Path $TestDir 'np_HN-01_20261120_20261120_TC05_null.csv') (Join-Path $Staging 'np\inbox\') -Force
$rc5 = Run-Kitchen 'J_LOAD_CORE.kjb'
$q5b = & sqlcmd -S $SqlServer -d $DbName -E -C -I -f 65001 -Q "SELECT f.ObservationUtc, f.Temperature_C, f.Humidity_Pct FROM core.FactWeatherHourly f JOIN core.DimLocation l ON f.LocationKey=l.LocationKey JOIN core.DimSource s ON f.SourceKey=s.SourceKey WHERE s.SourceCode='NP' AND l.LocationCode='HN-01' AND f.ObservationUtc IN ('2026-11-20 00:00:00','2026-11-20 01:00:00') ORDER BY f.ObservationUtc;"
Add-Content $Evidence "Exit=$rc5`r`nBefore:`r`n$($q5a -join "`r`n")`r`nAfter:`r`n$($q5b -join "`r`n")" -Encoding UTF8
Log-Check "AFTER TC05"

# TC06: Ban tin sua COR
Add-Content $Evidence "`r`n[TC06] Ban tin sua COR" -Encoding UTF8
Log-Check "BEFORE TC06"
Copy-Item (Join-Path $TestDir 'awc_VVNB_20261126T08_20261126T08_TC06_cor.xml') (Join-Path $Staging 'awc\inbox\') -Force
$rc6 = Run-Kitchen 'J_LOAD_CORE.kjb'
$q6 = & sqlcmd -S $SqlServer -d $DbName -E -C -I -f 65001 -Q "SELECT l.LocationCode, f.ObservationUtc, f.Temperature_C, df.ReportType FROM core.FactWeatherHourly f JOIN core.DimLocation l ON f.LocationKey=l.LocationKey JOIN core.DimSource s ON f.SourceKey=s.SourceKey JOIN core.DimDataFlag df ON f.DataFlagKey=df.DataFlagKey WHERE s.SourceCode='METAR' AND f.ObservationUtc='2026-11-26 08:00:00' ORDER BY l.LocationCode;"
Add-Content $Evidence "Exit=$rc6`r`n$($q6 -join "`r`n")" -Encoding UTF8
Log-Check "AFTER TC06"

# TC07: Nap lich su chong len du lieu dinh ky
Add-Content $Evidence "`r`n[TC07] Nap lich su chong len du lieu dinh ky" -Encoding UTF8
Log-Check "BEFORE TC07"
Copy-Item (Join-Path $TestDir 'om_HN-01_20260101_20261124_TC07_hist.json') (Join-Path $Staging 'om\inbox\') -Force
$rc7 = Run-Kitchen 'J_LOAD_CORE.kjb'
$q7 = & sqlcmd -S $SqlServer -d $DbName -E -C -I -f 65001 -Q "SELECT f.ObservationUtc, f.Temperature_C, f.Precip_mm, df.Channel FROM core.FactWeatherHourly f JOIN core.DimLocation l ON f.LocationKey=l.LocationKey JOIN core.DimSource s ON f.SourceKey=s.SourceKey JOIN core.DimDataFlag df ON f.DataFlagKey=df.DataFlagKey WHERE s.SourceCode='OM' AND l.LocationCode='HN-01' AND f.ObservationUtc='2026-11-23 00:00:00';"
Add-Content $Evidence "Exit=$rc7`r`n$($q7 -join "`r`n")" -Encoding UTF8
Log-Check "AFTER TC07"

# TC09: Hop dong SDBS (SCD Type 2)
Add-Content $Evidence "`r`n[TC09] Hop dong sua doi bo sung (SCD Type 2)" -Encoding UTF8
Log-Check "BEFORE TC09"
Copy-Item (Join-Path $TestDir 'hopdong_HN_TC09.xlsx') (Join-Path $Staging 'hopdong\inbox\') -Force
$rc9 = Run-Kitchen 'J_LOAD_CORE.kjb'
$q9 = & sqlcmd -S $SqlServer -d $DbName -E -C -I -f 65001 -Q "SELECT ContractKey, ContractNo, SumInsured_VND, EffectiveDate, ExpiryDate, IsCurrent FROM core.DimContract WHERE ContractNo='PJ-HN-0002' ORDER BY EffectiveDate; SELECT FactPayoutEventId, EventStartDateKey, ContractKey, ContractNo_DD, PayoutAmount_VND FROM core.FactPayoutEvent WHERE ContractNo_DD='PJ-HN-0002' ORDER BY EventStartDateKey;"
Add-Content $Evidence "Exit=$rc9`r`n$($q9 -join "`r`n")" -Encoding UTF8
Log-Check "AFTER TC09"

# TC10 & TC11 & TC01: Chay J_MAIN 2 lan lien tiep
Add-Content $Evidence "`r`n[TC10 & TC11 & TC01] Chay J_MAIN hai lan lien tiep" -Encoding UTF8
$rc10a = Run-Kitchen 'J_MAIN.kjb'
Log-Check "AFTER J_MAIN #1"
$rc10b = Run-Kitchen 'J_MAIN.kjb'
$q1 = & sqlcmd -S $SqlServer -d $DbName -E -C -I -f 65001 -Q "SELECT TOP 2 BatchId, JobName, Status, RowsRead, RowsInserted, RowsUpdated, RowsSkipped, RowsRejected FROM etl.BatchLog ORDER BY BatchId DESC;"
Add-Content $Evidence "Run1 exit=$rc10a, Run2 exit=$rc10b`r`n$($q1 -join "`r`n")" -Encoding UTF8
Log-Check "AFTER J_MAIN #2 (TC01)"

Write-Host "5. Cap nhat Dashboard Excel & xuat 5 anh PNG tu du lieu live..." -ForegroundColor Cyan
& python (Join-Path $Root 'upgrade_and_export_dashboard.py')
if ($LASTEXITCODE -ne 0) { throw "upgrade_and_export_dashboard.py failed" }

Write-Host "6. Dong bo lai 01_baocao.pdf voi 5 anh PNG moi nhat..." -ForegroundColor Cyan
& python (Join-Path $Root 'build_report_pdf.py')
if ($LASTEXITCODE -ne 0) { throw "build_report_pdf.py failed" }

Write-Host "HOAN TAT! Da cap nhat test_evidence.txt, Dashboard + 5 PNG, va 01_baocao.pdf." -ForegroundColor Green
Write-Host "Luu y: Hay quay rieng video TC08 bang demo_tc08_stop_sql.ps1 trong 06_video_demo.mp4." -ForegroundColor Yellow
