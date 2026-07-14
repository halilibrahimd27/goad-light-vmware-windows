# 🏰 VMware + Windows Üzerinde GOAD-Light — Eksiksiz Kurulum Rehberi

> **GOAD-Light** (Game of Active Directory) lab'ını **Windows host + VMware Workstation** üzerinde kurmak için, resmi dokümanların atladığı **her gerçek tuzağı çözerek** yazılmış, uçtan uca test edilmiş rehber.

**🌍 Dil:** [🇬🇧 English](README.md) · Türkçe (bu dosya)

---

## 📖 Bu nedir?

Orange Cyberdefense'in [GOAD (Game of Active Directory)](https://github.com/Orange-Cyberdefense/GOAD) projesi, kasıtlı olarak zafiyetli bir Active Directory lab'ı — **OSCP / OSCP+ AD pratiği**, sızma testi eğitimi ve red-team antrenmanı için birebir.

**Windows + VMware Workstation** üzerinde kurarken, dokümanlarda geçmeyen birkaç tuzak seni bir gün uğraştırabilir. Bu repo, keşke elimde olsaydı dediğim rehber: **tüm fix'leri ana akışa gömüyor**, üstüne çalışmaya hazır **çözüm scriptleri** veriyor.

> **GOAD-Light** = 3 VM, 1 forest, 2 domain — RAM'e daha hafif ve OSCP'nin 3 makinelik AD zincirine neredeyse birebir uyuyor.

## ⚡ Bu rehber neden farklı?

Çoğu tutorial seni `install`'a kadar getirip yalnız bırakır. Bu rehber, GOAD'ı Windows'ta kıran **beş tuzağı** baştan çözer:

| # | Tuzak | Belirti | Çözüm |
|---|------|---------|-------|
| 1 | **Python 3.13/3.14 çok yeni** | `configparser.InvalidWriteError ... delimiter :` | Python 3.12 kullan |
| 2 | **GOAD `windows.py` bug** | `TypeError: is_in_path() takes 2 positional arguments but 3` | [`01-fix-windows-py.ps1`](scripts/01-fix-windows-py.ps1) |
| 3 | **Host lab ağında değil** | Kali/host DC'leri ping'leyemiyor (VM'ler birbirini görüyor) | [`02-setup-host-network.ps1`](scripts/02-setup-host-network.ps1) |
| 4 | **PROVISIONING VM IP alamıyor** | `ssh: connect to 192.168.56.3 ... timed out` | [`03-fix-provisioning-ip.sh`](scripts/03-fix-provisioning-ip.sh) |
| 5 | **SSMS kurulumu takılıyor** | `Install SSMS on srv02`'de 30+ dk asılı | [`04-disable-ssms.sh`](scripts/04-disable-ssms.sh) |

İyi haber: **`vagrant-vmware-desktop` plugin'i artık ücretli lisans istemiyor** (2025 sonu MPL açık kaynak) ve **VMware Workstation Pro kişisel kullanımda ücretsiz.**

---

## 🗺️ Mimari

```
┌─────────────────────────────────────────────────────────────┐
│  WINDOWS HOST (VMware Workstation)                            │
│   • goad.py + Vagrant  (orkestratör — host'ta çalışır)       │
│   • host-only vmnet karti: 192.168.56.1                      │
│                                                               │
│   ┌──────────────── VMware (host-only 192.168.56.0/24) ────┐ │
│   │  Kali (.250)  ← saldırgan                               │ │
│   │  PROVISIONING (.3)  ← geçici Ubuntu, Ansible koşar      │ │
│   │  DC01 kingslanding (.10)  sevenkingdoms.local           │ │
│   │  DC02 winterfell   (.11)  north.sevenkingdoms.local     │ │
│   │  SRV02 castelblack (.22)  north.* (Defender KAPALI)     │ │
│   └──────────────────────────────────────────────────────────┘ │
└─────────────────────────────────────────────────────────────┘
```
`goad.py` + Vagrant **host'ta** çalışmalı (`vagrant-vmware-desktop` plugin'i host'un VMware'ini sürer). Ansible, otomatik oluşan **PROVISIONING** VM'inde koşar (`-m vm` metodu).

