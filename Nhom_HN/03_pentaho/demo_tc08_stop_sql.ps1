# Script ho tro quay video demo TC08 (dung SQL Server giua chung roi bat lai)
# Chay bang quyen Administrator
$ErrorActionPreference = 'Stop'
$isAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
if (-not $isAdmin) {
    $psi = New-Object System.Diagnostics.ProcessStartInfo
    $psi.FileName = 'powershell.exe'
    $psi.Arguments = "-NoProfile -ExecutionPolicy Bypass -File `"$PSCommandPath`""
    $psi.Verb = 'runas'
    [System.Diagnostics.Process]::Start($psi).WaitForExit() | Out-Null
    exit
}

Write-Host "1. Nhan Enter de STOP MSSQL`$SQLEXPRESS (mo phong loi giua chung khi J_LOAD_CORE dang chay)..." -ForegroundColor Yellow
Read-Host | Out-Null
Stop-Service -Name 'MSSQL$SQLEXPRESS' -Force
Write-Host "MSSQL`$SQLEXPRESS da DUNG." -ForegroundColor Red

Write-Host "2. Sau khi J_LOAD_CORE bao FAILED va giu file trong inbox, nhan Enter de START lai MSSQL`$SQLEXPRESS..." -ForegroundColor Cyan
Read-Host | Out-Null
Start-Service -Name 'MSSQL$SQLEXPRESS'
Write-Host "MSSQL`$SQLEXPRESS da CHAY LAI. Hay chay lai J_MAIN.kjb de kiem tra phuc hoi." -ForegroundColor Green
Read-Host "Nhan Enter de dong"
