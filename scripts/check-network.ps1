<#
.SYNOPSIS
    Diagnoses GOAD host-only network connectivity from the Windows host.
    Windows host'tan GOAD ag baglantisini teshis eder.

.USAGE
    powershell -ExecutionPolicy Bypass -File scripts\check-network.ps1
#>

Write-Host "===== GOAD Network Check =====" -ForegroundColor Cyan
Write-Host ""

# 1. Host VMnet adapter on 56.x?
Write-Host "[1] Host'ta 192.168.56.x adaptoru:" -ForegroundColor Yellow
$found = $false
Get-NetIPAddress -AddressFamily IPv4 -ErrorAction SilentlyContinue |
    Where-Object { $_.IPAddress -like "192.168.56.*" } |
    ForEach-Object {
        $alias = (Get-NetAdapter -InterfaceIndex $_.InterfaceIndex).Name
        Write-Host ("    [OK] {0} -> {1}" -f $alias, $_.IPAddress) -ForegroundColor Green
        $found = $true
    }
if (-not $found) {
    Write-Host "    [!] 192.168.56.x adaptoru YOK -> 02-setup-host-network.ps1 calistir" -ForegroundColor Red
}
Write-Host ""

# 2. Ping targets
$targets = @{
    "PROVISIONING" = "192.168.56.3"
    "DC01 kingslanding" = "192.168.56.10"
    "DC02 winterfell"   = "192.168.56.11"
    "SRV02 castelblack" = "192.168.56.22"
    "Kali"              = "192.168.56.250"
}
Write-Host "[2] Hedeflere ping / TCP test:" -ForegroundColor Yellow
foreach ($t in $targets.GetEnumerator()) {
    $ping = Test-Connection -ComputerName $t.Value -Count 1 -Quiet -ErrorAction SilentlyContinue
    if ($ping) {
        Write-Host ("    [OK ] {0,-20} {1}  (ping)" -f $t.Name, $t.Value) -ForegroundColor Green
    } else {
        # ICMP may be blocked; try TCP 445/22
        $port = if ($t.Value -eq "192.168.56.3") { 22 } else { 445 }
        $tcp = Test-NetConnection -ComputerName $t.Value -Port $port -WarningAction SilentlyContinue
        if ($tcp.TcpTestSucceeded) {
            Write-Host ("    [OK ] {0,-20} {1}  (ping X, TCP {2} OK)" -f $t.Name, $t.Value, $port) -ForegroundColor Green
        } else {
            Write-Host ("    [FAIL] {0,-20} {1}" -f $t.Name, $t.Value) -ForegroundColor Red
        }
    }
}
Write-Host ""
Write-Host "Ipuclari:" -ForegroundColor Cyan
Write-Host "  - Host'ta 56.x yok       -> scripts\02-setup-host-network.ps1"
Write-Host "  - .3 (PROVISIONING) fail -> PROVISIONING VM'de scripts\03-fix-provisioning-ip.sh"
Write-Host "  - Ping fail ama TCP OK   -> firewall ICMP'yi bloklamis, sorun degil"
Write-Host "  - Hepsi fail             -> vmnet 'Connect host adapter' isaretli mi + Kali eth1 IP?"