---

## ✅ Ön Gereksinimler

- Windows 10/11 host, **~80–120 GB boş disk** ve önerilen **32 GB RAM**
- BIOS'ta CPU virtualization (VT-x/AMD-V) açık
- Güç ayarları → **asla uyuma** (indirme/reboot yarıda kesilmesin)
- VMware'de kurulu Kali

---

## 🚀 Kurulum

### Faz 1 — Windows host araçları
1. [Visual C++ 2019 Redistributable](https://aka.ms/vs/17/release/vc_redist.x64.exe)
2. [Vagrant](https://developer.hashicorp.com/vagrant/install) → **restart**
3. [Vagrant VMware Utility (driver)](https://developer.hashicorp.com/vagrant/install/vmware) — zorunlu
4. Plugin'ler (Admin PowerShell):
   ```powershell
   vagrant plugin install vagrant-reload vagrant-vmware-desktop winrm winrm-fs winrm-elevated
   ```

### Faz 2 — Python 3.12 + GOAD
> ⚠️ **Python 3.12 kullan, 3.14 değil.** Python 3.13+ `configparser`'ı sıkılaştırdı ve GOAD'ı kırıyor.
```cmd
:: önce Python 3.12 kur (py install 3.12  VEYA python.org klasik installer)
cd C:\lab
git clone https://github.com/Orange-Cyberdefense/GOAD.git
cd GOAD
py -3.12 -m venv .env
.env\Scripts\python.exe --version           :: 3.12.x YAZMALI
.env\Scripts\python.exe -m pip install --upgrade pip
.env\Scripts\python.exe -m pip install -r noansible_requirements.yml
```
> 🔑 Bundan sonra hep `.env\Scripts\python.exe goad.py`, **asla** `py goad.py`.

### Faz 2.5 — GOAD windows.py bug'ını düzelt (zorunlu)
```cmd
powershell -ExecutionPolicy Bypass -File scripts\01-fix-windows-py.ps1
```

### Faz 3 — Ağ (en kritik kısım)
Lab **192.168.56.0/24** kullanır. **VMware → Edit → Virtual Network Editor** (Admin):
- `192.168.56.0/24` host-only vmnet'i seç/oluştur, mask `255.255.255.0`
- ☑ **"Connect a host virtual adapter to this network"** ← atlaması kolay, kapalıysa her şey bozulur
- ☐ **"Use local DHCP service"** → KAPALI (GOAD statik IP kullanır)

Sonra host kartına IP + firewall kuralı:
```powershell
:: Admin olarak çalıştır
powershell -ExecutionPolicy Bypass -File scripts\02-setup-host-network.ps1
```
Kali'ye **ikinci NIC** ekle (VM kapalıyken): Adapter 1 = NAT, Adapter 2 = 56.x vmnet. Kali'de:
```bash
sudo nmcli con add type ethernet con-name goad-net ifname eth1 ip4 192.168.56.250/24
sudo nmcli con up goad-net
```

### Faz 4 — Kurulum
```cmd
.env\Scripts\python.exe goad.py -m vm
```
```
> check                    # hepsi yeşil
> set_provider vmware
> set_lab GOAD-Light
> set_ip_range 192.168.56
> install                  # y ile onayla
```

### Faz 4.6 — PROVISIONING IP fix (Windows'ta KESİN gerekir)
`ssh: connect to host 192.168.56.3 port 22: Connection timed out` görünce:
1. Install'ı `Ctrl+C` ile durdur (VM'ler SİLİNMEZ)
2. VMware tepsi ikonu → **"Open All Background Virtual Machines"** → **PROVISIONING**'i aç → giriş `vagrant`/`vagrant`
3. Çalıştır (scripti kopyala ya da komutları yaz):
   ```bash
   sudo bash 03-fix-provisioning-ip.sh          # ya da --persist (netplan)
   ```
4. Host'a dön: `ping 192.168.56.3`, sonra `install`'ı tekrar çalıştır.

### Faz 4.7 — SSMS takılırsa devre dışı bırak
Provisioning `Install SSMS on srv02`'de 30+ dk takılırsa:
```bash
# PROVISIONING içinde (~/GOAD/ansible olan yerde)
bash 04-disable-ssms.sh
```
Sonra `install` tekrar. SSMS opsiyonel — MSSQL ve tüm zafiyetler ondan önce kurulur.

### Faz 5 — Doğrulama + snapshot
```bash
# Kali'den
nxc smb 192.168.56.10 192.168.56.11 192.168.56.22
```
`sevenkingdoms.local`, `north.sevenkingdoms.local` ve üç makine adını görmelisin. Sonra:
```cmd
:: workspace\<INSTANCE-ID>-goad-light-vmware\provider içinde
vagrant snapshot save clean-goad
```
> `<INSTANCE-ID>` senin makinene özeldir — kendi `workspace\` klasörüne bak.

---

## 🩹 Çözüm Scriptleri

| Script | Nerede | Amaç |
|--------|--------|------|
| [`01-fix-windows-py.ps1`](scripts/01-fix-windows-py.ps1) | 🪟 Host (GOAD kökü) | `is_in_path()` bug yaması |
| [`02-setup-host-network.ps1`](scripts/02-setup-host-network.ps1) | 🪟 Host (Admin) | Host vmnet IP + firewall |
| [`03-fix-provisioning-ip.sh`](scripts/03-fix-provisioning-ip.sh) | 🐧 PROVISIONING VM | `192.168.56.3` ata |
| [`04-disable-ssms.sh`](scripts/04-disable-ssms.sh) | 🐧 PROVISIONING VM | SSMS play'ini yorumla |
| [`check-network.ps1`](scripts/check-network.ps1) | 🪟 Host | Bağlantı teşhisi |

---

## 🎯 Saldırı Hızlı Başlangıç (Kali)

`/etc/hosts`'a ekle:
```
192.168.56.10   kingslanding.sevenkingdoms.local kingslanding sevenkingdoms.local
192.168.56.11   winterfell.north.sevenkingdoms.local winterfell north.sevenkingdoms.local
192.168.56.22   castelblack.north.sevenkingdoms.local castelblack
```

| Teknik | Hedef kullanıcı | Araç |
|-----------|-------------|------|
| AS-REP Roasting | `brandon.stark` | `impacket-GetNPUsers` → hashcat `-m 18200` |
| Kerberoasting | `jon.snow` | `impacket-GetUserSPNs` → hashcat `-m 13100` |
| Password Spray | `hodor` (user=pass) | `nxc smb ... spray` |
| LLMNR + NTLM Relay | responder botları | `responder` + `ntlmrelayx` |
| ACL abuse zinciri | jaime→joffrey→…→varys→DA | BloodHound + `bloodyAD` |
| MSSQL + impersonation | `jon.snow`, `arya.stark` | `impacket-mssqlclient` |
| GPO abuse | `STARKWALLPAPER` | `SharpGPOAbuse` |

**Önerilen araç seti:** mimikatz · chisel · evil-winrm · impacket · proxychains · **BloodHound legacy 4.2/4.3** (yeni CE değil — çoğu rehber/sınav materyali legacy'ye göre).

---

## 🔒 Güvenlik notu

GOAD kasıtlı olarak zafiyetlidir. Zafiyetler **VM'lerin içinde**, VMware tarafından **host-only** ağda sandbox'lanmış durumdadır. Host'un zafiyetli hâle gelmez — **sadece lab VM'lerini asla gerçek ağına bridge etme.**

## 🙏 Teşekkürler

- [Orange Cyberdefense'in GOAD projesi](https://github.com/Orange-Cyberdefense/GOAD) — lab'ın kendisi
- Fix'ler gerçek bir uçtan uca kurulum + topluluk issue'larından damıtıldı ([#376](https://github.com/Orange-Cyberdefense/GOAD/issues/376))

## 📄 Lisans

MIT — [LICENSE](LICENSE) dosyasına bak. Bu bir topluluk dokümanıdır; GOAD'ın kendisi Orange Cyberdefense tarafından ayrı lisanslanır.

---

> ⭐ Bir gün debugging'den kurtardıysa, bir yıldız başkalarının da bulmasına yardım eder.
