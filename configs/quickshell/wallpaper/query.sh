#!/bin/sh
# Asks the compositor which output has focus and Noctalia which wallpaper is on
# each output. Called by shell.qml right before the carousel opens.
#
#   usage:  query.sh <output-name>...
#   prints: FOCUS <hypr|niri|sway> <json>     (one line, only if detectable)
#           WP <output|-> <path>              ("-" = Noctalia's default wallpaper)

if [ -n "$HYPRLAND_INSTANCE_SIGNATURE" ] && command -v hyprctl >/dev/null 2>&1; then
    printf 'FOCUS hypr %s\n' "$(hyprctl monitors -j 2>/dev/null | tr -d '\n')"
elif [ -n "$NIRI_SOCKET" ] && command -v niri >/dev/null 2>&1; then
    printf 'FOCUS niri %s\n' "$(niri msg --json focused-output 2>/dev/null | tr -d '\n')"
elif [ -n "$SWAYSOCK" ] && command -v swaymsg >/dev/null 2>&1; then
    printf 'FOCUS sway %s\n' "$(swaymsg -t get_outputs -r 2>/dev/null | tr -d '\n')"
fi

printf 'WP - %s\n' "$(noctalia msg wallpaper-get 2>/dev/null)"
for output in "$@"; do
    printf 'WP %s %s\n' "$output" "$(noctalia msg wallpaper-get "$output" 2>/dev/null)"
done
