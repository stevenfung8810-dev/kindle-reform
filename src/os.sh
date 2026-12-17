#!/bin/sh
# Kindle 3 Modern OS Shell (v0.6 — Hybrid Companion Shell)
# Modern OS handles dashboard, library browsing, TTS, and smart plugins.
# Actual book reading hands off cleanly to Stock Kindle OS (cvm).
# Strictly lives under /mnt/us/modern_os/ — never touches /

FBINK="/mnt/us/usbnet/bin/fbink"
FONT_B="/usr/java/lib/fonts/Helvetica_LT_75_Bold.ttf"
FONT_R="/usr/java/lib/fonts/Helvetica_LT_65_Medium.ttf"
FONT_S="/usr/java/lib/fonts/Caecilia_LT_65_Medium.ttf"
FONT_CJK="/usr/java/lib/fonts/MHeiM-Big5HKSCS_E.ttf"

DOCS_DIR="/mnt/us/documents"
STATE_DIR="/mnt/us/modern_os/state"
HANDOFF_FILE="/tmp/modern_os_handoff.txt"
DEV_KEYS="/dev/input/event0"
DEV_5WAY="/dev/input/event1"
FIFO="/tmp/modern_os_keys.fifo"
BOOK_LIST="/tmp/modern_os_books.list"

SCREEN="home"
HOME_IDX=0
LIB_IDX=0
LIB_PAGE=1
LIB_TOTAL=0
LIB_PER_PAGE=8
TTS_STATUS="Ready (Voice: Tom)"

P0=""
P1=""

cleanup() {
  [ -n "$P0" ] && kill "$P0" 2>/dev/null || true
  [ -n "$P1" ] && kill "$P1" 2>/dev/null || true
  killall dd 2>/dev/null || true
  rm -f "$FIFO" "$BOOK_LIST"
}
trap 'cleanup; exit 0' INT TERM

draw_header() {
  TITLE="$1"
  [ -z "$TITLE" ] && TITLE="MODERN OS  v0.6.1"
  BAT=$(gasgauge-info -s 2>/dev/null || echo "--%")
  TIME=$(date +%H:%M)
  IP=$(ifconfig wlan0 2>/dev/null | awk '/inet addr:/{sub(/addr:/,"",$2); print $2}')
  [ -z "$IP" ] && IP="Offline"

  $FBINK -q -k -B WHITE -b </dev/null
  $FBINK -q -k top=0,left=0,width=600,height=48 -B BLACK -b </dev/null
  $FBINK -q -b -h -t regular=$FONT_B,px=18,top=13,left=20 -- "$TITLE" </dev/null
  $FBINK -q -b -h -t regular=$FONT_R,px=16,top=15,left=295 -- "$IP  |  $TIME  |  BAT $BAT" </dev/null
}

draw_home_card() {
  IDX="$1"
  Y="$2"
  TITLE="$3"
  SUB="$4"
  if [ "$HOME_IDX" -eq "$IDX" ]; then
    $FBINK -q -k top=$Y,left=36,width=528,height=92 -B BLACK -b </dev/null
    $FBINK -q -b -h -t regular=$FONT_B,px=23,top=$((Y + 17)),left=56 -- ">  $TITLE" </dev/null
    $FBINK -q -b -h -t regular=$FONT_R,px=16,top=$((Y + 53)),left=56 -- "$SUB" </dev/null
  else
    $FBINK -q -k top=$Y,left=36,width=528,height=92 -B GRAYE -b </dev/null
    $FBINK -q -k top=$Y,left=36,width=8,height=92 -B GRAY8 -b </dev/null
    $FBINK -q -b -C BLACK -B GRAYE -t regular=$FONT_B,px=23,top=$((Y + 17)),left=60 -- "$TITLE" </dev/null
    $FBINK -q -b -C GRAY4 -B GRAYE -t regular=$FONT_R,px=16,top=$((Y + 53)),left=60 -- "$SUB" </dev/null
  fi
}

