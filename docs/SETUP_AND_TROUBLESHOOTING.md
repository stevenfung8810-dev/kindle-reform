# Kindle 3 Setup Workflow & Troubleshooting Log

Complete record of how we brought up a jailbroken **Kindle 3 (`k3g`, `B006`, FW `3.4.3`)** from USB Mass Storage to live Wi-Fi SSH root shell and native FBInk custom OS execution.

---

## 1. Initial Device Verification
- **Serial Prefix**: `B006` -> sub-model **`k3g`** (Kindle 3 3G + Wi-Fi, US/Canada).
  - Reference: `B008` = `k3w`, `B006` = `k3g`, `B00A` = `k3gb`.
- **Firmware**: `Kindle 3.4.3 (3543620001)` (final official release; required for 2025 KUAL certs).
- **Pre-existing Jailbreak**: `linkjail` and `linkss` already present on `D:\`.
- **Wi-Fi MAC**: `28:EF:01:4C:05:A7` (2.4 GHz Wi-Fi only).

---

## 2. Installing MKK + 2025 DevCerts + KUAL + MRPI + USBNetwork

### Required Packages (from MobileRead NiLuJe Snapshots `t=225030`)
1. **MKK**: `kindle-mkk-20141129-r18833.tar.xz` -> `Update_mkk-20141129-k3g-B006_install.bin` (copy to `D:\` root -> `Update Your Kindle`).
2. **2025 KeyStore Update** (from MobileRead post `p=4506164`): `DevCerts-20250419-KeyStore.zip` -> `Update_mkk-20250419-k3g-B006_keystore-install.bin` (copy to `D:\` root with **Wi-Fi OFF** -> `Update Your Kindle`).
3. **KUAL**: `KUAL-v2.7.37-gfcb45b5-20250419.tar.xz` -> `KUAL-KDK-1.0.azw2` (copy to `D:\documents\`).
4. **MRPI**: `kual-mrinstaller-1.7.N-r19303.tar.xz` -> `extensions\MRInstaller\` (copy to `D:\extensions\`).
5. **USBNetwork**: `kindle-usbnetwork-0.57.N-r18979.tar.xz` -> `Update_usbnetwork_0.57.N_k2_dx_k3_install.bin` (copy to `D:\mrpackages\`, install via `KUAL -> Helper -> Install MR Packages`).

---

## 3. Enabling Wi-Fi SSH & Connecting from Windows 11

### Enable Wi-Fi SSH
1. Connect Kindle 3 to 2.4 GHz home Wi-Fi (`Menu -> Settings -> Wi-Fi Settings`).
2. Ensure USBNetwork is **OFF (USBMS mode)** before changing settings in KUAL, OR edit `D:\usbnet\etc\config` with **UNIX LF line endings**:
   - `USE_WIFI="true"`
   - `USE_WIFI_SSHD_ONLY="true"`
3. In KUAL: `USBNetwork -> Toggle USBNetwork` (enable) -> check `USBNetwork Status` shows `enabled (..., sshd up)`.

### Find Kindle Wi-Fi IP via MAC (PowerShell)
```powershell
$mac = "28-ef-01-4c-05-a7"
$hit = arp -a | Select-String $mac
if (-not $hit) {
  $prefix = (Get-NetIPAddress -AddressFamily IPv4 -InterfaceAlias "Wi-Fi" | Select-Object -First 1).IPAddress -replace '\.\d+$',''
  1..254 | ForEach-Object { $null = [System.Net.NetworkInformation.Ping]::new().SendPingAsync("$prefix.$_", 200) }
  Start-Sleep -Seconds 2
  $hit = arp -a | Select-String $mac
}
$hit
```

### Root Password Formula (Kindle 3)
`fiona` + `md5("<16-char-uppercase-serial>\n")[7:11]` (4-char) or `[7:10]` (3-char).

### SSH Command (Windows 11 OpenSSH Compatible)
```powershell
ssh -o StrictHostKeyChecking=no -o HostKeyAlgorithms=+ssh-rsa -o PubkeyAcceptedAlgorithms=+ssh-rsa root@<KINDLE_IP>
```

---

## 4. Problems Encountered & Verified Solutions

| # | Problem | Root Cause | Verified Fix |
| :--- | :--- | :--- | :--- |
| 1 | `Update_usbnetwork_0.57.N_k2_dx_k3_install.bin` did not create `usbnet` folder via `Update Your Kindle` | NiLuJe Snapshots packages (`README_FIRST.txt`) require **MRPI**, not stock OTA update | Installed MKK + KUAL + MRPI, placed `.bin` in `D:\mrpackages\`, ran `KUAL -> Helper -> Install MR Packages` |
| 2 | Clicking **KUAL** on Kindle 3 did nothing | `KUAL v2.7.37 (2025-04-19)` is signed with updated 2025 keystore; 2014 MKK certs expired | Installed `Update_mkk-20250419-k3g-B006_keystore-install.bin` from `DevCerts-20250419-KeyStore.zip` (Wi-Fi OFF) |
| 3 | Windows 11 did not show Kindle 3 USBNetwork as a network adapter | Windows `usbser.sys` hijacked `VID_0525&PID_A4A2` as `USB Serial Device (COM3)` under `Ports` | Switched to **Wi-Fi SSH** (`USE_WIFI="true"`, `USE_WIFI_SSHD_ONLY="true"`), bypassing Windows RNDIS driver issues completely |
| 4 | KUAL showed `must be in usbms mode to safely do this` when toggling Wi-Fi SSH | USBNetwork was still active (`enabled`) | Toggle USBNetwork OFF first (verify `disabled`), then toggle Wi-Fi SSH, then turn USBNetwork back ON |
| 5 | `ssh: connect to host 192.168.1.122 port 22: Connection timed out` | `USE_WIFI` was not active yet so Kindle `iptables` dropped TCP 22 on `wlan0` | Properly enabled `Allow SSH over WiFi` while in USBMS mode, then re-enabled USBNetwork |
| 6 | Windows 11 `ssh` fails to negotiate host key with Kindle 3 Dropbear | OpenSSH disabled legacy `ssh-rsa` by default | Pass `-o HostKeyAlgorithms=+ssh-rsa -o PubkeyAcceptedAlgorithms=+ssh-rsa` |
| 7 | BusyBox `grep -E` failed | Kindle 3 BusyBox `v1.7.2` does not support `-E` | Use multiple `-e` flags (`grep -e "Name=" -e "Handlers="`) or `awk` |
| 8 | `/mnt/us/modern_os/os.sh: syntax error: end of file unexpected (expecting "done")` | PowerShell pipeline appended Windows `\r` (CRLF) to file | Pipe through `tr -d '\r'` on Kindle side + verify with `sh -n` |
| 9 | Screen stuck on `Returning to Kindle OS...` after pressing `Q` | Background `/etc/init.d/framework start &` was killed by SIGHUP when SSH session closed | Run `/etc/init.d/framework restart` synchronously (takes ~15–20s for Java CVM) or `reboot` |
| 10 | Header text invisible over black bar in v0.2 | `FBInk -O` (bgless) + `-C WHITE` behaved unexpectedly on legacy 4bpp `einkfb` | Use `-h` (invert) or explicit background/foreground testing in v0.3 |
