#!/bin/sh
# Heretic skill: install the `heretic` CLI into an isolated venv and print HERETIC=<path> on the last line.
#
#   sh scripts/setup.sh          install if missing, then print HERETIC=<path>
#   sh scripts/setup.sh update   force an upgrade of the installed package
#
# Environment:
#   HERETIC_PREFIX   where the venv lives (default: ~/.local/share/heretic-skill)
#   PYTHON           python interpreter to use (default: newest of 3.12/3.11/3.13/system python3)
#   HERETIC_SOURCE   where to install from (default: git master — 2.x plugin config + non-interactive
#                    flags; the PyPI release lags behind). Use "pypi" for the stable PyPI package,
#                    or any pip requirement spec (e.g. "git+<url>@<ref>" to pin a commit)
#   HERETIC_PIP_ARGS extra args for pip (e.g. a mirror index URL)
#
# Needs Python 3.10+. PyTorch: full CUDA wheels when nvidia-smi exists, CPU wheels otherwise.
set -e

PREFIX=${HERETIC_PREFIX:-"$HOME/.local/share/heretic-skill"}
VENV="$PREFIX/venv"
VPY="$VENV/bin/python"
UPDATE=${1:-}

# 1. Choose an interpreter Heretic supports (3.10–3.13; 3.14 wheels are still scarce).
if [ -z "$PYTHON" ]; then
    for cand in python3.13 python3.12 python3.11; do
        command -v "$cand" >/dev/null 2>&1 && PYTHON=$cand && break
    done
fi

# 2. Create the venv (uv downloads a supported interpreter if the system one is unusable).
if [ ! -x "$VPY" ]; then
    mkdir -p "$PREFIX"
    if command -v uv >/dev/null 2>&1; then
        if [ -n "$PYTHON" ]; then
            uv venv "$VENV" --python "$PYTHON"
        else
            # No supported system interpreter: let uv fetch one (downloads may be set to manual).
            uv venv "$VENV" --python 3.12 2>/dev/null || {
                uv python install 3.12 && uv venv "$VENV" --python 3.12
            }
        fi
    else
        [ -n "$PYTHON" ] || PYTHON=python3
        "$PYTHON" -m venv "$VENV"
    fi
fi

# 3. Install/upgrade.
if [ ! -x "$VENV/bin/heretic" ] || [ "$UPDATE" = update ]; then
    if command -v uv >/dev/null 2>&1; then
        pip() { uv pip install --python "$VPY" -q "$@"; }
    else
        pip() { "$VPY" -m pip install -q "$@"; }
    fi

    # CPU-only box? Install CPU wheels first so we don't pull ~3 GB of CUDA libraries.
    if ! command -v nvidia-smi >/dev/null 2>&1; then
        pip torch torchvision --index-url https://download.pytorch.org/whl/cpu || true
    fi
    case "${HERETIC_SOURCE:-git}" in
        pypi) PKG=heretic-llm ;;
        git) PKG='git+https://github.com/p-e-w/heretic.git' ;;
        *) PKG=$HERETIC_SOURCE ;;
    esac
    pip -U "$PKG" $HERETIC_PIP_ARGS || {
        echo "! install failed" >&2
        exit 1
    }
fi

# 4. Report.
if [ -x "$VENV/bin/heretic" ]; then
    echo "HERETIC=$VENV/bin/heretic"
else
    echo "! heretic binary not found in $VENV/bin" >&2
    exit 1
fi
