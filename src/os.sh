#!/bin/sh
# Kindle 3 Modern OS Shell (v0.5 — M2.5: Traditional Chinese CJK, Font S/M/L & Auto-Resume)
# Runs inside /mnt/us/modern_os/ via safe_run.sh — never touches /

FBINK="/mnt/us/usbnet/bin/fbink"
FONT_B="/usr/java/lib/fonts/Helvetica_LT_75_Bold.ttf"
FONT_R="/usr/java/lib/fonts/Helvetica_LT_65_Medium.ttf"
FONT_S="/usr/java/lib/fonts/Caecilia_LT_65_Medium.ttf"
FONT_CJK="/usr/java/lib/fonts/MHeiM-Big5HKSCS_E.ttf"
FONT_CJK_B="/usr/java/lib/fonts/MHeiM-Big5HKSCS_E_Bold.ttf"

# Allow user custom font drop-in at /mnt/us/modern_os/fonts/custom.ttf
[ -f "/mnt/us/modern_os/fonts/custom.ttf" ] && FONT_CJK="/mnt/us/modern_os/fonts/custom.ttf"
[ -f "/mnt/us/modern_os/fonts/custom_bold.ttf" ] && FONT_CJK_B="/mnt/us/modern_os/fonts/custom_bold.ttf"

BOOKS_DIR="/mnt/us/books"
STATE_DIR="/mnt/us/modern_os/state"
SETTINGS_FILE="$STATE_DIR/settings.conf"
PROGRESS_FILE="$STATE_DIR/progress.tsv"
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

# Font size presets: S / M / L
FONT_SIZE="M"
READ_PX=22
MAX_COLS=40
LINES_PER_PAGE=18

P0=""
P1=""

apply_font_preset() {
  case "$FONT_SIZE" in
    S) READ_PX=18; MAX_COLS=48; LINES_PER_PAGE=23 ;;
    L) READ_PX=28; MAX_COLS=30; LINES_PER_PAGE=13 ;;
    *) FONT_SIZE="M"; READ_PX=22; MAX_COLS=40; LINES_PER_PAGE=18 ;;
  esac
}

load_settings() {
  if [ -f "$SETTINGS_FILE" ]; then
    SAVED_SZ=$(awk -F= '$1=="FONT_SIZE"{print $2}' "$SETTINGS_FILE" 2>/dev/null)
    [ -n "$SAVED_SZ" ] && FONT_SIZE="$SAVED_SZ"
  fi
  apply_font_preset
}

save_settings() {
  mkdir -p "$STATE_DIR"
  echo "FONT_SIZE=$FONT_SIZE" > "$SETTINGS_FILE"
}

save_progress() {
  [ -z "$BOOK_NAME" ] && return
  mkdir -p "$STATE_DIR"
  touch "$PROGRESS_FILE"
  TMP_P="/tmp/modern_os_prog.tmp"
  awk -F'\t' -v bk="$BOOK_NAME" '$1 != bk' "$PROGRESS_FILE" > "$TMP_P" 2>/dev/null || true
  printf '%s\t%s\t%s\t%s\n' "$BOOK_NAME" "$READ_PAGE" "$READ_TOTAL" "$FONT_SIZE" >> "$TMP_P"
  mv "$TMP_P" "$PROGRESS_FILE"
}

get_progress_badge() {
  BNAME="$1"
  [ -f "$PROGRESS_FILE" ] || return
  awk -F'\t' -v bk="$BNAME" '
    $1 == bk {
      p = $2 + 0; t = $3 + 0;
      if (t > 0) {
        pct = int((p * 100) / t);
        printf "[%d%%]", pct;
      }
    }
  ' "$PROGRESS_FILE"
}

cleanup() {
  [ "$SCREEN" = "reader" ] && save_progress
  [ -n "$P0" ] && kill "$P0" 2>/dev/null || true
  [ -n "$P1" ] && kill "$P1" 2>/dev/null || true
  killall dd 2>/dev/null || true
  rm -f "$FIFO" "$BOOK_LIST" "$PAGE_CACHE"
}
trap 'cleanup; exit 0' INT TERM

