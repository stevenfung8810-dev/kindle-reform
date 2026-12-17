#!/bin/sh
# Kindle 3 Modern OS Prototype (v0.2 baseline)
# Lives strictly in /mnt/us/modern_os/ — never modifies /

FBINK="/mnt/us/usbnet/bin/fbink"
EVTEST="/mnt/us/usbnet/bin/evtest"
FONT_B="/usr/java/lib/fonts/Helvetica_LT_75_Bold.ttf"
FONT_R="/usr/java/lib/fonts/Helvetica_LT_65_Medium.ttf"
FONT_S="/usr/java/lib/fonts/Caecilia_LT_65_Medium.ttf"

KEYDEV="/dev/input/event0"
FIVEWAY="/dev/input/event1"

cleanup() {
  echo "Restoring Kindle Framework..."
  $FBINK -q -k -B WHITE -b
  $FBINK -q -t regular=$FONT_B,px=24,top=360,left=120 "Returning to Kindle OS..."
  /etc/init.d/framework restart
  exit 0
}
trap cleanup INT TERM

draw_header() {
  BAT=$(gasgauge-info -s 2>/dev/null || echo "--%")
  TIME=$(date +%H:%M)
  IP=$(ifconfig wlan0 2>/dev/null | awk '/inet addr:/{sub(/addr:/,"",$2); print $2}')
  [ -z "$IP" ] && IP="Offline"

  $FBINK -q -k -B WHITE -b
  $FBINK -q -k top=0,left=0,width=600,height=48 -B BLACK -b
  $FBINK -q -b -h -t regular=$FONT_B,px=18,top=13,left=20 "MODERN OS  v0.2"
  $FBINK -q -b -h -t regular=$FONT_R,px=16,top=15,left=280 "$IP  |  $TIME  |  BAT $BAT"
}

draw_home() {
  draw_header
  $FBINK -q -b -t regular=$FONT_B,px=38,top=80,left=36 "Welcome, Steven."
  $FBINK -q -b -C GRAY5 -t regular=$FONT_S,px=20,top=132,left=36 "Kindle 3 Native Linux Shell  (Amazon UI Stopped)"
  $FBINK -q -k top=175,left=36,width=528,height=2 -B GRAY8 -b

  $FBINK -q -k top=205,left=36,width=528,height=92 -B GRAYE -b
  $FBINK -q -k top=205,left=36,width=8,height=92 -B BLACK -b
  $FBINK -q -b -O -t regular=$FONT_B,px=24,top=222,left=62 "[L]  Library & Books"
  $FBINK -q -b -O -C GRAY4 -t regular=$FONT_R,px=16,top=258,left=62 "Browse /mnt/us/documents"

  $FBINK -q -k top=317,left=36,width=528,height=92 -B GRAYE -b
  $FBINK -q -k top=317,left=36,width=8,height=92 -B GRAY4 -b
  $FBINK -q -b -O -t regular=$FONT_B,px=24,top=334,left=62 "[S]  System Monitor"
  $FBINK -q -b -O -C GRAY4 -t regular=$FONT_R,px=16,top=370,left=62 "Live RAM, CPU, Storage & Battery Telemetry"

  $FBINK -q -k top=429,left=36,width=528,height=92 -B GRAYE -b
  $FBINK -q -k top=429,left=36,width=8,height=92 -B GRAY8 -b
  $FBINK -q -b -O -t regular=$FONT_B,px=24,top=446,left=62 "[R]  Full E-Ink Refresh"
  $FBINK -q -b -O -C GRAY4 -t regular=$FONT_R,px=16,top=482,left=62 "Clear ghosting with full flash cycle"

  $FBINK -q -k top=541,left=36,width=528,height=92 -B GRAYE -b
  $FBINK -q -k top=541,left=36,width=8,height=92 -B GRAY8 -b
  $FBINK -q -b -O -t regular=$FONT_B,px=24,top=558,left=62 "[Q]  Return to Kindle OS"
  $FBINK -q -b -O -C GRAY4 -t regular=$FONT_R,px=16,top=594,left=62 "Safely restart Amazon Framework"

  $FBINK -q -k top=740,left=0,width=600,height=60 -B GRAYD -b
  $FBINK -q -b -O -t regular=$FONT_R,px=16,top=760,left=36 "Press [L] Library   [S] System   [R] Refresh   [Q] Quit"
  $FBINK -q -f -s
}

