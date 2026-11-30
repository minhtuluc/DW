@echo off
REM Wrapper de Windows Task Scheduler goi Kitchen.bat khong bi loi ma hoa duong dan Unicode
setlocal
set "JOB_FILE=%~1"
if "%JOB_FILE%"=="" (
    echo Usage: run_kitchen.bat ^<ShortPath_to_kjb^> [extra_kitchen_args...]
    exit /b 1
)
shift
cd /d C:\data-integration
call Kitchen.bat "/file:%JOB_FILE%" /level:Basic %1 %2 %3 %4
exit /b %ERRORLEVEL%
