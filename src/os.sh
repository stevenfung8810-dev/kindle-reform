#!/bin/sh
# Kindle 3 Modern Dashboard Viewer (v1.0)
# Displays /mnt/us/modern_os/dashboard.png full-screen with FBInk.
# Zero TTS, zero complex menu control: press Volume / Q / Back / Home to return to book.

FBINK="/mnt/us/usbnet/bin/fbink"
IMG="/mnt/us/modern_os/dashboard.png"
FONT_B="/usr/java/lib/fonts/Helvetica_LT_75_Bold.ttf"
DEV_KEYS="/dev/input/event0"
DEV_VOL="/dev/input/event2"
FIFO="/tmp/modern_os_keys.fifo"

P0=""
P2=""

cleanup() {
  [ -n "$P0" ] && kill "$P0" 2>/dev/null || true
  [ -n "$P2" ] && kill "$P2" 2>/dev/null || true
  killall dd 2>/dev/null || true
  rm -f "$FIFO"
}
trap 'cleanup; exit 0' INT TERM

draw_dashboard() {
  if [ -f "$IMG" ]; then
    $FBINK -q -c -f -g "file=$IMG" </dev/null
  else
    $FBINK -q -c -f -B WHITE </dev/null
    $FBINK -q -t regular=$FONT_B,px=24,top=320,left=60 -- "Dashboard image not found." </dev/null
    $FBINK -q -t regular=$FONT_B,px=18,top=370,left=60 -- "Run build-dashboard.py on PC." </dev/null
  fi
}

watch_keys() {
  DEV="$1"
  exec 4< "$DEV"
  while true; do
    EV=$(dd <&4 bs=16 count=1 2>/dev/null | hexdump -v -d)
    [ -z "$EV" ] && break
    set -- $EV
    if [ "$6" = "00001" ] && [ "$8" = "00001" ]; then
      case "$7" in
        00016|00158|00102|00114|00115) echo "EXIT" ;; # Q, Back, Home, Vol-, Vol+
        00019|00139) echo "REFRESH" ;;                # R, Menu
      esac
    fi
  done
  exec 4<&-
}

rm -f "$FIFO"
mkfifo "$FIFO"
draw_dashboard

# Small debounce so the Volume button press that opened Dashboard doesn't immediately close it
sleep 1

watch_keys "$DEV_KEYS" > "$FIFO" &
P0=$!
watch_keys "$DEV_VOL" > "$FIFO" &
P2=$!

exec 3< "$FIFO"
while read -r ACT <&3; do
  case "$ACT" in
    EXIT) break ;;
    REFRESH) draw_dashboard ;;
  esac
done
exec 3<&-
cleanup
exit 0
