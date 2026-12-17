# Kindle 3 Modern OS — Architecture & Milestone Plan

Strategy locked: **Option A (Fast & Safe Shell Core first, ARMv6l C Native Reader in M3)**.

## 1. Layered Architecture

| Layer | Technology | Responsibility |
| :--- | :--- | :--- |
| **Boot & Safety Watchdog** | POSIX `sh` (`safe_run.sh`) | PID lock, crash logging, guaranteed synchronous Amazon Framework restart on exit |
| **UI & App Shell (M1–M2)** | POSIX `sh` + `FBInk v1.24.0` + `evtest` | Home dashboard, status bar, `/mnt/us/books/` library browser, system telemetry |
| **Native Reader Engine (M3–M4)** | Static `ARMv6l` C binary | Zero-latency `poll()` over `event0`/`event1`/`event2`, UTF-8 CJK pagination, TXT/MD then EPUB |
| **Smart Extensions (M5)** | Shell / lightweight HTTP + audio | Wi-Fi book sync, AI lookup endpoint, daily digest, 3.5mm audiobook player |

## 2. Directory Layout on Kindle 3 (`/mnt/us/`)
- `/mnt/us/modern_os/safe_run.sh` — Crash-safe launcher & watchdog
- `/mnt/us/modern_os/os.sh` — Modern OS shell (currently v0.3)
- `/mnt/us/modern_os/crash.log` — Stderr capture for debugging
- `/mnt/us/books/` — Clean user book library (isolated from Kindle system folders)
- `/mnt/us/extensions/modern_os/` — Manual KUAL launcher (no auto-boot hooks)

## 3. Milestones
- [x] **M0 (Bring-up & Safety)**: Jailbreak/KUAL/USBNetwork Wi-Fi SSH, passwordless key, 5-layer anti-brick rules, baseline backup.
- [ ] **M1 (Safe Core Shell v0.3)**: `safe_run.sh` watchdog, fixed white-on-black header, fixed System Monitor metrics, `/mnt/us/books/` library view, KUAL one-click launcher.
- [ ] **M2 (5-Way Navigation & UX)**: Unified cursor navigation using `event1` (`fiveway`) + page buttons, sleep/standby option, CJK font setup.
- [ ] **M3 (Native Reader v1)**: ARMv6l C cross-compiled TXT/Markdown reader with CJK line wrapping, bookmarks, and page-turn buttons.
- [ ] **M4 (Native Reader v2)**: EPUB parsing (ZIP + XHTML + TOC + chapter jump).
- [ ] **M5 (Smart Features)**: Wi-Fi sync, AI reading assistant, RSS/digest, audio playback.
