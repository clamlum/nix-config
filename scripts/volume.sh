#!/usr/bin/env bash

set -euo pipefail

OPERATION="${1:-}"

if [[ -z "$OPERATION" ]]; then
    echo "usage: $0 [+|-]" >&2
    exit 2
fi

playerctl volume 0.05"$OPERATION"
