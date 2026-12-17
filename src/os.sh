#!/bin/sh
# Kindle 3 Interactive Modern Dashboard Viewer (v1.3)
# - Page 1 (dashboard.png): Weather, Book, 4 Indices, HK News [A-D], World News [E-H]
# - Page 2 (page2.png): FX/Gold/BTC, HK/US Watchlist, HKO 4-Day Forecast
# - Keys A-H: Open full article reader page (article_a.png .. article_h.png)
# - Bezel < / > (or 5-way Left/Right): Flip Page 1 <-> Page 2, or Prev/Next article
# - Back: Return from article / Page 2 to Page 1 (or exit if already on Page 1)
# - Volume / Q / Home: Exit immediately back to exact previous Kindle screen
# - R / Menu: Force cloud refresh from GitHub Actions (dashboard-data branch)

FBINK="/mnt/us/usbnet/bin/fbink"
CURL="/mnt/us/usbnet/bin/curl"
BASE_DIR="/mnt/us/modern_os"
TMP_TAR="/tmp/modern_os_bundle.tar"
GH_HOST="raw.githubusercontent.com"
GH_REPO="stevenfung8810-dev/kindle-reform"
GH_BRANCH="dashboard-data"
BUNDLE_URL="https://${GH_HOST}/${GH_REPO}/${GH_BRANCH}/dashboard_bundle.tar"
FONT_B="/usr/java/lib/fonts/Helvetica_LT_75_Bold.ttf"
DEV_KEYS="/dev/input/event0"
DEV_DPAD="/dev/input/event1"
DEV_VOL="/dev/input/event2"
FIFO="/tmp/modern_os_keys.fifo"

P0=""
P1=""
P2=""
PF=""
VIEW="p1"

cleanup() {
  [ -n "$P0" ] && kill "$P0" 2>/dev/null || true
  [ -n "$P1" ] && kill "$P1" 2>/dev/null || true
  [ -n "$P2" ] && kill "$P2" 2>/dev/null || true
  [ -n "$PF" ] && kill "$PF" 2>/dev/null || true
  killall dd 2>/dev/null || true
  rm -f "$FIFO" "$TMP_TAR"
}
trap 'cleanup; exit 0' INT TERM

view_to_file() {
  case "$1" in
    p1) echo "$BASE_DIR/dashboard.png" ;;
    p2) echo "$BASE_DIR/page2.png" ;;
    a|b|c|d|e|f|g|h) echo "$BASE_DIR/article_${1}.png" ;;
    *) echo "$BASE_DIR/dashboard.png" ;;
  esac
}

draw_view() {
  IMG=$(view_to_file "$VIEW")
  if [ -f "$IMG" ]; then
    $FBINK -q -c -f -g "file=$IMG" </dev/null
    # Stamp live Kindle battery % on Page 1 & Page 2 header
    if [ "$VIEW" = "p1" ] || [ "$VIEW" = "p2" ]; then
      BAT=$(gasgauge-info -s 2>/dev/null | tr -d '\r\n')
      if [ -n "$BAT" ]; then
        $FBINK -q -t regular=$FONT_B,px=15,top=15,left=536 -B WHITE -F BLACK -- " $BAT " </dev/null
      fi
    fi
  else
    $FBINK -q -c -f -B WHITE </dev/null
    $FBINK -q -t regular=$FONT_B,px=22,top=320,left=60 -- "Page not found: $VIEW" </dev/null
    $FBINK -q -t regular=$FONT_B,px=16,top=370,left=60 -- "Press R to fetch or Back to return." </dev/null
  fi
}

fetch_cloud_bundle() {
  [ ! -x "$CURL" ] && return 1
  rm -f "$TMP_TAR"
  if "$CURL" -fsSLk --connect-timeout 5 --max-time 15 -o "$TMP_TAR" "$BUNDLE_URL" 2>/dev/null; then
    SZ=$(wc -c < "$TMP_TAR" 2>/dev/null || echo 0)
    if [ "$SZ" -gt 20000 ]; then
      if tar -xf "$TMP_TAR" -C "$BASE_DIR" 2>/dev/null; then
        rm -f "$TMP_TAR"
        return 0
      fi
    fi
  fi
  rm -f "$TMP_TAR"
  return 1
}

