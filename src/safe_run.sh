#!/bin/sh
# Watchdog wrapper for Kindle 3 Modern Dashboard (v1.1)
# Saves exact /dev/fb0 pixels (240KB in /tmp) before opening Dashboard,
# suspends cvm (SIGSTOP), and restores the EXACT previous screen on exit
# — works identically on Home, KUAL, or inside any book page!

BASE="/mnt/us/modern_os"
LOG="$BASE/crash.log"
LOCK="/tmp/modern_os.pid"
PREV_FB="/tmp/modern_os_prev_fb.raw"
FBINK="/mnt/us/usbnet/bin/fbink"
RESTORED=0

trap '' HUP

mkdir -p "$BASE"

if [ -f "$LOCK" ]; then
  OLD_PID=$(cat "$LOCK" 2>/dev/null)
  if [ -n "$OLD_PID" ] && kill -0 "$OLD_PID" 2>/dev/null; then
    exit 0
  fi
fi
echo $$ > "$LOCK"

restore_kindle() {
  [ "$RESTORED" -eq 1 ] && return
  RESTORED=1
  rm -f "$LOCK"
  killall fbink dd 2>/dev/null || true
  lipc-set-prop com.lab126.powerd preventScreenSaver 0 >/dev/null 2>&1 || true

  if [ -f "$PREV_FB" ]; then
    dd if="$PREV_FB" of=/dev/fb0 bs=4096 2>/dev/null || true
    rm -f "$PREV_FB"
    $FBINK -q -f -s </dev/null 2>/dev/null || true
  fi

  if pidof cvm >/dev/null 2>&1; then
    killall -CONT cvm 2>/dev/null || true
  else
    /etc/init.d/framework restart >/dev/null 2>&1
  fi
}
trap 'restore_kindle; exit 130' INT TERM

echo "=== $(date) OPEN Dashboard v1.1 ===" >> "$LOG"
lipc-set-prop com.lab126.powerd preventScreenSaver 1 >/dev/null 2>&1 || true
killall -STOP cvm 2>/dev/null || true

# Snapshot current 600x800 4bpp framebuffer (240KB) so exit restores exact pixels
dd if=/dev/fb0 of="$PREV_FB" bs=4096 2>/dev/null || true

sh "$BASE/os.sh" 2>> "$LOG"
RC=$?
echo "=== $(date) CLOSE Dashboard rc=$RC ===" >> "$LOG"

restore_kindle
exit $RC
