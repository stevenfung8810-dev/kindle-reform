#!/bin/sh
# Watchdog wrapper for Kindle 3 Modern OS
# Uses SIGSTOP/SIGCONT on cvm for instant (<1s) return to Kindle OS
# without cold-restarting framework or dropping Wi-Fi SSH.

BASE="/mnt/us/modern_os"
LOG="$BASE/crash.log"
LOCK="/tmp/modern_os.pid"
FBINK="/mnt/us/usbnet/bin/fbink"
EVEMU="/mnt/us/usbnet/bin/evemu-event"
FONT_B="/usr/java/lib/fonts/Helvetica_LT_75_Bold.ttf"
RESTORED=0

trap '' HUP

mkdir -p "$BASE" /mnt/us/books

if [ -f "$LOCK" ]; then
  OLD_PID=$(cat "$LOCK" 2>/dev/null)
  if [ -n "$OLD_PID" ] && kill -0 "$OLD_PID" 2>/dev/null; then
    echo "Modern OS is already running (PID $OLD_PID)." >> "$LOG"
    exit 1
  fi
fi
echo $$ > "$LOCK"

restore_kindle() {
  [ "$RESTORED" -eq 1 ] && return
  RESTORED=1
  rm -f "$LOCK"
  killall fbink evtest dd 2>/dev/null || true
  lipc-set-prop com.lab126.powerd preventScreenSaver 0 >/dev/null 2>&1 || true

  if pidof cvm >/dev/null 2>&1; then
    killall -CONT cvm 2>/dev/null || true
    # Wait briefly for cvm to resume, then send KEY_HOME (102) to force a clean UI repaint
    sleep 1
    if [ -x "$EVEMU" ]; then
      "$EVEMU" --sync /dev/input/event0 --type 1 --code 102 --value 1 2>/dev/null || true
      "$EVEMU" --sync /dev/input/event0 --type 1 --code 102 --value 0 2>/dev/null || true
    fi
  else
    $FBINK -q -k -B WHITE -b 2>/dev/null || true
    $FBINK -q -t regular=$FONT_B,px=24,top=360,left=120 "Restarting Kindle OS..." 2>/dev/null || true
    /etc/init.d/framework restart >/dev/null 2>&1
  fi
}
trap 'restore_kindle; exit 130' INT TERM

echo "=== $(date) START Modern OS ===" >> "$LOG"
lipc-set-prop com.lab126.powerd preventScreenSaver 1 >/dev/null 2>&1 || true
killall -STOP cvm 2>/dev/null || true

sh "$BASE/os.sh" 2>> "$LOG"
RC=$?
echo "=== $(date) EXIT rc=$RC ===" >> "$LOG"

restore_kindle
exit $RC
