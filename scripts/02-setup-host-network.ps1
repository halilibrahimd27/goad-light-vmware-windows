<#
.SYNOPSIS
    Configures the Windows host so it can reach the GOAD host-only network.
    Host'un GOAD host-only agina (192.168.56.0/24) girmesini saglar.

.DESCRIPTION
    On Windows + VMware, when the host-only vmnet has DHCP disabled, the host's
    virtual adapter gets no IP (falls back to 169.254.x / APIPA). Then Kali and
    the host cannot reach the DCs even though the VMs can reach each other.
    This script:
      1. Finds the VMware host-only adapter on the 192.168.56.0/24 network
      2. Assigns it 192.168.56.1
      3. Sets its firewall profile to Private
      4. Adds an inbound allow rule for the lab subnet

    NOTE: The static IP may be lost on reboot -> re-run this script if Kali
    cannot ping the DCs after restarting.

.USAGE
    Run as Administrator:
        powershell -ExecutionPolicy Bypass -File scripts\02-setup-host-network.ps1
#>

# --- Self-elevate if not admin ---
if (-not ([Security.Principal.WindowsPrincipal] [Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    Write-Host "[*] Admin gerekiyor, yeniden baslatiliyor..." -ForegroundColor Yellow
    Start-Process powershell "-ExecutionPolicy Bypass -File `"$PSCommandPath`"" -Verb RunAs
    exit
}

$hostIp   = "192.168.56.1"
$prefix   = 24
$subnet   = "192.168.56.0/24"

Write-Host "[*] VMware host-only adaptorleri araniyor..." -ForegroundColor Cyan
$adapters = Get-NetAdapter | Where-Object { $_.InterfaceDescription -like "*VMware*" -and $_.Status -eq "Up" }

# Try to find one already on 56.x, else pick a VMnet host-only adapter
$target = $null
foreach ($a in $adapters) {
    $ips = Get-NetIPAddress -InterfaceIndex $a.ifIndex -AddressFamily IPv4 -ErrorAction SilentlyContinue
    foreach ($ip in $ips) {
        if ($ip.IPAddress -like "192.168.56.*") { $target = $a; break }
    }
    if ($target) { break }
}

if (-not $target) {
    Write-Host "[!] 192.168.56.x uzerinde VMware adaptoru bulunamadi." -ForegroundColor Yellow
    Write-Host "    Mevcut VMware adaptorleri:" -ForegroundColor Yellow
    $adapters | Format-Table Name, ifIndex, InterfaceDescription -AutoSize
    $name = Read-Host "Kullanilacak adaptor adini yaz (ornek: VMware Network Adapter VMnet1)"
    $target = Get-NetAdapter -Name $name -ErrorAction Stop
}

Write-Host "[*] Hedef adaptor: $($target.Name) (ifIndex $($target.ifIndex))" -ForegroundColor Cyan

# Remove any existing IPv4 on this adapter, then set ours
try {
    Get-NetIPAddress -InterfaceIndex $target.ifIndex -AddressFamily IPv4 -ErrorAction SilentlyContinue |
        Where-Object { $_.IPAddress -notlike "169.254.*" } |
        Remove-NetIPAddress -Confirm:$false -ErrorAction SilentlyContinue
} catch {}

try {
    New-NetIPAddress -InterfaceIndex $target.ifIndex -IPAddress $hostIp -PrefixLength $prefix -ErrorAction Stop | Out-Null
    Write-Host "[+] $hostIp atandi." -ForegroundColor Green
} catch {
    if ($_.Exception.Message -match "already exists|Instance") {
        Write-Host "[=] $hostIp zaten atanmis." -ForegroundColor Yellow
    } else { throw }
}

# Firewall profile -> Private
try {
    Set-NetConnectionProfile -InterfaceIndex $target.ifIndex -NetworkCategory Private -ErrorAction SilentlyContinue
    Write-Host "[+] Ag profili Private yapildi." -ForegroundColor Green
} catch { Write-Host "[=] Profil ayarlanamadi (onemli degil)." -ForegroundColor Yellow }

# Firewall rule for lab subnet
if (-not (Get-NetFirewallRule -DisplayName "GOAD Lab 56.x" -ErrorAction SilentlyContinue)) {
    New-NetFirewallRule -DisplayName "GOAD Lab 56.x" -Direction Inbound -RemoteAddress $subnet -Action Allow | Out-Null
    Write-Host "[+] Firewall kurali eklendi (GOAD Lab 56.x)." -ForegroundColor Green
} else {
    Write-Host "[=] Firewall kurali zaten var." -ForegroundColor Yellow
}

Write-Host ""
Write-Host "[*] Dogrulama:" -ForegroundColor Cyan
Get-NetIPAddress -InterfaceIndex $target.ifIndex -AddressFamily IPv4 | Where-Object {$_.IPAddress -like "192.168.56.*"} | Format-Table IPAddress, PrefixLength -AutoSize
Write-Host "[OK] Host artik 192.168.56.0/24 aginda. Simdi: ping 192.168.56.3 / 192.168.56.10" -ForegroundColor Green
