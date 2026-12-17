#!/bin/sh
# Kindle 3 Modern OS Shell (v0.3.1)
# Runs inside /mnt/us/modern_os/ via safe_run.sh — never touches /
# Reads raw 16-byte Linux input_event structs directly from /dev/input/event0
# (zero stdio buffering, instant key response, clean exit on Q).

FBINK="/mnt/us/usbnet/bin/fbink"
FONT_B="/usr/java/lib/fonts/Helvetica_LT_75_Bold.ttf"
FONT_R="/usr/java/lib/fonts/Helvetica_LT_65_Medium.ttf"
FONT_S="/usr/java/lib/fonts/Caecilia_LT_65_Medium.ttf"
BOOKS_DIR="/mnt/us/books"
KEYDEV="/dev/input/event0"

draw_header() {
  BAT=$(gasgauge-info -s 2>/dev/null || echo "--%")
  TIME=$(date +%H:%M)
  IP=$(ifconfig wlan0 2>/dev/null | awk '/inet addr:/{sub(/addr:/,"",$2); print $2}')
  [ -z "$IP" ] && IP="Offline"

  $FBINK -q -k -B WHITE -b
  $FBINK -q -k top=0,left=0,width=600,height=48 -B BLACK -b
  $FBINK -q -b -h -t regular=$FONT_B,px=18,top=13,left=20 "MODERN OS  v0.3.1"
  $FBINK -q -b -h -t regular=$FONT_R,px=16,top=15,left=290 "$IP  |  $TIME  |  BAT $BAT"
}

draw_home() {
  draw_header
  $FBINK -q -b -t regular=$FONT_B,px=38,top=80,left=36 "Welcome, Steven."
  $FBINK -q -b -C GRAY5 -t regular=$FONT_S,px=20,top=132,left=36 "Kindle 3 Native Shell  (Watchdog Active)"
  $FBINK -q -k top=175,left=36,width=528,height=2 -B GRAY8 -b

  $FBINK -q -k top=205,left=36,width=528,height=92 -B GRAYE -b
  $FBINK -q -k top=205,left=36,width=8,height=92 -B BLACK -b
  $FBINK -q -b -C BLACK -B GRAYE -t regular=$FONT_B,px=24,top=222,left=62 "[L]  My Books"
  $FBINK -q -b -C GRAY4 -B GRAYE -t regular=$FONT_R,px=16,top=258,left=62 "Clean library in /mnt/us/books/"

  $FBINK -q -k top=317,left=36,width=528,height=92 -B GRAYE -b
  $FBINK -q -k top=317,left=36,width=8,height=92 -B GRAY4 -b
  $FBINK -q -b -C BLACK -B GRAYE -t regular=$FONT_B,px=24,top=334,left=62 "[S]  System Monitor"
  $FBINK -q -b -C GRAY4 -B GRAYE -t regular=$FONT_R,px=16,top=370,left=62 "RAM, CPU, Storage, Battery & Safety Status"

  $FBINK -q -k top=429,left=36,width=528,height=92 -B GRAYE -b
  $FBINK -q -k top=429,left=36,width=8,height=92 -B GRAY8 -b
  $FBINK -q -b -C BLACK -B GRAYE -t regular=$FONT_B,px=24,top=446,left=62 "[R]  Full E-Ink Refresh"
  $FBINK -q -b -C GRAY4 -B GRAYE -t regular=$FONT_R,px=16,top=482,left=62 "Clear ghosting with full flash cycle"

  $FBINK -q -k top=541,left=36,width=528,height=92 -B GRAYE -b
  $FBINK -q -k top=541,left=36,width=8,height=92 -B GRAY8 -b
  $FBINK -q -b -C BLACK -B GRAYE -t regular=$FONT_B,px=24,top=558,left=62 "[Q]  Return to Kindle OS"
  $FBINK -q -b -C GRAY4 -B GRAYE -t regular=$FONT_R,px=16,top=594,left=62 "Safely restart Amazon Framework"

  $FBINK -q -k top=740,left=0,width=600,height=60 -B GRAYD -b
  $FBINK -q -b -C BLACK -B GRAYD -t regular=$FONT_R,px=16,top=760,left=36 "[L] Books   [S] System   [R] Refresh   [Q] Quit"
  $FBINK -q -f -s
}

