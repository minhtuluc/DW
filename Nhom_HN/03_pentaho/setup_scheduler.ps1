# Dang ky 2 tac vu Windows Task Scheduler cho J_EXTRACT_AWC (hang gio) va J_MAIN (hang ngay 05:00)
$ErrorActionPreference = 'Stop'

$fso = New-Object -ComObject Scripting.FileSystemObject
$pentahoDir = 'c:\Users\tumin\Downloads\Cuối kỳ Data Warehouse\Nhom_HN\03_pentaho'
$wrapperSp = $fso.GetFile((Join-Path $pentahoDir 'run_kitchen.bat')).ShortPath
$awcSp     = $fso.GetFile((Join-Path $pentahoDir 'J_EXTRACT_AWC.kjb')).ShortPath
$mainSp    = $fso.GetFile((Join-Path $pentahoDir 'J_MAIN.kjb')).ShortPath

Write-Output "Wrapper ShortPath: $wrapperSp"
Write-Output "J_EXTRACT_AWC ShortPath: $awcSp"
Write-Output "J_MAIN ShortPath: $mainSp"

# 1. J_EXTRACT_AWC: moi gio, bat dau tu phut 10 (e.g. 00:10, 01:10...)
& schtasks.exe /Create /F /TN "PJICO_DWH_AWC_Hourly" /SC HOURLY /MO 1 /ST 00:10 /TR "`"$wrapperSp`" `"$awcSp`""
if ($LASTEXITCODE -ne 0) { throw "Failed creating PJICO_DWH_AWC_Hourly" }

# 2. J_MAIN: hang ngay luc 05:00 sang
& schtasks.exe /Create /F /TN "PJICO_DWH_MAIN_Daily" /SC DAILY /MO 1 /ST 05:00 /TR "`"$wrapperSp`" `"$mainSp`""
if ($LASTEXITCODE -ne 0) { throw "Failed creating PJICO_DWH_MAIN_Daily" }

Write-Output "=== VERIFY SCHEDULED TASKS ==="
& schtasks.exe /Query /TN "PJICO_DWH_AWC_Hourly" /FO LIST /V | Select-String -Pattern "TaskName|Status|Next Run Time|Task To Run|Schedule Type|Repeat"
& schtasks.exe /Query /TN "PJICO_DWH_MAIN_Daily" /FO LIST /V | Select-String -Pattern "TaskName|Status|Next Run Time|Task To Run|Schedule Type|Repeat"
