#!/bin/sh
# Watchdog wrapper for Kindle 3 Modern OS
# Guarantees Amazon Framework is always restored cleanly on exit or crash.

BASE="/mnt/us/modern_os"
LOG="$BASE/crash.log"
LOCK="/tmp/modern_os.pid"
FBINK="/mnt/us/usbnet/bin/fbink"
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
  killall evtest 2>/dev/null || true
  $FBINK -q -k -B WHITE -b 2>/dev/null || true
  $FBINK -q -t regular=$FONT_B,px=24,top=360,left=120 "Returning to Kindle OS..." 2>/dev/null || true
  /etc/init.d/framework restart >/dev/null 2>&1
}
trap 'restore_kindle; exit 130' INT TERM

echo "=== $(date) START Modern OS ===" >> "$LOG"
/etc/init.d/framework stop >/dev/null 2>&1
sleep 1

sh "$BASE/os.sh" 2>> "$LOG"
RC=$?
echo "=== $(date) EXIT rc=$RC ===" >> "$LOG"

restore_kindle
exit $RC
