#!/usr/bin/env bash
# Usage: layout-notify.sh toggle|current|scrolling|dwindle|master|stacking [quiet]
# Changes the layout for ALL workspaces by editing layout.toml.

file="${XDG_CONFIG_HOME:-$HOME/.config}/umbriel/modules/layout.toml"
section='/^\[layout\]/,/^\[layout\./'   # only touch the [layout] table

current=$(sed -n "$section s/^mode *= *\"\([a-z]*\)\".*/\1/p" "$file")
if [[ -z $current ]]; then
    notify-send -a Umbriel "Layout not changed" "No mode line under [layout] in layout.toml"
    exit 1
fi

target=${1:-toggle}
if [[ $target == current ]]; then
    echo "$current"
    exit 0
fi
if [[ $target == toggle ]]; then
    case $current in
        scrolling) target=dwindle ;;
        dwindle)   target=master ;;
        *)         target=scrolling ;;
    esac
fi

case $target in
    master)    title="You are a master now";  body="Every workspace now answers to you." ;;
    dwindle)   title="Dwindle mode engaged";  body="Dividing all space with discipline." ;;
    scrolling) title="Back to the scroll";    body="Infinite room, everywhere." ;;
    stacking)  title="Free to float";         body="Windows go wherever you put them." ;;
    *)         echo "Unknown layout: $target" >&2; exit 1 ;;
esac

# Saving the file makes Umbriel reload it.
sed -i "$section s/^mode *=.*/mode = \"$target\"/" "$file"
[[ $2 == quiet ]] || notify-send -a Umbriel -t 2000 "$title" "$body"