draw_header() {
  TITLE="$1"
  [ -z "$TITLE" ] && TITLE="MODERN OS  v0.5"
  BAT=$(gasgauge-info -s 2>/dev/null || echo "--%")
  TIME=$(date +%H:%M)
  IP=$(ifconfig wlan0 2>/dev/null | awk '/inet addr:/{sub(/addr:/,"",$2); print $2}')
  [ -z "$IP" ] && IP="Offline"

  $FBINK -q -k -B WHITE -b </dev/null
  $FBINK -q -k top=0,left=0,width=600,height=48 -B BLACK -b </dev/null
  $FBINK -q -b -h -t regular=$FONT_CJK_B,px=18,top=13,left=20 -- "$TITLE" </dev/null
  $FBINK -q -b -h -t regular=$FONT_R,px=16,top=15,left=295 -- "$IP  |  $TIME  |  BAT $BAT" </dev/null
}

draw_home_card() {
  IDX="$1"
  Y="$2"
  TITLE="$3"
  SUB="$4"
  if [ "$HOME_IDX" -eq "$IDX" ]; then
    $FBINK -q -k top=$Y,left=36,width=528,height=92 -B BLACK -b </dev/null
    $FBINK -q -b -h -t regular=$FONT_B,px=24,top=$((Y + 17)),left=58 -- ">  $TITLE" </dev/null
    $FBINK -q -b -h -t regular=$FONT_R,px=16,top=$((Y + 53)),left=58 -- "$SUB" </dev/null
  else
    $FBINK -q -k top=$Y,left=36,width=528,height=92 -B GRAYE -b </dev/null
    $FBINK -q -k top=$Y,left=36,width=8,height=92 -B GRAY8 -b </dev/null
    $FBINK -q -b -C BLACK -B GRAYE -t regular=$FONT_B,px=24,top=$((Y + 17)),left=62 -- "$TITLE" </dev/null
    $FBINK -q -b -C GRAY4 -B GRAYE -t regular=$FONT_R,px=16,top=$((Y + 53)),left=62 -- "$SUB" </dev/null
  fi
}

draw_home() {
  FULL_FLASH="$1"
  SCREEN="home"
  draw_header "MODERN OS  v0.5"
  $FBINK -q -b -t regular=$FONT_B,px=38,top=76,left=36 -- "Welcome, Steven." </dev/null
  $FBINK -q -b -C GRAY5 -t regular=$FONT_CJK,px=18,top=128,left=36 -- "Kindle 3 Native Shell  |  繁體中文與進度記憶已啟用" </dev/null
  $FBINK -q -k top=168,left=36,width=528,height=2 -B GRAY8 -b </dev/null

  draw_home_card 0 194 "[L]  My Books" "CJK & English reader with auto-resume & font S/M/L"
  draw_home_card 1 306 "[S]  System Monitor" "RAM, CPU, Storage, Battery & Safety Status"
  draw_home_card 2 418 "[R]  Full E-Ink Refresh" "Clear ghosting with full flash cycle"
  draw_home_card 3 530 "[Q]  Return to Kindle OS" "Instant resume (<1s) with Wi-Fi SSH intact"

  $FBINK -q -k top=740,left=0,width=600,height=60 -B GRAYD -b </dev/null
  $FBINK -q -b -C BLACK -B GRAYD -t regular=$FONT_R,px=16,top=760,left=30 -- "5-Way: Move/Open   [L] Books   [S] Sys   [Q] Quit" </dev/null
  if [ "$FULL_FLASH" = "1" ]; then
    $FBINK -q -f -s </dev/null
  else
    $FBINK -q -s </dev/null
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

  $FBINK -q -b -t regular=$FONT_B,px=28,top=72,left=36 -- "Library  ($LIB_TOTAL files)" </dev/null
  $FBINK -q -b -C GRAY5 -t regular=$FONT_R,px=16,top=82,left=430 -- "Page $LIB_PAGE / $MAX_PAGES" </dev/null
  $FBINK -q -k top=116,left=36,width=528,height=2 -B BLACK -b </dev/null

  if [ "$LIB_TOTAL" -eq 0 ]; then
    $FBINK -q -b -C GRAY4 -t regular=$FONT_S,px=20,top=185,left=40 -- "No books yet in /mnt/us/books/" </dev/null
    $FBINK -q -b -C GRAY6 -t regular=$FONT_R,px=16,top=225,left=40 -- "Copy .txt or .md files there to read." </dev/null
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
      BADGE=$(get_progress_badge "$NAME")
      LABEL="$NUM. $NAME"
      [ -n "$BADGE" ] && LABEL="$LABEL  $BADGE"
      if [ "$ROW" -eq "$LIB_IDX" ]; then
        $FBINK -q -k top=$Y,left=36,width=528,height=64 -B BLACK -b </dev/null
        $FBINK -q -b -h -t regular=$FONT_CJK_B,px=18,top=$((Y + 20)),left=52,right=46 -- "> $LABEL" </dev/null
      else
        $FBINK -q -k top=$Y,left=36,width=528,height=64 -B GRAYE -b </dev/null
        $FBINK -q -b -C BLACK -B GRAYE -t regular=$FONT_CJK,px=18,top=$((Y + 20)),left=52,right=46 -- "$LABEL" </dev/null
      fi
      Y=$((Y + 72))
      ROW=$((ROW + 1))
    done
  fi

  $FBINK -q -k top=740,left=0,width=600,height=60 -B GRAYD -b </dev/null
  $FBINK -q -b -C BLACK -B GRAYD -t regular=$FONT_R,px=15,top=760,left=28 -- "Up/Down: Select   Center: Read   Back: Home   [Q] Quit" </dev/null
  $FBINK -q -s </dev/null
}

