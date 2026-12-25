#!/usr/bin/env bash
set -euo pipefail

usage() {
    cat <<EOF
Usage:
  $(basename "$0") [OPTIONS]
  $(basename "$0") [OPTIONS] -i INPUT [INPUT ...]

Description:
  Rebuild this Nix system, optionally updating the flake or selected flake inputs first.

Arguments:
  INPUT           Flake input to update when -i is passed.

Options:
  -u              Update the entire flake ('git pull' + 'nix flake update') before rebuilding.
  -i              Update only the specified trailing INPUT arguments before rebuilding.
  -g              Run garbage collection after rebuilding.
  -f FLAKE        Override the flake path (default: $HOME/nix-config).
  -a ACTION       Rebuild action to run (default: switch).
  -o OUTPUT       Override flake output (default: current hostname).
  --help          Show this help and exit.

Notes:
  - '-u' and '-i' are mutually exclusive.
  - INPUT arguments are only valid when '-i' is passed.
  - Options must come before INPUT arguments.

Examples:
  $(basename "$0")
  $(basename "$0") -u
  $(basename "$0") -a switch -g
  $(basename "$0") -i nixpkgs home-manager
  $(basename "$0") -a switch -o desktop -i nixpkgs home-manager
EOF
}

for arg in "$@"; do
    if [[ "$arg" == "--help" ]]; then
        usage
        exit 0
    fi
done

UPGRADE=0
UPDATE_INPUTS=0
GC=0
FLAKE="$HOME/nix-config"
ACTION="switch"
OUTPUT=$(hostname -s)

while getopts ":huigf:a:o:" opt; do
    case "$opt" in
        h)
            usage
            exit 0
            ;;
        u) UPGRADE=1 ;;
        i) UPDATE_INPUTS=1 ;;
        g) GC=1 ;;
        f) FLAKE="$OPTARG" ;;
        a) ACTION="$OPTARG" ;;
        o) OUTPUT="$OPTARG" ;;
        :)
            echo "Error: -$OPTARG requires an argument"
            usage
            exit 2
            ;;
        \?)
            echo "Unknown flag: -$OPTARG"
            usage
            exit 2
            ;;
    esac
done
shift $((OPTIND - 1))
INPUTS=("$@")

if [[ "$UPGRADE" -eq 1 && "$UPDATE_INPUTS" -eq 1 ]]; then
    echo "Error: -u and -i are mutually exclusive"
    usage
    exit 2
fi

if [[ "$UPDATE_INPUTS" -eq 1 && ${#INPUTS[@]} -eq 0 ]]; then
    echo "Error: -i requires at least one input"
    usage
    exit 2
fi

if [[ "$UPDATE_INPUTS" -eq 0 && ${#INPUTS[@]} -gt 0 ]]; then
    echo "Error: input arguments require -i"
    usage
    exit 2
fi

SUBMODULES=(eac)

if [[ "$UPGRADE" -eq 1 ]]; then
    echo "==> Pulling latest changes in $FLAKE"
    git -C "$FLAKE" pull --ff-only || git -C "$FLAKE" pull
    git -C "$FLAKE" submodule update --init --recursive
    for sub in "${SUBMODULES[@]}"; do
        if [[ -f "$FLAKE/$sub/flake.nix" ]]; then
            echo "==> Updating flake.lock in $sub"
            nix flake update --flake "$FLAKE/$sub"
        fi
    done
    bash "$FLAKE/scripts/update-manifests.sh" "$FLAKE" all
else
    bash "$FLAKE/scripts/update-manifests.sh" "$FLAKE" missing
fi


if [[ "$(uname -s)" == "Darwin" ]]; then
    COMMAND=(nh darwin)
else
    COMMAND=(nh os)
fi

echo "Using output: $OUTPUT"

NH_ARGS=()
if [[ "$UPGRADE" -eq 1 ]]; then
    NH_ARGS+=(-u)
elif [[ "$UPDATE_INPUTS" -eq 1 ]]; then
    for input in "${INPUTS[@]}"; do
        case "$input" in
            kopuz|kopuz-releases)
                bash "$FLAKE/scripts/update-manifests.sh" "$FLAKE" kopuz
                if [[ "$input" == "kopuz" ]]; then
                    NH_ARGS+=(-U "$input")
                fi
                continue
                ;;
            discord-phoenix|discord-phoenix-patcher)
                bash "$FLAKE/scripts/update-manifests.sh" "$FLAKE" discord-phoenix
                if [[ "$input" == "discord-phoenix-patcher" ]]; then
                    NH_ARGS+=(-U "$input")
                fi
                continue
                ;;
        esac
        if [[ -f "$FLAKE/$input/flake.nix" ]]; then
            echo "==> Updating flake.lock in $input"
            nix flake update --flake "$FLAKE/$input"
        fi
        NH_ARGS+=(-U "$input")
    done
fi

rebuild_start=$(date +%s)

FLAKE_REF="$FLAKE"
if [[ "$FLAKE_REF" != *"?"* ]]; then
    FLAKE_REF="${FLAKE_REF}?submodules=1"
fi

run_rebuild() {
    "${COMMAND[@]}" "$ACTION" "$FLAKE_REF" -H "$OUTPUT" "${NH_ARGS[@]}"
}

if run_rebuild; then
    rebuild_elapsed=$(( $(date +%s) - rebuild_start ))
    echo "==> Rebuild/$ACTION complete in $(( rebuild_elapsed / 60 ))m $(( rebuild_elapsed % 60 ))s"
else
    echo "Error: ${COMMAND[*]} failed"
    exit 1
fi

if [[ "$GC" -eq 1 ]]; then
    echo "==> Running garbage collection"
    nh clean all -q
    echo "==> Garbage collection complete"
fi
