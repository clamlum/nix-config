#!/usr/bin/env bash
set -euo pipefail

FLAKE_DIR="${1:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"
MANIFEST_DIR="$FLAKE_DIR/resources/manifests"
TARGET="${2:-all}"

mkdir -p "$MANIFEST_DIR"

fetch_manifest() {
    local url="$1"
    local dest="$2"
    local tmp
    tmp="$(mktemp "$dest.tmp.XXXXXX")"
    trap 'rm -f "$tmp"' RETURN
    curl -fsSL -H "Accept: application/json" "$url" -o "$tmp"
    mv -f "$tmp" "$dest"
    trap - RETURN
}

update_kopuz() {
    echo "==> Fetching Kopuz nightly Darwin manifest"
    local dest="$MANIFEST_DIR/kopuz-releases.json"
    local tmp
    tmp="$(mktemp "$dest.tmp.XXXXXX")"
    trap 'rm -f "$tmp"' RETURN
    curl -fsSL -H "Accept: application/json" \
        "https://api.github.com/repos/Kopuz-org/kopuz/releases?per_page=10" \
        | python3 -c '
import json, sys

releases = json.load(sys.stdin)
for rel in releases:
    for asset in rel.get("assets", []):
        name = asset.get("name", "")
        if name.startswith("Kopuz-Nightly_") and name.endswith("_aarch64.dmg"):
            digest = asset.get("digest") or ""
            if not digest.startswith("sha256:"):
                sys.exit(f"kopuz: missing sha256 digest on {name}")
            out = {
                "version": rel["tag_name"].removeprefix("v"),
                "url": asset["browser_download_url"],
                "sha256": digest.removeprefix("sha256:"),
            }
            json.dump(out, sys.stdout, indent=2)
            sys.stdout.write("\n")
            sys.exit(0)

sys.exit("kopuz: no Kopuz-Nightly_*_aarch64.dmg asset found")
' > "$tmp"
    mv -f "$tmp" "$dest"
    trap - RETURN
}

update_discord_phoenix() {
    echo "==> Fetching Discord Phoenix manifests (x64 & arm64)"
    fetch_manifest \
        "https://updates.discord.com/distributions/phoenix/manifests/latest?platform=linux&arch=x64&channel=development" \
        "$MANIFEST_DIR/discord-phoenix-x64.json"
    fetch_manifest \
        "https://updates.discord.com/distributions/phoenix/manifests/latest?platform=linux&arch=arm64&channel=development" \
        "$MANIFEST_DIR/discord-phoenix-arm64.json"
}

case "$TARGET" in
    all)
        update_kopuz
        update_discord_phoenix
        ;;
    kopuz|kopuz-releases)
        update_kopuz
        ;;
    discord-phoenix|discord-phoenix-manifest-x64|discord-phoenix-manifest-arm64)
        update_discord_phoenix
        ;;
    missing)
        [[ -s "$MANIFEST_DIR/kopuz-releases.json" ]] || update_kopuz
        if [[ ! -s "$MANIFEST_DIR/discord-phoenix-x64.json" || ! -s "$MANIFEST_DIR/discord-phoenix-arm64.json" ]]; then
            update_discord_phoenix
        fi
        ;;
    *)
        echo "Usage: $(basename "$0") [FLAKE_DIR] [all|kopuz|discord-phoenix|missing]" >&2
        exit 2
        ;;
esac
