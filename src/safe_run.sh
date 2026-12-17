#!/bin/sh
# Watchdog wrapper for Kindle 3 Modern OS (v0.6 Hybrid Edition)
# Uses SIGSTOP/SIGCONT on cvm for instant (<1s) return to Kindle OS.
# If /tmp/modern_os_handoff.txt exists, opens Kindle Home and searches the title.

BASE="/mnt/us/modern_os"
LOG="$BASE/crash.log"
LOCK="/tmp/modern_os.pid"
HANDOFF="/tmp/modern_os_handoff.txt"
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

key_tap() {
  CODE="$1"
  "$EVEMU" --sync /dev/input/event0 --type 1 --code "$CODE" --value 1 2>/dev/null || true
  "$EVEMU" --sync /dev/input/event0 --type 1 --code "$CODE" --value 0 2>/dev/null || true
}

type_ascii_search() {
  TEXT="$1"
  CLEAN=$(echo "$TEXT" | tr 'A-Z' 'a-z' | cut -c1-14)
  echo "$CLEAN" | awk '
    BEGIN {
      m["a"]=30; m["b"]=48; m["c"]=46; m["d"]=32; m["e"]=18;
      m["f"]=33; m["g"]=34; m["h"]=35; m["i"]=23; m["j"]=36;
      m["k"]=37; m["l"]=38; m["m"]=50; m["n"]=49; m["o"]=24;
      m["p"]=25; m["q"]=16; m["r"]=19; m["s"]=31; m["t"]=20;
      m["u"]=22; m["v"]=47; m["w"]=17; m["x"]=45; m["y"]=21;
      m["z"]=44; m[" "]=57;
    }
    {
      for (i = 1; i <= length($0); i++) {
        c = substr($0, i, 1)
        if (c in m) print m[c]
      }
    }
  ' | while read -r KC; do
    key_tap "$KC"
  done
}

restore_kindle() {
  [ "$RESTORED" -eq 1 ] && return
  RESTORED=1
  rm -f "$LOCK"
  killall fbink evtest dd 2>/dev/null || true
  lipc-set-prop com.lab126.powerd preventScreenSaver 0 >/dev/null 2>&1 || true

  if pidof cvm >/dev/null 2>&1; then
    killall -CONT cvm 2>/dev/null || true
    sleep 1
    if [ -f "$HANDOFF" ]; then
      TERM_STR=$(head -n 1 "$HANDOFF" 2>/dev/null)
      rm -f "$HANDOFF"
      key_tap 102 # KEY_HOME
      sleep 1
      FIRST_WORD=$(echo "$TERM_STR" | awk '{print $1}')
      case "$FIRST_WORD" in
        [a-zA-Z][a-zA-Z]*)
          echo "HANDOFF_SEARCH: $FIRST_WORD" >> "$LOG"
          type_ascii_search "$FIRST_WORD"
          key_tap 28 # KEY_ENTER
          ;;
      esac
    else
      key_tap 102 # KEY_HOME to trigger clean repaint
    fi
  else
    $FBINK -q -k -B WHITE -b </dev/null 2>/dev/null || true
    $FBINK -q -t regular=$FONT_B,px=24,top=360,left=120 -- "Restarting Kindle OS..." </dev/null 2>/dev/null || true
    /etc/init.d/framework restart >/dev/null 2>&1
  fi
}
trap 'restore_kindle; exit 130' INT TERM

echo "=== $(date) START Modern OS v0.6 ===" >> "$LOG"
lipc-set-prop com.lab126.powerd preventScreenSaver 1 >/dev/null 2>&1 || true
killall -STOP cvm 2>/dev/null || true

sh "$BASE/os.sh" 2>> "$LOG"
RC=$?
echo "=== $(date) EXIT rc=$RC ===" >> "$LOG"

restore_kindle
exit $RC