draw_home() {
  FULL_FLASH="$1"
  SCREEN="home"
  rm -f "$HANDOFF_FILE"
  draw_header "MODERN OS  v0.6.1"
  $FBINK -q -b -t regular=$FONT_B,px=36,top=76,left=36 -- "Welcome, Steven." </dev/null
  $FBINK -q -b -C GRAY5 -t regular=$FONT_S,px=18,top=126,left=36 -- "Hybrid Shell  |  Kindle OS Reader + Smart Plugins" </dev/null
  $FBINK -q -k top=164,left=36,width=528,height=2 -B GRAY8 -b </dev/null

  draw_home_card 0 190 "[L]  My Books (Kindle OS)" "Pick a book & hand off to stock Kindle reader"
  draw_home_card 1 302 "[T]  Voice Speaker (TTS)" "Built-in speech test (Voice: Tom) & audio status"
  draw_home_card 2 414 "[S]  System Monitor" "RAM, Storage, Battery, Root RO & TTS telemetry"
  draw_home_card 3 526 "[Q]  Return to Kindle OS" "Instant (<1s) resume to your exact reading page"

  $FBINK -q -k top=740,left=0,width=600,height=60 -B GRAYD -b </dev/null
  $FBINK -q -b -C BLACK -B GRAYD -t regular=$FONT_R,px=15,top=760,left=28 -- "5-Way: Move/Open  [L] Books  [T] TTS  [S] Sys  [Q] Quit" </dev/null
  if [ "$FULL_FLASH" = "1" ]; then
    $FBINK -q -f -s </dev/null
  else
    $FBINK -q -s </dev/null
  fi
}

scan_books() {
  rm -f "$BOOK_LIST"
  touch "$BOOK_LIST"
  for f in "$DOCS_DIR"/* "$DOCS_DIR"/*/*; do
    [ -f "$f" ] || continue
    case "$f" in
      *.prc|*.PRC|*.mobi|*.MOBI|*.azw|*.AZW|*.azw3|*.AZW3|*.txt|*.TXT)
        echo "$f" >> "$BOOK_LIST"
        ;;
    esac
  done
  LIB_TOTAL=$(wc -l < "$BOOK_LIST" | awk '{print $1}')
  [ -z "$LIB_TOTAL" ] && LIB_TOTAL=0
}

draw_library() {
  SCREEN="library"
  scan_books
  draw_header "KINDLE LIBRARY"

  MAX_PAGES=$(( (LIB_TOTAL + LIB_PER_PAGE - 1) / LIB_PER_PAGE ))
  [ "$MAX_PAGES" -lt 1 ] && MAX_PAGES=1
  [ "$LIB_PAGE" -gt "$MAX_PAGES" ] && LIB_PAGE=$MAX_PAGES
  [ "$LIB_PAGE" -lt 1 ] && LIB_PAGE=1

  $FBINK -q -b -t regular=$FONT_B,px=26,top=70,left=36 -- "Kindle OS Books  ($LIB_TOTAL)" </dev/null
  $FBINK -q -b -C GRAY5 -t regular=$FONT_R,px=16,top=80,left=430 -- "Page $LIB_PAGE / $MAX_PAGES" </dev/null
  $FBINK -q -k top=112,left=36,width=528,height=2 -B BLACK -b </dev/null

  if [ "$LIB_TOTAL" -eq 0 ]; then
    $FBINK -q -b -C GRAY4 -t regular=$FONT_S,px=20,top=185,left=40 -- "No Kindle books found in /mnt/us/documents/" </dev/null
  else
    START_LINE=$(( (LIB_PAGE - 1) * LIB_PER_PAGE + 1 ))
    END_LINE=$(( START_LINE + LIB_PER_PAGE - 1 ))
    PAGE_COUNT=$(( LIB_TOTAL - START_LINE + 1 ))
    [ "$PAGE_COUNT" -gt "$LIB_PER_PAGE" ] && PAGE_COUNT=$LIB_PER_PAGE
    [ "$LIB_IDX" -ge "$PAGE_COUNT" ] && LIB_IDX=$((PAGE_COUNT - 1))
    [ "$LIB_IDX" -lt 0 ] && LIB_IDX=0

    Y=132
    ROW=0
    sed -n "${START_LINE},${END_LINE}p" "$BOOK_LIST" | while IFS= read -r FPATH; do
      NAME=$(basename "$FPATH")
      DISPLAY=$(echo "$NAME" | sed 's/-asin_.*//; s/\.[a-zA-Z0-9]*$//')
      [ -z "$DISPLAY" ] && DISPLAY="$NAME"
      NUM=$((START_LINE + ROW))
      if [ "$ROW" -eq "$LIB_IDX" ]; then
        $FBINK -q -k top=$Y,left=36,width=528,height=64 -B BLACK -b </dev/null
        $FBINK -q -b -h -t regular=$FONT_CJK,px=18,top=$((Y + 20)),left=52,right=46 -- "> $NUM. $DISPLAY" </dev/null
      else
        $FBINK -q -k top=$Y,left=36,width=528,height=64 -B GRAYE -b </dev/null
        $FBINK -q -b -C BLACK -B GRAYE -t regular=$FONT_CJK,px=18,top=$((Y + 20)),left=52,right=46 -- "$NUM. $DISPLAY" </dev/null
      fi
      Y=$((Y + 72))
      ROW=$((ROW + 1))
    done
  fi

  $FBINK -q -k top=740,left=0,width=600,height=60 -B GRAYD -b </dev/null
  $FBINK -q -b -C BLACK -B GRAYD -t regular=$FONT_R,px=15,top=760,left=24 -- "Center: Open in Kindle OS   Back: Home   [Q] Resume" </dev/null
  $FBINK -q -s </dev/null
}