paginate_book() {
  # UTF-8 CJK-aware line wrapper (never splits multi-byte CJK chars)
  awk -v maxc="$MAX_COLS" '
    {
      gsub(/\r/, "")
      if ($0 == "") { print ""; next }
      len = length($0)
      i = 1
      out = ""
      cols = 0
      while (i <= len) {
        b = substr($0, i, 1)
        if (b < "\200") {
          step = 1; w = 1
        } else if (b < "\340") {
          step = 2; w = 1
        } else if (b < "\360") {
          step = 3; w = 2
        } else {
          step = 4; w = 2
        }
        ch = substr($0, i, step)
        if (cols + w > maxc && out != "") {
          # Try clean English word wrap if current char is ASCII non-space
          if (step == 1 && ch != " " && match(out, / [^ ]{1,12}$/)) {
            sp = RSTART
            print substr(out, 1, sp - 1)
            out = substr(out, sp + 1) ch
            cols = length(out)
          } else {
            print out
            if (ch == " ") {
              out = ""; cols = 0
            } else {
              out = ch; cols = w
            }
          }
        } else {
          out = out ch
          cols += w
        }
        i += step
      }
      if (out != "") print out
    }
  ' "$BOOK_FILE" > "$PAGE_CACHE"

  TOTAL_LINES=$(wc -l < "$PAGE_CACHE" | awk '{print $1}')
  [ -z "$TOTAL_LINES" ] && TOTAL_LINES=1
  READ_TOTAL=$(( (TOTAL_LINES + LINES_PER_PAGE - 1) / LINES_PER_PAGE ))
  [ "$READ_TOTAL" -lt 1 ] && READ_TOTAL=1
}

open_selected_book() {
  [ "$LIB_TOTAL" -eq 0 ] && return
  LINE_NO=$(( (LIB_PAGE - 1) * LIB_PER_PAGE + LIB_IDX + 1 ))
  BOOK_FILE=$(sed -n "${LINE_NO}p" "$BOOK_LIST")
  [ -f "$BOOK_FILE" ] || return
  BOOK_NAME=$(basename "$BOOK_FILE")

  paginate_book

  # Restore saved reading progress if available
  READ_PAGE=1
  if [ -f "$PROGRESS_FILE" ]; then
    SAVED=$(awk -F'\t' -v bk="$BOOK_NAME" '$1 == bk {print $2, $3}' "$PROGRESS_FILE")
    if [ -n "$SAVED" ]; then
      set -- $SAVED
      SP="$1"
      ST="$2"
      if [ -n "$SP" ] && [ -n "$ST" ] && [ "$ST" -gt 0 ]; then
        if [ "$ST" -eq "$READ_TOTAL" ]; then
          READ_PAGE=$SP
        else
          READ_PAGE=$(( ((SP - 1) * READ_TOTAL) / ST + 1 ))
        fi
        [ "$READ_PAGE" -lt 1 ] && READ_PAGE=1
        [ "$READ_PAGE" -gt "$READ_TOTAL" ] && READ_PAGE=$READ_TOTAL
      fi
    fi
  fi
  save_progress
  draw_reader 1
}

