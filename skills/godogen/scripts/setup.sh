#!/bin/sh
# Godogen skill: fetch/update the godogen source + its asset companion, probe prerequisites, and
# print status lines with GODOGEN=<path> last.
#
#   sh scripts/setup.sh          clone if missing, then report
#   sh scripts/setup.sh update   git-pull both checkouts, then report
#
# Environment:
#   GODOGEN_HOME      godogen source (default ~/godogen)
#   GODOGEN_ASSETS    godogen_assets checkout (default ~/godogen_assets)
#   GODOGEN_NO_ASSETS=1   skip the asset companion clone
set -e

REPO=${GODOGEN_REPO:-https://github.com/htdt/godogen.git}
ASSETS_REPO=${GODOGEN_ASSETS_REPO:-https://github.com/htdt/godogen_assets.git}
GODOGEN=${GODOGEN_HOME:-"$HOME/godogen"}
ASSETS=${GODOGEN_ASSETS:-"$HOME/godogen_assets"}
UPDATE=${1:-}

fetch() {
    dir=$1 url=$2
    if [ -d "$dir/.git" ]; then
        if [ "$UPDATE" = update ]; then
            git -C "$dir" pull --ff-only -q || echo "! update failed for $dir (kept local copy)" >&2
        fi
    elif [ -e "$dir" ]; then
        echo "! $dir exists but is not a git clone; leaving it untouched" >&2
    else
        echo "↓ cloning $url -> $dir" >&2
        git clone --depth 1 -q "$url" "$dir"
    fi
}

fetch "$GODOGEN" "$REPO"
[ -f "$GODOGEN/publish.sh" ] || { echo "! $GODOGEN is not a godogen checkout" >&2; exit 1; }

if [ -z "$GODOGEN_NO_ASSETS" ]; then
    fetch "$ASSETS" "$ASSETS_REPO"
fi

# Record the asset checkout in the source (git-ignored) only when local generation can actually
# run: publish.sh copies this path into the published asset-gen skill. No NVIDIA GPU -> no record
# -> published repos honestly use the paid APIs.
ASSETS_MODE=not-installed
if [ -f "$ASSETS/README.md" ] && [ -d "$ASSETS/bin" ]; then
    if command -v nvidia-smi >/dev/null 2>&1; then
        if [ -d "$ASSETS/deps" ] && [ -x "$ASSETS/bin/qwen-image" ] || [ -x "$HOME/.local/bin/qwen-image" ]; then
            echo "$ASSETS" >"$GODOGEN/.godogen_assets"
            ASSETS_MODE=local
        else
            ASSETS_MODE=docs-only   # cloned, but godogen_assets/setup.sh not run yet
        fi
    else
        ASSETS_MODE=paid-api        # no NVIDIA GPU on this machine
    fi
fi

# Prerequisite probe: engine toolchains and capture tooling.
probe() {
    label=$1 bin=$2 minver=${3:-}
    if path=$(command -v "$bin" 2>/dev/null); then
        ver=$("$bin" --version 2>/dev/null | head -1 | cut -c1-60)
        printf 'HAVE %-14s %s  %s\n' "$label" "$path" "$ver" >&2
    else
        printf 'MISS %-14s %s\n' "$label" "${minver:-needed for some engines}" >&2
    fi
}
probe godot godot "Godot 4 (godot / godot-gdscript)"
probe dotnet dotnet ".NET SDK (godot C#)"
probe cargo cargo "Rust (bevy)"
probe node node "22.12+ (babylon / threejs)"
probe chrome google-chrome "Chrome/Chromium for browser capture"
probe chromium chromium "Chrome/Chromium for browser capture"
probe ffmpeg ffmpeg "proof video capture"
probe blender blender "3D modeling fallback"
probe xvfb-run xvfb-run "headless desktop capture"
probe python3 python3 "3.10+"
command -v nvidia-smi >/dev/null 2>&1 && nvidia-smi --query-gpu=name,memory.total --format=csv,noheader >&2 || echo "MISS gpu            no NVIDIA GPU: local asset generation unavailable" >&2

echo "ASSETS_MODE=$ASSETS_MODE"
echo "ASSETS=$([ -f "$ASSETS/README.md" ] && echo "$ASSETS" || echo MISSING)"
echo "GODOGEN=$GODOGEN"
