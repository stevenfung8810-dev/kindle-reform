#!/bin/sh
# Kindle 3 Modern Dashboard Viewer (v1.2)
# Displays cached /mnt/us/modern_os/dashboard.png immediately, then auto-fetches
# latest cloud PNG from GitHub Actions (dashboard-data branch) via USBNetwork curl.
# Press Volume / Q / Back / Home to return to book; press R / Menu to force refresh.

FBINK="/mnt/us/usbnet/bin/fbink"
CURL="/mnt/us/usbnet/bin/curl"
IMG="/mnt/us/modern_os/dashboard.png"
TMP_IMG="/tmp/modern_os_cloud.png"
GH_HOST="raw.githubusercontent.com"
GH_REPO="stevenfung8810-dev/kindle-reform"
GH_BRANCH="dashboard-data"
CLOUD_URL="https://${GH_HOST}/${GH_REPO}/${GH_BRANCH}/dashboard.png"
FONT_B="/usr/java/lib/fonts/Helvetica_LT_75_Bold.ttf"
DEV_KEYS="/dev/input/event0"
DEV_VOL="/dev/input/event2"
FIFO="/tmp/modern_os_keys.fifo"

P0=""
P2=""
PF=""

cleanup() {
  [ -n "$P0" ] && kill "$P0" 2>/dev/null || true
  [ -n "$P2" ] && kill "$P2" 2>/dev/null || true
  [ -n "$PF" ] && kill "$PF" 2>/dev/null || true
  killall dd 2>/dev/null || true
  rm -f "$FIFO" "$TMP_IMG"
}
trap 'cleanup; exit 0' INT TERM

draw_dashboard() {
  if [ -f "$IMG" ]; then
    $FBINK -q -c -f -g "file=$IMG" </dev/null
    # Stamp live Kindle battery % in top-right badge area
    BAT=$(gasgauge-info -s 2>/dev/null | tr -d '\r\n')
    if [ -n "$BAT" ]; then
      $FBINK -q -t regular=$FONT_B,px=15,top=15,left=536 -B WHITE -F BLACK -- " $BAT " </dev/null
    fi
  else
    $FBINK -q -c -f -B WHITE </dev/null
    $FBINK -q -t regular=$FONT_B,px=24,top=320,left=60 -- "Dashboard image not found." </dev/null
    $FBINK -q -t regular=$FONT_B,px=18,top=370,left=60 -- "Press R to fetch from GitHub." </dev/null
  fi
}

fetch_cloud_png() {
  [ ! -x "$CURL" ] && return 1
  rm -f "$TMP_IMG"
  if "$CURL" -fsSLk --connect-timeout 5 --max-time 12 -o "$TMP_IMG" "$CLOUD_URL" 2>/dev/null; then
    SZ=$(wc -c < "$TMP_IMG" 2>/dev/null || echo 0)
    if [ "$SZ" -gt 5000 ]; then
      mv -f "$TMP_IMG" "$IMG"
      return 0
    fi
  fi
  rm -f "$TMP_IMG"
  return 1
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

# Background cloud check on open so UI stays instant
(
  if fetch_cloud_png; then
    echo "REDRAW" > "$FIFO"
  fi
) &
PF=$!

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
    REDRAW) draw_dashboard ;;
    REFRESH)
      fetch_cloud_png || true
      draw_dashboard
      ;;
  esac
done
exec 3<&-
cleanup
exit 0