handoff_selected_book() {
  [ "$LIB_TOTAL" -eq 0 ] && return
  LINE_NO=$(( (LIB_PAGE - 1) * LIB_PER_PAGE + LIB_IDX + 1 ))
  BOOK_FILE=$(sed -n "${LINE_NO}p" "$BOOK_LIST")
  [ -f "$BOOK_FILE" ] || return
  NAME=$(basename "$BOOK_FILE")
  SEARCH_TERM=$(echo "$NAME" | sed 's/-asin_.*//; s/\.[a-zA-Z0-9]*$//; s/_/ /g')

  echo "$SEARCH_TERM" > "$HANDOFF_FILE"

  $FBINK -q -k -B WHITE -b </dev/null
  $FBINK -q -b -t regular=$FONT_B,px=24,top=310,left=48 -- "Handing off to Kindle OS..." </dev/null
  $FBINK -q -b -C GRAY4 -t regular=$FONT_CJK,px=20,top=360,left=48,right=48 -- "$SEARCH_TERM" </dev/null
  $FBINK -q -s </dev/null
  sleep 1
  cleanup
  exit 0
}

speak_snippet() {
  MSG="$1"
  TTS_STATUS="Sending to Kindle TTS..."
  draw_tts
  RESULT=$(printf '{ text = "%s" }\n' "$MSG" | lipc-hash-prop com.lab126.ttsd playSnippetNow 2>&1)
  RC=$?
  if [ "$RC" -eq 0 ]; then
    TTS_STATUS="Spoken via ttsd (Voice: Tom)"
  else
    VOICE=$(lipc-get-prop com.lab126.tts TtsSVoice 2>/dev/null || echo "Unknown")
    TTS_STATUS="TTS rc=$RC (Voice: $VOICE)"
    echo "TTS_DEBUG: $RESULT" >> /mnt/us/modern_os/crash.log
  fi
  draw_tts
}

draw_tts() {
  SCREEN="tts"
  VOICE=$(lipc-get-prop com.lab126.tts TtsSVoice 2>/dev/null || echo "Unknown")
  SPEED=$(lipc-get-prop com.lab126.tts TtsISpeed 2>/dev/null || echo "--")
  draw_header "VOICE SPEAKER (TTS)"

  $FBINK -q -b -t regular=$FONT_B,px=30,top=76,left=36 -- "Built-in Kindle TTS" </dev/null
  $FBINK -q -k top=120,left=36,width=528,height=2 -B BLACK -b </dev/null

  $FBINK -q -k top=152,left=36,width=528,height=230 -B GRAYE -b </dev/null
  $FBINK -q -b -C BLACK -B GRAYE -t regular=$FONT_B,px=20,top=178,left=56 -- "Voice:   $VOICE" </dev/null
  $FBINK -q -b -C BLACK -B GRAYE -t regular=$FONT_R,px=18,top=222,left=56 -- "Speed:   $SPEED" </dev/null
  $FBINK -q -b -C BLACK -B GRAYE -t regular=$FONT_R,px=18,top=266,left=56 -- "Status:  $TTS_STATUS" </dev/null
  $FBINK -q -b -C GRAY4 -B GRAYE -t regular=$FONT_R,px=15,top=318,left=56 -- "Tip: Plug in headphones or turn up volume" </dev/null

  $FBINK -q -k top=414,left=36,width=528,height=88 -B BLACK -b </dev/null
  $FBINK -q -b -h -t regular=$FONT_B,px=22,top=432,left=58 -- ">  [Center / P]  Speak Test Greeting" </dev/null
  $FBINK -q -b -h -t regular=$FONT_R,px=15,top=466,left=58 -- "Hello Steven, welcome to Modern OS." </dev/null

  $FBINK -q -k top=520,left=36,width=528,height=78 -B GRAYE -b </dev/null
  $FBINK -q -b -C BLACK -B GRAYE -t regular=$FONT_R,px=17,top=546,left=58 -- "In stock Kindle books: press Shift + Sym for TTS" </dev/null

  $FBINK -q -k top=740,left=0,width=600,height=60 -B GRAYD -b </dev/null
  $FBINK -q -b -C BLACK -B GRAYD -t regular=$FONT_R,px=16,top=760,left=36 -- "Center/[P] Speak   Back/[H] Home   [Q] Quit" </dev/null
  $FBINK -q -s </dev/null
}

