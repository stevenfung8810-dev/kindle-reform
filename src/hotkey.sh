#!/bin/sh
# One-Button Volume Hotkey Watcher for Kindle 3 Modern Dashboard
# Strictly in /mnt/us/modern_os/ — zero root (/) modifications.
# Press Volume Down (-) or Volume Up (+) while reading to pop up Modern Dashboard!

LOCK="/tmp/modern_os.pid"
HOTKEY_PID="/tmp/modern_os_hotkey.pid"
DEV_VOL="/dev/input/event2"
SAFE_RUN="/mnt/us/modern_os/safe_run.sh"

trap '' HUP

# Avoid duplicate hotkey daemons
if [ -f "$HOTKEY_PID" ]; then
  OLD=$(cat "$HOTKEY_PID" 2>/dev/null)
  if [ -n "$OLD" ] && kill -0 "$OLD" 2>/dev/null; then
    exit 0
  fi
fi
echo $$ > "$HOTKEY_PID"

exec 5< "$DEV_VOL"
while true; do
  EV=$(dd <&5 bs=16 count=1 2>/dev/null | hexdump -v -d)
  [ -z "$EV" ] && break
  set -- $EV
  # EV_KEY (1) + value 1 (press) on KEY_VOLUMEDOWN (114) or KEY_VOLUMEUP (115)
  if [ "$6" = "00001" ] && [ "$8" = "00001" ]; then
    if [ "$7" = "00114" ] || [ "$7" = "00115" ]; then
      # Only launch if Dashboard is not already open
      if [ ! -f "$LOCK" ]; then
        sh "$SAFE_RUN"
        # Short cooldown after closing Dashboard before listening again
        sleep 1
      fi
    fi
  fi
done
exec 5<&-
rm -f "$HOTKEY_PID"
