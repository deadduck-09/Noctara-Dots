#!/bin/sh
# Bind this to a key. Sends a command to the carousel and starts it first if it
# is not running, so it works with idleQuitMinutes > 0 (the carousel quits when
# unused and costs no RAM until the next keypress).
#
#   usage: toggle.sh [toggle|open|close|roulette|cycleNext|cyclePrevious]

cmd="${1:-toggle}"
call() { qs -c wallpaper ipc call wallpaperCarousel "$cmd" >/dev/null 2>&1; }

call && exit 0
qs -c wallpaper -d >/dev/null 2>&1
for _ in $(seq 1 50); do
    sleep 0.1
    call && exit 0
done
echo "wallpaper: could not reach the carousel" >&2
exit 1
