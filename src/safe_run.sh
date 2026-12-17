#!/bin/sh
# Watchdog wrapper for Kindle 3 Modern Dashboard (v1.0)
# Suspends Stock Kindle OS (cvm) while Dashboard is open,
# then resumes cvm and sends Alt+G (screen refresh) to return to the EXACT book page.

BASE="/mnt/us/modern_os"
LOG="$BASE/crash.log"
LOCK="/tmp/modern_os.pid"
EVEMU="/mnt/us/usbnet/bin/evemu-event"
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

repaint_stock_page() {
  # Kindle 3 shortcut: Alt + G forces full repaint on the exact current page without leaving the book
  if [ -x "$EVEMU" ]; then
    "$EVEMU" --sync /dev/input/event0 --type 1 --code 56 --value 1 2>/dev/null || true
    "$EVEMU" --sync /dev/input/event0 --type 1 --code 34 --value 1 2>/dev/null || true
    "$EVEMU" --sync /dev/input/event0 --type 1 --code 34 --value 0 2>/dev/null || true
    "$EVEMU" --sync /dev/input/event0 --type 1 --code 56 --value 0 2>/dev/null || true
  fi
}

restore_kindle() {
  [ "$RESTORED" -eq 1 ] && return
  RESTORED=1
  rm -f "$LOCK"
  killall fbink dd 2>/dev/null || true
  lipc-set-prop com.lab126.powerd preventScreenSaver 0 >/dev/null 2>&1 || true

  if pidof cvm >/dev/null 2>&1; then
    killall -CONT cvm 2>/dev/null || true
    sleep 1
    repaint_stock_page
  else
    /etc/init.d/framework restart >/dev/null 2>&1
  fi
}
trap 'restore_kindle; exit 130' INT TERM

echo "=== $(date) OPEN Dashboard v1.0 ===" >> "$LOG"
lipc-set-prop com.lab126.powerd preventScreenSaver 1 >/dev/null 2>&1 || true
killall -STOP cvm 2>/dev/null || true

sh "$BASE/os.sh" 2>> "$LOG"
RC=$?
echo "=== $(date) CLOSE Dashboard rc=$RC ===" >> "$LOG"

restore_kindle
exit $RC
