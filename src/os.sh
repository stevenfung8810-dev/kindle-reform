#!/bin/sh
# Kindle 3 Modern OS Shell (v0.4 — M2: 5-Way Cursor, Page-Turn Keys & TXT/MD Reader)
# Runs inside /mnt/us/modern_os/ via safe_run.sh — never touches /

FBINK="/mnt/us/usbnet/bin/fbink"
FONT_B="/usr/java/lib/fonts/Helvetica_LT_75_Bold.ttf"
FONT_R="/usr/java/lib/fonts/Helvetica_LT_65_Medium.ttf"
FONT_S="/usr/java/lib/fonts/Caecilia_LT_65_Medium.ttf"
BOOKS_DIR="/mnt/us/books"
DEV_KEYS="/dev/input/event0"
DEV_5WAY="/dev/input/event1"
FIFO="/tmp/modern_os_keys.fifo"
BOOK_LIST="/tmp/modern_os_books.list"
PAGE_CACHE="/tmp/modern_os_pages.txt"

SCREEN="home"
HOME_IDX=0
LIB_IDX=0
LIB_PAGE=1
LIB_TOTAL=0
LIB_PER_PAGE=8
BOOK_FILE=""
BOOK_NAME=""
READ_PAGE=1
READ_TOTAL=1
LINES_PER_PAGE=21

P0=""
P1=""

cleanup() {
  [ -n "$P0" ] && kill "$P0" 2>/dev/null || true
  [ -n "$P1" ] && kill "$P1" 2>/dev/null || true
  killall dd 2>/dev/null || true
  rm -f "$FIFO" "$BOOK_LIST" "$PAGE_CACHE"
}
trap 'cleanup; exit 0' INT TERM

draw_header() {
  TITLE="$1"
  [ -z "$TITLE" ] && TITLE="MODERN OS  v0.4.1"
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
    $FBINK -q -k top=$Y,left=36,width=528,height=92 -B BLACK -b
    $FBINK -q -b -h -t regular=$FONT_B,px=24,top=$((Y + 17)),left=58 ">  $TITLE"
    $FBINK -q -b -h -t regular=$FONT_R,px=16,top=$((Y + 53)),left=58 "$SUB"
  else
    $FBINK -q -k top=$Y,left=36,width=528,height=92 -B GRAYE -b
    $FBINK -q -k top=$Y,left=36,width=8,height=92 -B GRAY8 -b
    $FBINK -q -b -C BLACK -B GRAYE -t regular=$FONT_B,px=24,top=$((Y + 17)),left=62 "$TITLE"
    $FBINK -q -b -C GRAY4 -B GRAYE -t regular=$FONT_R,px=16,top=$((Y + 53)),left=62 "$SUB"
  fi
}

draw_home() {
  FULL_FLASH="$1"
  SCREEN="home"
  draw_header "MODERN OS  v0.4.1"
  $FBINK -q -b -t regular=$FONT_B,px=38,top=76,left=36 "Welcome, Steven."
  $FBINK -q -b -C GRAY5 -t regular=$FONT_S,px=19,top=128,left=36 "5-Way Up/Down to select  |  Center/Enter to open"
  $FBINK -q -k top=168,left=36,width=528,height=2 -B GRAY8 -b

  draw_home_card 0 194 "[L]  My Books" "Browse & read .txt / .md in /mnt/us/books/"
  draw_home_card 1 306 "[S]  System Monitor" "RAM, CPU, Storage, Battery & Safety Status"
  draw_home_card 2 418 "[R]  Full E-Ink Refresh" "Clear ghosting with full flash cycle"
  draw_home_card 3 530 "[Q]  Return to Kindle OS" "Instant resume (<1s) with Wi-Fi SSH intact"

  $FBINK -q -k top=740,left=0,width=600,height=60 -B GRAYD -b
  $FBINK -q -b -C BLACK -B GRAYD -t regular=$FONT_R,px=16,top=760,left=30 "5-Way: Move/Open   [L] Books   [S] Sys   [Q] Quit"
  if [ "$FULL_FLASH" = "1" ]; then
    $FBINK -q -f -s
  else
    $FBINK -q -s
  fi
}