draw_system() {
  SCREEN="system"
  draw_header "SYSTEM MONITOR"
  MEM_FREE=$(free -m | awk '/-\/\+ buffers/{print $4}')
  MEM_USED=$(free -m | awk '/-\/\+ buffers/{print $3}')
  MEM_TOT=$(free -m | awk '/Mem:/{print $2}')
  DISK_US=$(df -h /mnt/us | awk 'NR==2{print $4 " free / " $2}')
  DISK_RT=$(df -h / | awk 'NR==2{print $(NF-2) " free / " $(NF-4)}')
  LOAD=$(awk '{print $1, $2, $3}' /proc/loadavg)
  UP=$(uptime | sed 's/.*up *//; s/,.*//')
  ROOT_MODE=$(awk '$2=="/"{print $4}' /proc/mounts | cut -d, -f1)
  VOICE=$(lipc-get-prop com.lab126.tts TtsSVoice 2>/dev/null || echo "--")
  CLIP="None yet"
  [ -f "$DOCS_DIR/My Clippings.txt" ] && CLIP="Present (ready for Obsidian)"

  $FBINK -q -b -t regular=$FONT_B,px=30,top=74,left=36 -- "System Monitor" </dev/null
  $FBINK -q -k top=118,left=36,width=528,height=2 -B BLACK -b </dev/null

  $FBINK -q -k top=144,left=36,width=528,height=430 -B GRAYE -b </dev/null
  $FBINK -q -b -C BLACK -B GRAYE -t regular=$FONT_B,px=20,top=166,left=56 -- "RAM Available:   ${MEM_FREE} MB free  (${MEM_USED} / ${MEM_TOT} MB)" </dev/null
  $FBINK -q -b -C BLACK -B GRAYE -t regular=$FONT_R,px=18,top=214,left=56 -- "User Storage:    $DISK_US" </dev/null
  $FBINK -q -b -C BLACK -B GRAYE -t regular=$FONT_R,px=18,top=256,left=56 -- "Root Partition:  $DISK_RT  (mode: $ROOT_MODE)" </dev/null
  $FBINK -q -b -C BLACK -B GRAYE -t regular=$FONT_R,px=18,top=298,left=56 -- "CPU Load Avg:    $LOAD" </dev/null
  $FBINK -q -b -C BLACK -B GRAYE -t regular=$FONT_R,px=18,top=340,left=56 -- "Uptime:          $UP" </dev/null
  $FBINK -q -b -C BLACK -B GRAYE -t regular=$FONT_R,px=18,top=382,left=56 -- "Mode:            Hybrid (cvm Suspend/Resume)" </dev/null
  $FBINK -q -b -C BLACK -B GRAYE -t regular=$FONT_R,px=18,top=424,left=56 -- "TTS Voice:       $VOICE (com.lab126.ttsd)" </dev/null
  $FBINK -q -b -C BLACK -B GRAYE -t regular=$FONT_R,px=18,top=466,left=56 -- "Clippings:       $CLIP" </dev/null
  $FBINK -q -b -C BLACK -B GRAYE -t regular=$FONT_R,px=18,top=508,left=56 -- "Active Inputs:   event0 (keys) + event1 (5-way)" </dev/null

  $FBINK -q -k top=740,left=0,width=600,height=60 -B GRAYD -b </dev/null
  $FBINK -q -b -C BLACK -B GRAYD -t regular=$FONT_R,px=16,top=760,left=36 -- "Back/[H] Home   Center/[S] Refresh   [Q] Quit" </dev/null
  $FBINK -q -s </dev/null
}