draw_library() {
  draw_header
  $FBINK -q -b -t regular=$FONT_B,px=30,top=76,left=36 "Library  (/mnt/us/documents)"
  $FBINK -q -k top=120,left=36,width=528,height=2 -B BLACK -b

  Y=145
  COUNT=0
  for f in /mnt/us/documents/*; do
    [ -e "$f" ] || continue
    NAME=$(basename "$f")
    COUNT=$((COUNT + 1))
    if [ $COUNT -le 12 ]; then
      $FBINK -q -b -t regular=$FONT_R,px=18,top=$Y,left=40,right=36 "$COUNT. $NAME"
      Y=$((Y + 42))
    fi
  done
  if [ $COUNT -eq 0 ]; then
    $FBINK -q -b -C GRAY4 -t regular=$FONT_S,px=20,top=180,left=40 "No files found in /mnt/us/documents"
  fi

  $FBINK -q -k top=740,left=0,width=600,height=60 -B GRAYD -b
  $FBINK -q -b -O -t regular=$FONT_R,px=16,top=760,left=36 "Total: $COUNT items   |   Press [H] Home   [Q] Quit"
  $FBINK -q -s
}

draw_system() {
  draw_header
  MEM_FREE=$(free -m | awk '/-\/\+ buffers/{print $4}')
  MEM_USED=$(free -m | awk '/-\/\+ buffers/{print $3}')
  MEM_TOT=$(free -m | awk '/Mem:/{print $2}')
  DISK_US=$(df -h /mnt/us | awk 'NR==2{print $4 " free / " $2}')
  LOAD=$(awk '{print $1, $2, $3}' /proc/loadavg)

  $FBINK -q -b -t regular=$FONT_B,px=30,top=76,left=36 "System Monitor"
  $FBINK -q -k top=120,left=36,width=528,height=2 -B BLACK -b

  $FBINK -q -k top=148,left=36,width=528,height=300 -B GRAYE -b
  $FBINK -q -b -O -t regular=$FONT_B,px=20,top=170,left=56 "RAM Available:   ${MEM_FREE} MB free  (${MEM_USED} / ${MEM_TOT} MB)"
  $FBINK -q -b -O -t regular=$FONT_R,px=18,top=220,left=56 "User Storage:    $DISK_US"
  $FBINK -q -b -O -t regular=$FONT_R,px=18,top=265,left=56 "CPU Load Avg:    $LOAD"
  $FBINK -q -b -O -t regular=$FONT_R,px=18,top=310,left=56 "Kernel:          $(uname -r) ($(uname -m))"
  $FBINK -q -b -O -t regular=$FONT_R,px=18,top=355,left=56 "Keypad Input:    $KEYDEV"
  $FBINK -q -b -O -t regular=$FONT_R,px=18,top=400,left=56 "Fiveway Input:   $FIVEWAY"

  $FBINK -q -k top=740,left=0,width=600,height=60 -B GRAYD -b
  $FBINK -q -b -O -t regular=$FONT_R,px=16,top=760,left=36 "Press [H] Home   [S] Refresh Stats   [Q] Quit"
  $FBINK -q -s
}

echo "Stopping Amazon Framework..."
/etc/init.d/framework stop >/dev/null 2>&1
sleep 1
draw_home
echo "Ready! Waiting for Kindle physical keys..."

$EVTEST "$KEYDEV" | while read -r line; do
  case "$line" in
    *"value 1"*)
      echo "KEY: $line"
      case "$line" in
        *"(KEY_L)"*) draw_library ;;
        *"(KEY_S)"*) draw_system ;;
        *"(KEY_H)"*) draw_home ;;
        *"(KEY_R)"*) draw_home ;;
        *"(KEY_Q)"*) cleanup ;;
      esac
      ;;
  esac
done