cycle_font_size() {
  OLD_P=$READ_PAGE
  OLD_T=$READ_TOTAL
  case "$FONT_SIZE" in
    S) FONT_SIZE="M" ;;
    M) FONT_SIZE="L" ;;
    *) FONT_SIZE="S" ;;
  esac
  apply_font_preset
  save_settings
  paginate_book
  if [ "$OLD_T" -gt 0 ]; then
    READ_PAGE=$(( ((OLD_P - 1) * READ_TOTAL) / OLD_T + 1 ))
  else
    READ_PAGE=1
  fi
  [ "$READ_PAGE" -lt 1 ] && READ_PAGE=1
  [ "$READ_PAGE" -gt "$READ_TOTAL" ] && READ_PAGE=$READ_TOTAL
  save_progress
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
    $FBINK -q -b -C BLACK -t regular=$FONT_CJK,px=$READ_PX,top=72,left=36,right=36,bottom=72 -- "$PAGE_TEXT" </dev/null
  fi

  PCT=$(( (READ_PAGE * 100) / READ_TOTAL ))
  $FBINK -q -k top=738,left=0,width=600,height=2 -B GRAY8 -b </dev/null
  $FBINK -q -k top=740,left=0,width=600,height=60 -B GRAYE -b </dev/null
  $FBINK -q -b -C BLACK -B GRAYE -t regular=$FONT_B,px=16,top=760,left=28 -- "Page $READ_PAGE/$READ_TOTAL ($PCT%)" </dev/null
  $FBINK -q -b -C GRAY4 -B GRAYE -t regular=$FONT_R,px=15,top=760,left=225 -- "[A] Size:$FONT_SIZE   Back: Books   [R] Flash" </dev/null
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

  $FBINK -q -b -t regular=$FONT_B,px=30,top=74,left=36 -- "System Monitor" </dev/null
  $FBINK -q -k top=118,left=36,width=528,height=2 -B BLACK -b </dev/null

  $FBINK -q -k top=144,left=36,width=528,height=410 -B GRAYE -b </dev/null
  $FBINK -q -b -C BLACK -B GRAYE -t regular=$FONT_B,px=20,top=166,left=56 -- "RAM Available:   ${MEM_FREE} MB free  (${MEM_USED} / ${MEM_TOT} MB)" </dev/null
  $FBINK -q -b -C BLACK -B GRAYE -t regular=$FONT_R,px=18,top=216,left=56 -- "User Storage:    $DISK_US" </dev/null
  $FBINK -q -b -C BLACK -B GRAYE -t regular=$FONT_R,px=18,top=258,left=56 -- "Root Partition:  $DISK_RT  (mode: $ROOT_MODE)" </dev/null
  $FBINK -q -b -C BLACK -B GRAYE -t regular=$FONT_R,px=18,top=300,left=56 -- "CPU Load Avg:    $LOAD" </dev/null
  $FBINK -q -b -C BLACK -B GRAYE -t regular=$FONT_R,px=18,top=342,left=56 -- "Uptime:          $UP" </dev/null
  $FBINK -q -b -C BLACK -B GRAYE -t regular=$FONT_R,px=18,top=384,left=56 -- "Kernel:          $(uname -r) ($(uname -m))" </dev/null
  $FBINK -q -b -C BLACK -B GRAYE -t regular=$FONT_R,px=18,top=426,left=56 -- "Safety Lock:     Root RO, cvm Suspend Mode" </dev/null
  $FBINK -q -b -C BLACK -B GRAYE -t regular=$FONT_R,px=18,top=468,left=56 -- "CJK Font:        $(basename "$FONT_CJK") (Size: $FONT_SIZE)" </dev/null
  $FBINK -q -b -C BLACK -B GRAYE -t regular=$FONT_R,px=18,top=510,left=56 -- "Active Inputs:   event0 (keys) + event1 (5-way)" </dev/null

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
        00030) echo "KEY_A" ;;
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

mkdir -p "$BOOKS_DIR" "$STATE_DIR" /mnt/us/modern_os/fonts
load_settings
rm -f "$FIFO"
mkfifo "$FIFO"

draw_home 1
echo "Modern OS v0.5 ready! Listening on event0 + event1..."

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
    [ "$SCREEN" = "reader" ] && save_progress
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
            save_progress
            draw_reader 0
          fi
          ;;
        PREV|LEFT|UP)
          if [ "$READ_PAGE" -gt 1 ]; then
            READ_PAGE=$((READ_PAGE - 1))
            save_progress
            draw_reader 0
          fi
          ;;
        KEY_A)
          cycle_font_size
          ;;
        BACK)
          save_progress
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