watch_device() {
  DEV="$1"
  exec 4< "$DEV"
  while true; do
    EV=$(dd <&4 bs=16 count=1 2>/dev/null | hexdump -v -d)
    [ -z "$EV" ] && break
    set -- $EV
    if [ "$6" = "00001" ] && [ "$8" = "00001" ]; then
      case "$7" in
        00103) echo "UP" ;;
        00108) echo "DOWN" ;;
        00105) echo "LEFT" ;;
        00106) echo "RIGHT" ;;
        00194|00028) echo "SELECT" ;;
        00104|00191) echo "NEXT" ;;
        00109|00193) echo "PREV" ;;
        00158) echo "BACK" ;;
        00102) echo "HOME" ;;
        00139) echo "REFRESH" ;;
        00020) echo "KEY_T" ;;
        00025) echo "KEY_P" ;;
        00038) echo "KEY_L" ;;
        00031) echo "KEY_S" ;;
        00035) echo "KEY_H" ;;
        00019) echo "KEY_R" ;;
        00016) echo "KEY_Q" ;;
      esac
    fi
  done
  exec 4<&-
}

mkdir -p "$STATE_DIR"
rm -f "$FIFO" "$HANDOFF_FILE"
mkfifo "$FIFO"

draw_home 1
echo "Modern OS v0.6 (Hybrid) ready! Listening on event0 + event1..."

watch_device "$DEV_KEYS" > "$FIFO" &
P0=$!
watch_device "$DEV_5WAY" > "$FIFO" &
P1=$!

exec 3< "$FIFO"
while read -r KEY <&3; do
  if [ "$KEY" = "KEY_Q" ]; then
    break
  fi
  if [ "$KEY" = "HOME" ] || [ "$KEY" = "KEY_H" ]; then
    draw_home 0
    continue
  fi

  case "$SCREEN" in
    home)
      case "$KEY" in
        UP|PREV)
          HOME_IDX=$(( (HOME_IDX + 3) % 4 ))
          draw_home 0
          ;;
        DOWN|NEXT)
          HOME_IDX=$(( (HOME_IDX + 1) % 4 ))
          draw_home 0
          ;;
        SELECT)
          case "$HOME_IDX" in
            0) LIB_IDX=0; LIB_PAGE=1; draw_library ;;
            1) draw_tts ;;
            2) draw_system ;;
            3) break ;;
          esac
          ;;
        KEY_L) LIB_IDX=0; LIB_PAGE=1; draw_library ;;
        KEY_T) draw_tts ;;
        KEY_S) draw_system ;;
        KEY_R|REFRESH) draw_home 1 ;;
      esac
      ;;
    library)
      case "$KEY" in
        UP)
          if [ "$LIB_TOTAL" -gt 0 ]; then
            if [ "$LIB_IDX" -gt 0 ]; then
              LIB_IDX=$((LIB_IDX - 1))
            elif [ "$LIB_PAGE" -gt 1 ]; then
              LIB_PAGE=$((LIB_PAGE - 1))
              LIB_IDX=$((LIB_PER_PAGE - 1))
            fi
            draw_library
          fi
          ;;
        DOWN)
          if [ "$LIB_TOTAL" -gt 0 ]; then
            CUR_ABS=$(( (LIB_PAGE - 1) * LIB_PER_PAGE + LIB_IDX + 1 ))
            if [ "$CUR_ABS" -lt "$LIB_TOTAL" ]; then
              if [ "$LIB_IDX" -lt $((LIB_PER_PAGE - 1)) ]; then
                LIB_IDX=$((LIB_IDX + 1))
              else
                LIB_PAGE=$((LIB_PAGE + 1))
                LIB_IDX=0
              fi
              draw_library
            fi
          fi
          ;;
        NEXT|RIGHT)
          MAX_P=$(( (LIB_TOTAL + LIB_PER_PAGE - 1) / LIB_PER_PAGE ))
          if [ "$LIB_PAGE" -lt "$MAX_P" ]; then
            LIB_PAGE=$((LIB_PAGE + 1))
            LIB_IDX=0
            draw_library
          fi
          ;;
        PREV|LEFT)
          if [ "$LIB_PAGE" -gt 1 ]; then
            LIB_PAGE=$((LIB_PAGE - 1))
            LIB_IDX=0
            draw_library
          fi
          ;;
        SELECT)
          handoff_selected_book
          ;;
        BACK)
          draw_home 0
          ;;
        KEY_R|REFRESH)
          draw_library
          ;;
      esac
      ;;
    tts)
      case "$KEY" in
        SELECT|KEY_P)
          speak_snippet "Hello Steven, welcome to Modern OS on Kindle three."
          ;;
        BACK)
          draw_home 0
          ;;
        KEY_R|REFRESH)
          draw_tts
          ;;
      esac
      ;;
    system)
      case "$KEY" in
        SELECT|KEY_S|KEY_R|REFRESH) draw_system ;;
        BACK) draw_home 0 ;;
      esac
      ;;
  esac
done
exec 3<&-
cleanup
exit 0