scan_books() {
  rm -f "$BOOK_LIST"
  touch "$BOOK_LIST"
  for f in "$BOOKS_DIR"/*; do
    [ -f "$f" ] || continue
    echo "$f" >> "$BOOK_LIST"
  done
  LIB_TOTAL=$(wc -l < "$BOOK_LIST" | awk '{print $1}')
  [ -z "$LIB_TOTAL" ] && LIB_TOTAL=0
}

draw_library() {
  SCREEN="library"
  scan_books
  draw_header "MY BOOKS"

  MAX_PAGES=$(( (LIB_TOTAL + LIB_PER_PAGE - 1) / LIB_PER_PAGE ))
  [ "$MAX_PAGES" -lt 1 ] && MAX_PAGES=1
  [ "$LIB_PAGE" -gt "$MAX_PAGES" ] && LIB_PAGE=$MAX_PAGES
  [ "$LIB_PAGE" -lt 1 ] && LIB_PAGE=1

  $FBINK -q -b -t regular=$FONT_B,px=28,top=72,left=36 "Library  ($LIB_TOTAL files)"
  $FBINK -q -b -C GRAY5 -t regular=$FONT_R,px=16,top=82,left=430 "Page $LIB_PAGE / $MAX_PAGES"
  $FBINK -q -k top=116,left=36,width=528,height=2 -B BLACK -b

  if [ "$LIB_TOTAL" -eq 0 ]; then
    $FBINK -q -b -C GRAY4 -t regular=$FONT_S,px=20,top=185,left=40 "No books yet in /mnt/us/books/"
    $FBINK -q -b -C GRAY6 -t regular=$FONT_R,px=16,top=225,left=40 "Copy .txt or .md files there to read."
  else
    START_LINE=$(( (LIB_PAGE - 1) * LIB_PER_PAGE + 1 ))
    END_LINE=$(( START_LINE + LIB_PER_PAGE - 1 ))
    PAGE_COUNT=$(( LIB_TOTAL - START_LINE + 1 ))
    [ "$PAGE_COUNT" -gt "$LIB_PER_PAGE" ] && PAGE_COUNT=$LIB_PER_PAGE
    [ "$LIB_IDX" -ge "$PAGE_COUNT" ] && LIB_IDX=$((PAGE_COUNT - 1))
    [ "$LIB_IDX" -lt 0 ] && LIB_IDX=0

    Y=136
    ROW=0
    sed -n "${START_LINE},${END_LINE}p" "$BOOK_LIST" | while read -r FPATH; do
      NAME=$(basename "$FPATH")
      NUM=$((START_LINE + ROW))
      if [ "$ROW" -eq "$LIB_IDX" ]; then
        $FBINK -q -k top=$Y,left=36,width=528,height=64 -B BLACK -b </dev/null
        $FBINK -q -b -h -t regular=$FONT_B,px=19,top=$((Y + 20)),left=52,right=46 -- "> $NUM. $NAME" </dev/null
      else
        $FBINK -q -k top=$Y,left=36,width=528,height=64 -B GRAYE -b </dev/null
        $FBINK -q -b -C BLACK -B GRAYE -t regular=$FONT_R,px=19,top=$((Y + 20)),left=52,right=46 -- "$NUM. $NAME" </dev/null
      fi
      Y=$((Y + 72))
      ROW=$((ROW + 1))
    done
  fi

  $FBINK -q -k top=740,left=0,width=600,height=60 -B GRAYD -b
  $FBINK -q -b -C BLACK -B GRAYD -t regular=$FONT_R,px=15,top=760,left=28 "Up/Down: Select   Center: Read   Back: Home   [Q] Quit"
  $FBINK -q -s
}

open_selected_book() {
  [ "$LIB_TOTAL" -eq 0 ] && return
  LINE_NO=$(( (LIB_PAGE - 1) * LIB_PER_PAGE + LIB_IDX + 1 ))
  BOOK_FILE=$(sed -n "${LINE_NO}p" "$BOOK_LIST")
  [ -f "$BOOK_FILE" ] || return
  BOOK_NAME=$(basename "$BOOK_FILE")

  # Word-wrap into clean 48-char lines for Caecilia 21px reading layout
  awk '
    {
      gsub(/\r/, "")
      if ($0 == "") { print ""; next }
      line = ""
      n = split($0, words, /[ \t]+/)
      for (i = 1; i <= n; i++) {
        w = words[i]
        if (w == "") continue
        if (line == "") {
          line = w
        } else if (length(line) + 1 + length(w) <= 48) {
          line = line " " w
        } else {
          print line
          line = w
        }
      }
      if (line != "") print line
    }
  ' "$BOOK_FILE" > "$PAGE_CACHE"

  TOTAL_LINES=$(wc -l < "$PAGE_CACHE" | awk '{print $1}')
  [ -z "$TOTAL_LINES" ] && TOTAL_LINES=1
  READ_TOTAL=$(( (TOTAL_LINES + LINES_PER_PAGE - 1) / LINES_PER_PAGE ))
  [ "$READ_TOTAL" -lt 1 ] && READ_TOTAL=1
  READ_PAGE=1
  draw_reader 1
}

draw_reader() {
  FULL_FLASH="$1"
  SCREEN="reader"
  SHORT_TITLE=$(echo "$BOOK_NAME" | awk '{if (length($0)>22) print substr($0,1,20) ".."; else print $0}')
  draw_header "$SHORT_TITLE"

  START_L=$(( (READ_PAGE - 1) * LINES_PER_PAGE + 1 ))
  END_L=$(( START_L + LINES_PER_PAGE - 1 ))
  PAGE_TEXT=$(sed -n "${START_L},${END_L}p" "$PAGE_CACHE")
  if [ -n "$PAGE_TEXT" ]; then
    $FBINK -q -b -C BLACK -t regular=$FONT_S,px=21,top=74,left=36,right=36,bottom=72 -- "$PAGE_TEXT" </dev/null
  fi

  $FBINK -q -k top=738,left=0,width=600,height=2 -B GRAY8 -b </dev/null
  $FBINK -q -k top=740,left=0,width=600,height=60 -B GRAYE -b </dev/null
  $FBINK -q -b -C BLACK -B GRAYE -t regular=$FONT_B,px=16,top=760,left=36 -- "Page $READ_PAGE / $READ_TOTAL" </dev/null
  $FBINK -q -b -C GRAY4 -B GRAYE -t regular=$FONT_R,px=15,top=760,left=230 -- "Page Keys: Turn   Back: Books   [R] Flash" </dev/null
  if [ "$FULL_FLASH" = "1" ]; then
    $FBINK -q -f -s </dev/null
  else
    $FBINK -q -s </dev/null
  fi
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

  $FBINK -q -b -t regular=$FONT_B,px=30,top=74,left=36 "System Monitor"
  $FBINK -q -k top=118,left=36,width=528,height=2 -B BLACK -b

  $FBINK -q -k top=144,left=36,width=528,height=376 -B GRAYE -b
  $FBINK -q -b -C BLACK -B GRAYE -t regular=$FONT_B,px=20,top=166,left=56 "RAM Available:   ${MEM_FREE} MB free  (${MEM_USED} / ${MEM_TOT} MB)"
  $FBINK -q -b -C BLACK -B GRAYE -t regular=$FONT_R,px=18,top=216,left=56 "User Storage:    $DISK_US"
  $FBINK -q -b -C BLACK -B GRAYE -t regular=$FONT_R,px=18,top=258,left=56 "Root Partition:  $DISK_RT  (mode: $ROOT_MODE)"
  $FBINK -q -b -C BLACK -B GRAYE -t regular=$FONT_R,px=18,top=300,left=56 "CPU Load Avg:    $LOAD"
  $FBINK -q -b -C BLACK -B GRAYE -t regular=$FONT_R,px=18,top=342,left=56 "Uptime:          $UP"
  $FBINK -q -b -C BLACK -B GRAYE -t regular=$FONT_R,px=18,top=384,left=56 "Kernel:          $(uname -r) ($(uname -m))"
  $FBINK -q -b -C BLACK -B GRAYE -t regular=$FONT_R,px=18,top=426,left=56 "Safety Lock:     Root RO, cvm Suspend Mode"
  $FBINK -q -b -C BLACK -B GRAYE -t regular=$FONT_R,px=18,top=468,left=56 "Active Inputs:   event0 (keys) + event1 (5-way)"

  $FBINK -q -k top=740,left=0,width=600,height=60 -B GRAYD -b
  $FBINK -q -b -C BLACK -B GRAYD -t regular=$FONT_R,px=16,top=760,left=36 "Back/[H] Home   Center/[S] Refresh   [Q] Quit"
  $FBINK -q -s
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

mkdir -p "$BOOKS_DIR"
rm -f "$FIFO"
mkfifo "$FIFO"

draw_home 1
echo "Modern OS v0.4 ready! Listening on event0 + event1..."

watch_device "$DEV_KEYS" > "$FIFO" &
P0=$!
watch_device "$DEV_5WAY" > "$FIFO" &
P1=$!

exec 3< "$FIFO"
while read -r KEY <&3; do
  # Global quit shortcut
  if [ "$KEY" = "KEY_Q" ]; then
    break
  fi
  # Global Home shortcut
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
            1) draw_system ;;
            2) draw_home 1 ;;
            3) break ;;
          esac
          ;;
        KEY_L) LIB_IDX=0; LIB_PAGE=1; draw_library ;;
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
          open_selected_book
          ;;
        BACK)
          draw_home 0
          ;;
        KEY_R|REFRESH)
          draw_library
          ;;
      esac
      ;;
    reader)
      case "$KEY" in
        NEXT|RIGHT|DOWN)
          if [ "$READ_PAGE" -lt "$READ_TOTAL" ]; then
            READ_PAGE=$((READ_PAGE + 1))
            draw_reader 0
          fi
          ;;
        PREV|LEFT|UP)
          if [ "$READ_PAGE" -gt 1 ]; then
            READ_PAGE=$((READ_PAGE - 1))
            draw_reader 0
          fi
          ;;
        BACK)
          draw_library
          ;;
        KEY_R|REFRESH)
          draw_reader 1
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
