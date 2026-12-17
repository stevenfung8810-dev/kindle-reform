# Kindle 3 Safety, Anti-Brick Architecture & Recovery Guide

This document defines the mandatory safety boundaries for the **kindle-reform** project. Every script, launcher, binary, and feature must comply with these rules so a crash or bug can always be recovered in under a minute.

---

## 1. The Five-Layer Anti-Brick Defense

1. **Partition Isolation (Write Only to `/mnt/us`)**
   - All custom code, fonts, configs, caches, and logs live strictly inside `/mnt/us/modern_os/` (the FAT32 user partition mounted as `D:` on Windows).
   - Keep the root filesystem `/` (`/dev/mmcblk0p1`, only ~109 MB free) strictly **read-only (`ro`)**.
   - **Never** run `mntroot rw` during normal UI, shell, or reader development.
   - Result: Amazon's stock bootloader (`u-boot`), Linux kernel, and `/etc/init.d/` remain 100% untouched.

2. **Manual Launch First + Dead-Man's Switch**
   - During development, Modern OS is launched **manually** via SSH or KUAL. No auto-start hooks are added to system boot scripts.
   - Any future auto-boot mechanism **must** check for a sentinel file on the user partition (for example `/mnt/us/ENABLE_AUTOBOOT`). If an auto-boot loop ever happens, deleting that file via USB immediately restores stock Kindle OS.

3. **Persistent SSH + Safe Wrapper (`safe_run.sh`)**
   - Keep USBNetwork Wi-Fi SSH enabled during development so we can always kill hung processes and inspect logs even if the E-Ink screen freezes.
   - Wrap Modern OS execution in a tiny POSIX shell watchdog (`safe_run.sh`) that traps exits/crashes, logs stderr to `/mnt/us/modern_os/crash.log`, and offers clean recovery or synchronous `/etc/init.d/framework restart`.

4. **Hardware Escape Hatch & Auto-Rollback**
   - Reserve a highest-priority exit trigger in the input router to terminate the UI and restore Amazon Framework synchronously (never backgrounded with `&`, which can be killed by SSH SIGHUP).
   - When testing experimental input/display code over SSH, prefer a bounded test timeout so a broken key handler cannot lock the device indefinitely.

5. **Baseline Backup Before Milestones**
   - Maintain snapshots of partition layout, mounts, installed extensions, and `usbnet/etc/config` inside `backups/` on the host PC before any major structural change.

---

## 2. Project Red Lines (Strictly Forbidden)

- Never modify `u-boot`, kernel partitions, or flash unverified firmware/kernel images.
- Never delete, move, or overwrite system libraries or files under `/`.
- Never run system-level changes when battery charge is below **30%**.
- Never commit SSH private keys (`.keys/`) to Git.

---

## 3. 30-Second Recovery Checklist

| Symptom | Fastest Safe Recovery |
| :--- | :--- |
| Screen frozen on custom UI, SSH still responds | Run `killall evtest fbink 2>/dev/null; /etc/init.d/framework restart` via `scripts\kssh.ps1` |
| Screen frozen and SSH disconnected | Slide and hold the Kindle 3 **Power switch for 15–20 seconds** to force a hard reboot into stock Kindle OS |
| Stuck on `Returning to Kindle OS...` | Wait 20s (Java framework cold start); if still stuck, run `/etc/init.d/framework restart` or `reboot` via SSH |
| Bad script syntax after Windows edit | Re-deploy using `scripts\deploy.ps1` (strips `\r` and verifies with `sh -n` before running) |
| Need to uninstall Modern OS completely | Delete `/mnt/us/modern_os/` (and any KUAL launcher folder under `/mnt/us/extensions/`); stock Kindle is untouched |
