#!/usr/bin/env bash
# Pick an Umbriel layout in Noctalia's launcher.
# Keep layout-notify.sh in the same folder.
switch="$(dirname "$(readlink -f "$0")")/layout-notify.sh"

choice=$(printf '%s\t%s\n' \
    Scrolling "A row that moves along" \
    Dwindle   "Splits the space again and again" \
    Master    "Main and a stack" \
    Stacking  "Floating and overlapping" |
    noctalia dmenu -p "Layout") || exit 0

mode=${choice%%$'\t'*}
exec bash "$switch" "${mode,,}"
