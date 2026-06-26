# ===============================
# PORT MONITOR IDS - Blue Team
# ===============================

# --- Verificação de Administrador ---
$admin = ([Security.Principal.WindowsPrincipal] [Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)

if (-not $admin) {
    Write-Host "Execute como ADMINISTRADOR" -ForegroundColor Red
    Pause
    Exit
}

# --- Configurações ---
$interval = 5
$scanThreshold = 20
$beaconThreshold = 10
$alertSound = $true

# --- Diretório de logs ---
$logDir = "$env:USERPROFILE\Desktop\RodarPortMonitorr"

if (!(Test-Path $logDir)) {
    New-Item -ItemType Directory -Path $logDir | Out-Null
}

$logTxt = "$logDir\monitor_log.txt"
$logCsv = "$logDir\monitor_log.csv"

Remove-Item $logTxt -ErrorAction Ignore
Remove-Item $logCsv -ErrorAction Ignore

# --- Portas suspeitas ---
$suspiciousPorts = @(4444,1337,6667,31337,12345,54321,2222)

# --- Tabelas internas ---
$previousConnections = @{}
$scanTracker = @{}
$beaconTracker = @{}

# --- Som de alerta ---
function Alert-Sound {
if($alertSound){
[console]::beep(900,300)
}
}

# --- Nome do processo ---
function Get-ProcessSafe {
param([int]$ProcessId)

try {
(Get-Process -Id $ProcessId -ErrorAction Stop).ProcessName
}
catch {
"N/A"
}
}

# --- Geolocalização IP ---
function Get-IPCountry {
param($ip)

if($ip -match "^(127|192\.168|10\.|172\.)"){
return "LOCAL"
}

try{
$r = Invoke-RestMethod "http://ip-api.com/json/$ip" -TimeoutSec 3
$r.country
}
catch{
"Unknown"
}
}

# --- Cabeçalho ---
Clear-Host
Write-Host "===============================" -ForegroundColor Cyan
Write-Host "     PORT MONITOR IDS" -ForegroundColor Green
Write-Host "     Blue Team Mode" -ForegroundColor Yellow
Write-Host "===============================" -ForegroundColor Cyan

while($true){

$timestamp = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss")

$tcp = Get-NetTCPConnection
$udp = Get-NetUDPEndpoint

$connections = @()

foreach($c in $tcp){

$country = Get-IPCountry $c.RemoteAddress

$obj = [PSCustomObject]@{

Time=$timestamp
Protocol="TCP"
LocalPort=$c.LocalPort
RemoteAddress=$c.RemoteAddress
RemotePort=$c.RemotePort
Country=$country
State=$c.State
PID=$c.OwningProcess
Process=Get-ProcessSafe $c.OwningProcess

}

$connections += $obj

}

foreach($u in $udp){

$obj = [PSCustomObject]@{

Time=$timestamp
Protocol="UDP"
LocalPort=$u.LocalPort
RemoteAddress="-"
RemotePort="-"
Country="-"
State="-"
PID=$u.OwningProcess
Process=Get-ProcessSafe $u.OwningProcess

}

$connections += $obj

}

Clear-Host

Write-Host "PORT MONITOR IDS" -ForegroundColor Green
Write-Host "Atualização: $timestamp"
Write-Host ""

foreach($conn in $connections){

$key = "$($conn.Protocol)-$($conn.LocalPort)-$($conn.RemoteAddress)-$($conn.Process)"

if(!$previousConnections.ContainsKey($key)){

Write-Host "[NOVA]" -ForegroundColor Green -NoNewline
Write-Host " $($conn.Protocol) $($conn.LocalPort) -> $($conn.RemoteAddress) $($conn.Country) ($($conn.Process))"

Alert-Sound

}

$previousConnections[$key] = $true

# --- portas suspeitas ---
if($suspiciousPorts -contains $conn.LocalPort){

Write-Host "[BACKDOOR?]" -ForegroundColor Red
Write-Host " Porta suspeita: $($conn.LocalPort) Processo: $($conn.Process)"

Alert-Sound

}

# --- port scan ---
if($conn.RemoteAddress -ne "-" -and $conn.RemoteAddress -ne "127.0.0.1"){

if(!$scanTracker.ContainsKey($conn.RemoteAddress)){
$scanTracker[$conn.RemoteAddress] = 0
}

$scanTracker[$conn.RemoteAddress]++

if($scanTracker[$conn.RemoteAddress] -gt $scanThreshold){

Write-Host "[PORT SCAN SUSPEITO]" -ForegroundColor Magenta
Write-Host "IP: $($conn.RemoteAddress)"

Alert-Sound

}

}

# --- beacon C2 ---
if($conn.RemoteAddress -ne "-"){

if(!$beaconTracker.ContainsKey($conn.RemoteAddress)){
$beaconTracker[$conn.RemoteAddress] = 0
}

$beaconTracker[$conn.RemoteAddress]++

if($beaconTracker[$conn.RemoteAddress] -gt $beaconThreshold){

Write-Host "[C2 BEACON POSSIVEL]" -ForegroundColor Yellow
Write-Host "Comunicação repetitiva com: $($conn.RemoteAddress)"

}

}

}

# --- estatísticas ---
$totalTCP = $tcp.Count
$totalUDP = $udp.Count
$procCount = ($connections.Process | Select-Object -Unique).Count

Write-Host ""
Write-Host "========== ESTATISTICAS ==========" -ForegroundColor Cyan
Write-Host "TCP: $totalTCP"
Write-Host "UDP: $totalUDP"
Write-Host "Processos únicos: $procCount"

# --- logs ---
Add-Content $logTxt "=== $timestamp ==="

$connections | ForEach-Object{
Add-Content $logTxt "$($_.Protocol) $($_.LocalPort) $($_.RemoteAddress) $($_.Country) $($_.Process)"
}

$connections | Export-Csv $logCsv -Append -NoTypeInformation

Start-Sleep $interval

}