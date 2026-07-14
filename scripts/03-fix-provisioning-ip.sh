#!/usr/bin/env bash
#
# 03-fix-provisioning-ip.sh
# --------------------------------------------------------------------
# Run this INSIDE the PROVISIONING VM (the Ubuntu jumpbox GOAD creates).
# PROVISIONING VM'inin ICINDE calistir (GOAD'in olusturdugu Ubuntu jumpbox).
#
# WHY / NEDEN:
#   On Windows hosts, vagrant-vmware-desktop cannot auto-configure the
#   secondary (host-only) network adapter. The Windows DCs fix themselves
#   via fix_ip.ps1, but the Ubuntu PROVISIONING box does NOT get 192.168.56.3.
#   Result during install:
#       ssh: connect to host 192.168.56.3 port 22: Connection timed out
#   This script assigns 192.168.56.3 to the second interface.
#
# LOGIN / GIRIS: vagrant / vagrant  (VMware console)
#
# USAGE:
#   sudo bash 03-fix-provisioning-ip.sh          # temporary (until reboot)
#   sudo bash 03-fix-provisioning-ip.sh --persist # also write netplan
# --------------------------------------------------------------------
set -euo pipefail

TARGET_IP="192.168.56.3/24"
PERSIST=false
[[ "${1:-}" == "--persist" ]] && PERSIST=true

# Detect the second (non-NAT) interface. NAT is usually the one WITH a default route.
NAT_IF=$(ip route | awk '/default/ {print $5; exit}')
SECOND_IF=$(ip -o link show | awk -F': ' '{print $2}' | grep -vE '^lo$' | grep -v "$NAT_IF" | head -n1)

if [[ -z "$SECOND_IF" ]]; then
    echo "[!] Ikinci ag karti bulunamadi. 'ip a' ile elle bak."
    ip a
    exit 1
fi

echo "[*] NAT interface     : $NAT_IF"
echo "[*] Host-only interface: $SECOND_IF  <- buna $TARGET_IP verilecek"

# --- temporary (immediate) ---
sudo ip addr add "$TARGET_IP" dev "$SECOND_IF" 2>/dev/null || echo "[=] IP zaten var olabilir."
sudo ip link set "$SECOND_IF" up
echo "[+] $TARGET_IP -> $SECOND_IF (aktif)."

# --- persistent (netplan) ---
if $PERSIST; then
    NETPLAN_FILE="/etc/netplan/99-goad.yaml"
    sudo tee "$NETPLAN_FILE" > /dev/null <<EOF
network:
  version: 2
  ethernets:
    $SECOND_IF:
      dhcp4: false
      addresses:
        - $TARGET_IP
EOF
    sudo chmod 600 "$NETPLAN_FILE"
    sudo netplan apply
    echo "[+] Kalici netplan yazildi: $NETPLAN_FILE"
fi

echo ""
echo "[*] Dogrulama:"
ip a show "$SECOND_IF" | grep -E "inet |state"
echo "[OK] Simdi host'tan test et:  ping 192.168.56.3"
