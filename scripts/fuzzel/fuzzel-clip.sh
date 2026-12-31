#!/usr/bin/env bash
set -euo pipefail

mode="copy"
case "${1:-}" in
    "")
        ;;
    --delete|-d)
        mode="delete"
        ;;
    --clear|--wipe)
        cliphist wipe
        exit 0
        ;;
    *)
        echo "Usage: $(basename "$0") [--delete|--clear]" >&2
        exit 2
        ;;
esac

entries="$(cliphist list || true)"
if [ -z "$entries" ]; then
    exit 0
fi

if [ "$mode" = "delete" ]; then
    prompt="clip delete ❯ "
    placeholder="Select entry to delete"
else
    prompt="clip ❯ "
    placeholder="Search clipboard…"
fi

selected="$(
    printf '%s\n' "$entries" \
        | fuzzel --dmenu \
            --with-nth 2 \
            --prompt="$prompt" \
            --placeholder="$placeholder" \
            --lines=10 \
            --width=60
)" || exit 0

if [ -z "$selected" ]; then
    exit 0
fi

if [ "$mode" = "delete" ]; then
    printf '%s\n' "$selected" | cliphist delete
else
    printf '%s\n' "$selected" | cliphist decode | wl-copy
fi
