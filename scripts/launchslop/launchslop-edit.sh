#!/usr/bin/env bash
set -euo pipefail
shopt -s nullglob dotglob

MENU_CLI="${MENU_CLI:-menu-cli}"
dir="${1:-$HOME}"
dir="${dir%/}"
if [[ -z "$dir" ]]; then
    dir="/"
fi

open_in_zed() {
    if command -v zeditor >/dev/null 2>&1; then
        zeditor "$1"
    elif command -v zed >/dev/null 2>&1; then
        zed "$1"
    else
        open -a Zed "$1"
    fi
}

while true; do
    dirs=()
    links=()
    files=()

    base="${dir%/}"
    for path in "$base"/*; do
        name="${path##*/}"
        if [[ -L "$path" ]]; then
            if [[ -d "$path" ]]; then
                links+=("$name/")
            else
                links+=("$name")
            fi
        elif [[ -d "$path" ]]; then
            dirs+=("$name/")
        elif [[ -f "$path" ]]; then
            files+=("$name")
        fi
    done

    entries=$(
        printf '.\n..\n/\n'
        if (( ${#dirs[@]} > 0 )); then
            printf '%s\n' "${dirs[@]}" | sort
        fi
        if (( ${#links[@]} > 0 )); then
            printf '%s\n' "${links[@]}" | sort
        fi
        if (( ${#files[@]} > 0 )); then
            printf '%s\n' "${files[@]}" | sort
        fi
    )

    if [[ "$dir" == "$HOME" ]]; then
        display_dir="~"
    elif [[ "$dir" == "$HOME/"* ]]; then
        display_dir="~${dir#"$HOME"}"
    else
        display_dir="$dir"
    fi

    selected=$(
        printf '%s\n' "$entries" \
            | "$MENU_CLI" \
                --prompt="${display_dir} ❯ " \
                --placeholder='Select file or folder' \
                --lines=10 \
                --width=50
    ) || {
        rc=$?
        [[ $rc -eq 1 ]] && exit 0
        exit "$rc"
    }

    if [[ "$selected" == "." ]]; then
        open_in_zed "$dir"
        exit 0
    elif [[ "$selected" == ".." ]]; then
        dir="$(dirname "$dir")"
    elif [[ "$selected" == "/" ]]; then
        dir="/"
    elif [[ "$selected" == */ ]]; then
        dir="${base}/${selected%/}"
    else
        open_in_zed "${base}/${selected}"
        exit 0
    fi
done
