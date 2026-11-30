# Helper script to enable TCP/IP (port 1433) on SQL Server Express (MSSQL$SQLEXPRESS)
# and enable SQL Server Browser so Pentaho JDBC can connect to localhost\SQLEXPRESS or localhost:1433.

$ErrorActionPreference = 'Stop'

$isAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
if (-not $isAdmin) {
    Write-Host "Yeu cau quyen Administrator. Dang mo cua so PowerShell moi voi quyen Admin..." -ForegroundColor Yellow
    $psi = New-Object System.Diagnostics.ProcessStartInfo
    $psi.FileName = 'powershell.exe'
    $psi.Arguments = "-NoProfile -ExecutionPolicy Bypass -File `"$PSCommandPath`""
    $psi.Verb = 'runas'
    try {
        $proc = [System.Diagnostics.Process]::Start($psi)
        $proc.WaitForExit()
        exit $proc.ExitCode
    } catch {
        Write-Error "Khong the nang quyen Administrator: $_"
        exit 1
    }
}

$tcpKey = Get-Item "HKLM:\SOFTWARE\Microsoft\Microsoft SQL Server\MSSQL*.SQLEXPRESS\MSSQLServer\SuperSocketNetLib\Tcp" -ErrorAction Stop | Select-Object -First 1
$tcpPath = $tcpKey.PSPath
$ipAllPath = Join-Path $tcpPath 'IPAll'

Write-Host "Dang bat TCP/IP tai $tcpPath ..."
Set-ItemProperty -Path $tcpPath -Name 'Enabled' -Value 1
Set-ItemProperty -Path $ipAllPath -Name 'TcpPort' -Value '1433'
Set-ItemProperty -Path $ipAllPath -Name 'TcpDynamicPorts' -Value ''

Write-Host "Dang bat dich vu SQLBrowser..."
Set-Service -Name 'SQLBrowser' -StartupType Automatic
if ((Get-Service -Name 'SQLBrowser').Status -ne 'Running') {
    Start-Service -Name 'SQLBrowser'
}

Write-Host "Dang khoi dong lai MSSQL`$SQLEXPRESS..."
Restart-Service -Name 'MSSQL$SQLEXPRESS' -Force

Write-Host "Dang kiem tra cong 1433..."
$check = Test-NetConnection -ComputerName '127.0.0.1' -Port 1433
if ($check.TcpTestSucceeded) {
    Write-Host "THANH CONG: SQL Server Express da mo cong 1433." -ForegroundColor Green
} else {
    Write-Warning "Cong 1433 chua phan hoi. Hay kiem tra SQL Server Configuration Manager."
}

Read-Host "Nhan Enter de dong"