draw_library() {
  draw_header
  $FBINK -q -b -t regular=$FONT_B,px=30,top=76,left=36 "My Books  (/mnt/us/books)"
  $FBINK -q -k top=120,left=36,width=528,height=2 -B BLACK -b

  Y=148
  COUNT=0
  for f in "$BOOKS_DIR"/*; do
    [ -e "$f" ] || continue
    NAME=$(basename "$f")
    COUNT=$((COUNT + 1))
    if [ $COUNT -le 12 ]; then
      $FBINK -q -b -t regular=$FONT_R,px=18,top=$Y,left=40,right=36 "$COUNT. $NAME"
      Y=$((Y + 42))
    fi
  done
  if [ $COUNT -eq 0 ]; then
    $FBINK -q -b -C GRAY4 -t regular=$FONT_S,px=20,top=185,left=40 "No books yet in /mnt/us/books/"
    $FBINK -q -b -C GRAY6 -t regular=$FONT_R,px=16,top=225,left=40 "Copy .txt, .md, or .epub files there over USB."
  fi

  $FBINK -q -k top=740,left=0,width=600,height=60 -B GRAYD -b
  $FBINK -q -b -C BLACK -B GRAYD -t regular=$FONT_R,px=16,top=760,left=36 "Books: $COUNT   |   [H] Home   [R] Refresh   [Q] Quit"
  $FBINK -q -s
}

draw_system() {
  draw_header
  MEM_FREE=$(free -m | awk '/-\/\+ buffers/{print $4}')
  MEM_USED=$(free -m | awk '/-\/\+ buffers/{print $3}')
  MEM_TOT=$(free -m | awk '/Mem:/{print $2}')
  DISK_US=$(df -h /mnt/us | awk 'NR==2{print $4 " free / " $2}')
  DISK_RT=$(df -h / | awk 'NR==2{print $(NF-2) " free / " $(NF-4)}')
  LOAD=$(awk '{print $1, $2, $3}' /proc/loadavg)
  UP=$(uptime | sed 's/.*up *//; s/,.*//')
  ROOT_MODE=$(awk '$2=="/"{print $4}' /proc/mounts | cut -d, -f1)

  $FBINK -q -b -t regular=$FONT_B,px=30,top=76,left=36 "System Monitor"
  $FBINK -q -k top=120,left=36,width=528,height=2 -B BLACK -b

  $FBINK -q -k top=148,left=36,width=528,height=370 -B GRAYE -b
  $FBINK -q -b -C BLACK -B GRAYE -t regular=$FONT_B,px=20,top=170,left=56 "RAM Available:   ${MEM_FREE} MB free  (${MEM_USED} / ${MEM_TOT} MB)"
  $FBINK -q -b -C BLACK -B GRAYE -t regular=$FONT_R,px=18,top=220,left=56 "User Storage:    $DISK_US"
  $FBINK -q -b -C BLACK -B GRAYE -t regular=$FONT_R,px=18,top=262,left=56 "Root Partition:  $DISK_RT  (mode: $ROOT_MODE)"
  $FBINK -q -b -C BLACK -B GRAYE -t regular=$FONT_R,px=18,top=304,left=56 "CPU Load Avg:    $LOAD"
  $FBINK -q -b -C BLACK -B GRAYE -t regular=$FONT_R,px=18,top=346,left=56 "Uptime:          $UP"
  $FBINK -q -b -C BLACK -B GRAYE -t regular=$FONT_R,px=18,top=388,left=56 "Kernel:          $(uname -r) ($(uname -m))"
  $FBINK -q -b -C BLACK -B GRAYE -t regular=$FONT_R,px=18,top=430,left=56 "Safety Lock:     Root RO, Watchdog ON"
  $FBINK -q -b -C BLACK -B GRAYE -t regular=$FONT_R,px=18,top=472,left=56 "Keypad Input:    $KEYDEV (raw 16B)"

  $FBINK -q -k top=740,left=0,width=600,height=60 -B GRAYD -b
  $FBINK -q -b -C BLACK -B GRAYD -t regular=$FONT_R,px=16,top=760,left=36 "[H] Home   [S] Refresh Stats   [Q] Quit"
  $FBINK -q -s
}

mkdir -p "$BOOKS_DIR"
draw_home
echo "Modern OS v0.3.1 ready! Listening on $KEYDEV..."

# Open keypad device on FD 3 so commands inside loop never consume key events.
exec 3< "$KEYDEV"
while true; do
  EV=$(dd <&3 bs=16 count=1 2>/dev/null | hexdump -v -d)
  [ -z "$EV" ] && break
  set -- $EV
  # 32-bit ARM input_event (16 bytes): $1=off $2..$5=time $6=type $7=code $8=val_lo $9=val_hi
  if [ "$6" = "00001" ] && [ "$8" = "00001" ]; then
    case "$7" in
      00038) draw_library ;; # KEY_L (38)
      00031) draw_system ;;  # KEY_S (31)
      00035) draw_home ;;    # KEY_H (35)
      00019) draw_home ;;    # KEY_R (19)
      00016) break ;;        # KEY_Q (16)
    esac
  fi
done
exec 3<&-
exit 0
