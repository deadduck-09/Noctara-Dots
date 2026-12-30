#!/usr/bin/env bash
# Animation preset menu for Umbriel.
# Every .toml file in $DIR/anim-presets is a menu entry.
# Usage: anim-menu.sh            open the menu
#        anim-menu.sh <name>     apply a preset
#        anim-menu.sh default    return to your own animation settings
set -u

DIR="${XDG_CONFIG_HOME:-$HOME/.config}/umbriel"
OUT="$DIR/modules/anim_preset.toml"
FADE="$DIR/modules/anim_crossfade.glsl"
PRESETS="$DIR/anim-presets"
STATE="$DIR/.anim-current"

note() { command -v notify-send >/dev/null && notify-send "Animations" "$1"; echo "$1"; }

pick() {
    if command -v noctalia >/dev/null; then noctalia dmenu -p "Animation"
    elif command -v fuzzel >/dev/null; then fuzzel --dmenu --prompt "Animation: "
    elif command -v rofi >/dev/null; then rofi -dmenu -i -p "Animation"
    elif command -v wofi >/dev/null; then wofi --dmenu -p "Animation"
    else note "Install fuzzel, rofi or wofi for the menu" >&2; return 1
    fi
}

# The preset in use: saved name, else whichever file matches the active one.
current() {
    if [ -f "$STATE" ]; then cat "$STATE"; return; fi
    for f in "$PRESETS"/*.toml; do
        if cmp -s "$f" "$OUT"; then f=${f##*/}; echo "${f%.toml}"; return; fi
    done
    echo default
}

# One line per workspace: id|output|index|layout|focused
workspaces() {
    umbriel workspaces --json 2>/dev/null | jq -r '
        (if type == "array" then . else (.ok // .data) end)
        | .[] | "\(.id)|\(.output)|\(.index // "")|\(.layout)|\(.focused)"'
}

# A reload can change back the layout, this saves it first.
restore_layouts() { # <snapshot taken before the change>
    local now id out idx layout focused home_out="" home_idx="" moved=""
    sleep 0.4
    now=$(workspaces)
    changed() { ! grep -qF "$1|$2|$3|$4|" <<<"$now"; }

    # Focused workspace first, without switching anywhere.
    while IFS='|' read -r id out idx layout focused; do
        [ "$focused" = true ] || continue
        home_out=$out home_idx=$idx
        changed "$id" "$out" "$idx" "$layout" &&
            umbriel msg workspace-set-layout "$layout" </dev/null >/dev/null
    done <<<"$1"

    # Then the others on the same monitor, visiting each one.
    while IFS='|' read -r id out idx layout focused; do
        [ "$focused" != true ] && [ "$out" = "$home_out" ] && [ -n "$idx" ] || continue
        changed "$id" "$out" "$idx" "$layout" || continue
        umbriel msg workspace-switch --index "$idx" </dev/null >/dev/null &&
            umbriel msg workspace-set-layout "$layout" </dev/null >/dev/null
        moved=1
    done <<<"$1"

    [ -n "$moved" ] && [ -n "$home_idx" ] &&
        umbriel msg workspace-switch --index "$home_idx" </dev/null >/dev/null
}

choice="${1:-}"
if [ -z "$choice" ]; then
    shopt -s nullglob
    active=$(current)
    names=(default)
    for f in "$PRESETS"/*.toml; do
        f=${f##*/}; [ "$f" = default.toml ] || names+=("${f%.toml}")
    done
    for i in "${!names[@]}"; do
        [ "${names[$i]}" = "$active" ] && names[$i]="✓ ${names[$i]}"
    done
    choice=$(printf '%s\n' "${names[@]}" | pick) || exit 0
    choice=${choice#✓ }
fi
[ "$choice" = recover ] && choice=default
[ -n "$choice" ] || exit 0
if [ "$choice" != default ] && [ ! -f "$PRESETS/$choice.toml" ]; then
    note "Unknown preset: $choice"; exit 1
fi

mkdir -p "$DIR/modules"
cat > "$FADE" <<'GLSL'
vec4 animation(vec2 uv) {
    return mix(umbriel_sample(uv), umbriel_sample_incoming(uv), umbriel_clamped_progress);
}
GLSL

layouts=$(workspaces)
backup=$(mktemp)
[ -f "$OUT" ] && cp "$OUT" "$backup"

if [ "$choice" = default ]; then
    echo "# No preset active: your own animation settings apply." > "$OUT"
else
    cp "$PRESETS/$choice.toml" "$OUT"
fi

if ! result=$(umbriel config validate 2>&1); then
    cp "$backup" "$OUT"
    restore_layouts "$layouts"
    note "Not applied: $(echo "$result" | head -n 4)"
    rm -f "$backup"; exit 1
fi
rm -f "$backup"
umbriel msg config-reload >/dev/null
echo "$choice" > "$STATE"
restore_layouts "$layouts"

if grep -qE '^\s*\[animation' "$DIR/config.toml" 2>/dev/null; then
    note "config.toml has [animation] settings that override presets. Move them to a module."
else
    note "Applied: $choice"
fi
