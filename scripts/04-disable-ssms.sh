#!/usr/bin/env bash
#
# 04-disable-ssms.sh
# --------------------------------------------------------------------
# Disables the SQL Server Management Studio (SSMS) install play in GOAD.
# GOAD'da SSMS kurulum play'ini devre disi birakir.
#
# WHY / NEDEN:
#   The SSMS installer (~700MB) is the most common place GOAD provisioning
#   hangs (30+ minutes stuck on "Install SSMS on srv02"). SSMS is OPTIONAL:
#   the MSSQL service and ALL vulnerabilities are installed before it, and
#   an attacker uses impacket-mssqlclient from Kali, not SSMS.
#
# WHERE / NEREDE:
#   Run INSIDE the PROVISIONING VM (or wherever ~/GOAD/ansible lives).
#   PROVISIONING VM icinde calistir.
#
# USAGE:
#   bash 04-disable-ssms.sh
#   bash 04-disable-ssms.sh /path/to/servers.yml   # ozel yol
# --------------------------------------------------------------------
set -euo pipefail

FILE="${1:-$HOME/GOAD/ansible/servers.yml}"

if [[ ! -f "$FILE" ]]; then
    echo "[!] $FILE bulunamadi. Dogru yolu arguman olarak ver:"
    echo "    bash 04-disable-ssms.sh /home/vagrant/GOAD/ansible/servers.yml"
    exit 1
fi

if grep -qE '^\s*#.*mssql_ssms' "$FILE"; then
    echo "[=] SSMS zaten yorumlanmis gibi gorunuyor."
fi

# Backup
cp "$FILE" "${FILE}.bak.$(date +%s)"

# Comment the 4-line SSMS play block. Matches the standard GOAD block:
#   - name: "Install SQL Server Management Studio"
#     hosts: mssql_ssms
#     roles:
#        - { role: 'mssql_ssms', tags: 'mssql_ssms'}
python3 - "$FILE" <<'PYEOF'
import re, sys
f = sys.argv[1]
s = open(f).read()

pattern = re.compile(
    r'(- name:\s*"Install SQL Server Management Studio".*?mssql_ssms.*?\})',
    re.DOTALL
)

def comment_block(m):
    block = m.group(1)
    return "\n".join("#" + line if line.strip() else line for line in block.split("\n"))

new, n = pattern.subn(comment_block, s)
if n:
    open(f, "w").write(new)
    print(f"[+] SSMS play yorumlandi ({n} blok). Yedek: {f}.bak.*")
else:
    print("[!] SSMS blogu otomatik bulunamadi. Manuel yorumla:")
    print("    nano %s  ->  'Install SQL Server Management Studio' blogunun 4 satirinin basina # koy" % f)
PYEOF

echo "[OK] Simdi host'ta 'install' tekrar calistir; SSMS artik atlanacak."
