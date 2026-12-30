#!/usr/bin/env bash
# One tiled window = full width. A second one makes them half and half.
# After that, normal scrolling. Needs jq.

declare -A prev
declare -A known   # windows already seen

# window-set-primary-extent acts on the focused window only,
# so focus the target, resize it, then give focus back.
resize() { # <window-id> <fraction>
    local back
    back=$(umbriel focused-window --json 2>/dev/null | jq -r '.id // empty')
    if [[ $back != "$1" ]]; then
        umbriel msg window-focus "$1" </dev/null || return
    fi
    umbriel msg window-set-primary-extent "$2" </dev/null
    if [[ -n $back && $back != "$1" ]]; then
        umbriel msg window-focus "$back" </dev/null
    fi
}

while read -r line; do
    declare -A seen=()

    while IFS=$'\t' read -r ws new visible ids; do
        seen[$ws]=1
        old=${prev[$ws]:-0}
        [[ $old == "$new" ]] && continue
        # Hidden workspace: handle it when you switch there.
        [[ $visible == true ]] || continue

        if (( new == 1 )); then
            resize "$ids" 1.0
        elif (( old == 1 )); then
            # A brand-new window already opens at 0.5, so skip it.
            for id in $ids; do
                [[ -n ${known[$id]} ]] && resize "$id" 0.5
            done
        fi
        prev[$ws]=$new
    done < <(jq -r '
        [ .data[] | select(
            (.floating | not) and (.minimized | not)
            and ((.scratchpad // "") | tostring | . == "" or . == "false")) ]
        | group_by("\(.output)/\(.workspace)")[]
        | ["\(.[0].output)/\(.[0].workspace)", length,
           any(.[]; .visible), (map(.id) | join(" "))]
        | @tsv' <<<"$line")

    # Forget workspaces that are now empty.
    for ws in "${!prev[@]}"; do
        [[ -n ${seen[$ws]} ]] || unset "prev[$ws]"
    done
    unset seen
    for id in $(jq -r '.data[].id' <<<"$line"); do known[$id]=1; done
done < <(umbriel subscribe windows)
