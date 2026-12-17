# Kindle Reform — Kindle 3 Modern OS Project

Building a 100% custom, keyboard-first, modern E-Ink Linux OS and native e-book reader from first principles on a jailbroken **Kindle 3 (Kindle Keyboard)**.

## Design Philosophy
- **Own every layer**: No opaque third-party frontends (like KOReader's legacy non-touch file manager). If something breaks, we understand the exact stack and can fix it immediately.
- **Zero brick risk**: Never modify the root filesystem (`/`). All custom OS code, configs, fonts, and libraries live strictly inside `/mnt/us/modern_os/`.
- **Keyboard-first modern UX**: Designed specifically for physical QWERTY keys, 5-way D-pad, and side page-turn buttons on a 600×800 E-Ink screen.

## Verified Hardware & OS Baseline (Live Telemetry)
| Component | Verified Value |
| :--- | :--- |
| **Model** | Kindle 3 (Kindle Keyboard) 3G + Wi-Fi (`k3g`, Serial prefix `B006`) |
| **Firmware** | `3.4.3 (3543620001)` |
| **CPU** | Freescale i.MX35 (`ARMv6l`, ARM1136J-S rev 3, VFP hardware float) |
| **Kernel** | `Linux 2.6.26-rt-lab126` |
| **Display** | 6" E-Ink Pearl, `600x800`, 4bpp (16-level grayscale), 167 dpi (`eink_fb`, no touch) |
| **Memory (RAM)** | `250 MB` total (`168 MB free` with Amazon UI; **`219 MB free / 31 MB used`** with Amazon UI stopped) |
| **Storage** | `/` = `646.8 MB` (`109.2 MB free`, do not touch); `/mnt/us` = `3.1 GB` (`3.0 GB free`) |
| **Input Devices** | `/dev/input/event0` (`mxckpd`), `/dev/input/event1` (`fiveway`), `/dev/input/event2` (`volume`) |
| **Native Graphics** | `FBInk v1.24.0` (`/mnt/us/usbnet/bin/fbink`) with TrueType (`Helvetica_LT_*`, `Caecilia_LT_*`) & PNG/JPG support |
| **Battery Telemetry** | `gasgauge-info -s` |

## Repository Structure
- `docs/SETUP_AND_TROUBLESHOOTING.md` — Full jailbreak-to-SSH runbook and every problem/solution discovered during bring-up.
- `src/os.sh` — Modern OS shell prototype (currently v0.2).
- `scripts/deploy.ps1` — Windows PowerShell deploy script (auto-strips CRLF and runs BusyBox syntax verification).

## Roadmap
- [x] **Phase 0 (Bring-up)**: MKK + 2025 DevCerts + KUAL + MRPI + USBNetwork Wi-Fi SSH + full hardware telemetry.
- [x] **Phase 1 (v0.1–v0.2 Prototype)**: Stop Amazon Framework, render vector-font Modern OS home screen with FBInk, verify live keypad input (`219 MB` free RAM).
- [ ] **Phase 2 (v0.3 Core Shell)**: Fix pure white-on-black header bar, safe framework exit, 5-way D-pad cursor navigation (`event1`), KUAL one-click standalone launcher (no PC needed), and power/sleep management.
- [ ] **Phase 3 (Native Reader)**: Build our own clean, fast TXT / EPUB reader with CJK font support, page-turn buttons, bookmarks, and reading progress.
- [ ] **Phase 4 (Modern Smart Features)**: Wi-Fi book sync, AI reading assistant / dictionary endpoint, daily digest / RSS, and audio/audiobook playback via 3.5mm jack & stereo speakers.
