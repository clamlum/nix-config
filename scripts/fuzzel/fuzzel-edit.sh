#!/usr/bin/env bash
set -euo pipefail

dir="${1:-$HOME}"

while true; do
    entries=$(
        printf '.\n'
        printf '..\n'
        printf '/\n'

        (find "$dir" -maxdepth 1 -mindepth 1 -type d -printf '%f/\n' 2>/dev/null || true) | sort

        (find "$dir" -maxdepth 1 -mindepth 1 -type l -printf '%f\n' 2>/dev/null || true) \
            | while IFS= read -r l; do
                if [ -d "$dir/$l" ]; then
                    echo "$l/"
                else
                    echo "$l"
                fi
            done | sort

        (find "$dir" -maxdepth 1 -mindepth 1 -type f -printf '%f\n' 2>/dev/null || true) | sort
    )

    if [[ "$dir" == "$HOME" ]]; then
        prompt_dir="~"
    elif [[ "$dir" == "$HOME/"* ]]; then
        # shellcheck disable=SC2088
        prompt_dir="~/${dir#"$HOME/"}"
    else
        prompt_dir="$dir"
    fi

    selected=$(
        printf '%s\n' "$entries" \
            | fuzzel --dmenu \
            --prompt="${prompt_dir} ❯ " \
            --placeholder='Select file or folder' \
            --lines=10 \
            --width=50
    ) || exit 0

    if [[ "$selected" == "." ]]; then
            zeditor "$dir"
            exit 0
    elif [[ "$selected" == ".." ]]; then
            dir="$(dirname "$dir")"
            continue
    elif [[ "$selected" == "/" ]]; then
            dir="/"
            continue
    elif [[ "$selected" == */ ]]; then
            base="${dir%/}"
            dir="$base/${selected%/}"
    else
            base="${dir%/}"
            zeditor "$base/$selected"
            exit 0
    fi
done