next_article() {
  case "$1" in
    a) echo "b" ;; b) echo "c" ;; c) echo "d" ;; d) echo "e" ;;
    e) echo "f" ;; f) echo "g" ;; g) echo "h" ;; h) echo "a" ;;
    *) echo "p1" ;;
  esac
}

prev_article() {
  case "$1" in
    a) echo "h" ;; b) echo "a" ;; c) echo "b" ;; d) echo "c" ;;
    e) echo "d" ;; f) echo "e" ;; g) echo "f" ;; h) echo "g" ;;
    *) echo "p1" ;;
  esac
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
        00016|00102|00114|00115) echo "EXIT" ;; # Q, Home, Vol-, Vol+
        00158) echo "BACK" ;;                   # Back
        00019|00139) echo "REFRESH" ;;          # R, Menu
        00104|00191|00105) echo "PREV" ;;       # PageUp, Left-Prev, D-pad Left
        00109|00193|00106) echo "NEXT" ;;       # PageDown, Left-Next, D-pad Right
        00030) echo "ART_a" ;;                  # A
        00048) echo "ART_b" ;;                  # B
        00046) echo "ART_c" ;;                  # C
        00032) echo "ART_d" ;;                  # D
        00018) echo "ART_e" ;;                  # E
        00033) echo "ART_f" ;;                  # F
        00034) echo "ART_g" ;;                  # G
        00035) echo "ART_h" ;;                  # H
        00037) echo "TOGGLE_KUAL" ;;            # K: Hide/Show KUAL on bookshelf
      esac
    fi
  done
  exec 4<&-
}

toggle_kual() {
  mkdir -p "$BASE_DIR/hidden"
  KUAL_DOC="/mnt/us/documents/KUAL-KDK-1.0.azw2"
  KUAL_HID="$BASE_DIR/hidden/KUAL-KDK-1.0.azw2"
  if [ -f "$KUAL_DOC" ]; then
    mv -f "$KUAL_DOC" "$KUAL_HID"
    $FBINK -q -t regular=$FONT_B,px=15,top=768,left=20 -B BLACK -F WHITE -- " KUAL HIDDEN from Bookshelf (press K to restore) " </dev/null
  elif [ -f "$KUAL_HID" ]; then
    mv -f "$KUAL_HID" "$KUAL_DOC"
    $FBINK -q -t regular=$FONT_B,px=15,top=768,left=20 -B BLACK -F WHITE -- " KUAL RESTORED to Bookshelf (press K to hide) " </dev/null
  else
    $FBINK -q -t regular=$FONT_B,px=15,top=768,left=20 -B BLACK -F WHITE -- " KUAL file not found " </dev/null
  fi
}

rm -f "$FIFO"
mkfifo "$FIFO"
draw_view

# Background cloud bundle check on open so UI stays instant
(
  if fetch_cloud_bundle; then
    echo "REDRAW" > "$FIFO"
  fi
) &
PF=$!

# Small debounce so the Volume button press that opened Dashboard doesn't immediately close it
sleep 1

watch_keys "$DEV_KEYS" > "$FIFO" &
P0=$!
watch_keys "$DEV_DPAD" > "$FIFO" &
P1=$!
watch_keys "$DEV_VOL" > "$FIFO" &
P2=$!

exec 3< "$FIFO"
while read -r ACT <&3; do
  case "$ACT" in
    EXIT) break ;;
    REDRAW) draw_view ;;
    REFRESH)
      fetch_cloud_bundle || true
      draw_view
      ;;
    BACK)
      if [ "$VIEW" = "p1" ]; then
        break
      else
        VIEW="p1"
        draw_view
      fi
      ;;
    NEXT)
      case "$VIEW" in
        p1) VIEW="p2" ;;
        p2) VIEW="p1" ;;
        *)  VIEW=$(next_article "$VIEW") ;;
      esac
      draw_view
      ;;
    PREV)
      case "$VIEW" in
        p1) VIEW="p2" ;;
        p2) VIEW="p1" ;;
        *)  VIEW=$(prev_article "$VIEW") ;;
      esac
      draw_view
      ;;
    ART_*)
      VIEW="${ACT#ART_}"
      draw_view
      ;;
    TOGGLE_KUAL)
      toggle_kual
      ;;
  esac
done
exec 3<&-
cleanup
exit 0
