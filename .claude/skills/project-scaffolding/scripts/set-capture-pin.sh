#!/usr/bin/env bash
# Pin both UI Automation packages at the estate's capture version, for a project that has to
# capture selectors. Thin wrapper around set-capture-pin.ps1 - the logic lives there for the
# same reason preflight and validate-project do: one implementation, not two drifting ones.
#
# Usage:
#   ./set-capture-pin.sh <project-dir> [--role performer|dispatcher] [--restore]
#                                      [--force] [--dry-run] [--version <x.y.z>]
#
# --restore also runs `uip rpa restore` and re-runs the capture smoke test. It is opt-in: on
# Automation Suite the package feed is Orchestrator-hosted, so that restore is an AUTHENTICATED
# read -- it changes nothing, but it signs in. PASSING THE FLAG IS THE ASKING. See AGENTS.md,
# "Ask before anything that authenticates to, or changes, Orchestrator".
#
# Without it, project.json is still edited -- that touches only the project's own files -- and
# the restore is reported as outstanding.
#
# Exit code 0 when the project is correctly pinned or deliberately skipped, 1 otherwise.

set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PS1_SCRIPT="$HERE/set-capture-pin.ps1"

if [ ! -f "$PS1_SCRIPT" ]; then
    echo "error: $PS1_SCRIPT not found." >&2
    exit 2
fi

PWSH="$(command -v pwsh || true)"
if [ -z "$PWSH" ]; then
    cat >&2 <<'EOF'
error: pwsh (PowerShell 7+) is not on PATH.

    Windows   winget install --id Microsoft.PowerShell
    macOS     brew install --cask powershell
    Linux     https://learn.microsoft.com/powershell/scripting/install/installing-powershell-on-linux
EOF
    exit 2
fi

ARGS=()
PROJECT=""
while [ $# -gt 0 ]; do
    case "$1" in
        --role)
            [ $# -ge 2 ] || { echo "error: --role needs a value" >&2; exit 2; }
            case "$2" in
                performer|Performer)   ARGS+=("-Role" "Performer") ;;
                dispatcher|Dispatcher) ARGS+=("-Role" "Dispatcher") ;;
                auto)                  ARGS+=("-Role" "auto") ;;
                *) echo "error: --role takes performer, dispatcher or auto" >&2; exit 2 ;;
            esac
            shift 2
            ;;
        --version)
            [ $# -ge 2 ] || { echo "error: --version needs a value" >&2; exit 2; }
            ARGS+=("-Version" "$2")
            shift 2
            ;;
        --restore) ARGS+=("-Restore"); shift ;;
        --force)   ARGS+=("-Force");   shift ;;
        --dry-run) ARGS+=("-DryRun");  shift ;;
        -h|--help)
            # The header comment IS the help, down to the first line that is not one. A fixed
            # line range drifts the moment a paragraph is added.
            awk 'NR>1 && /^#/ { sub(/^# ?/, ""); print; next } NR>1 { exit }' "${BASH_SOURCE[0]}"
            exit 0
            ;;
        -*) echo "error: unknown option '$1'" >&2; exit 2 ;;
        *)  PROJECT="$1"; shift ;;
    esac
done

if [ -z "$PROJECT" ]; then
    echo "error: give the project folder (the one holding project.json)." >&2
    exit 2
fi

# -NoProfile is not optional: a user PowerShell profile that prompts or loads slowly makes this
# look like it has hung, with no output at all.
exec "$PWSH" -NoProfile -File "$PS1_SCRIPT" -ProjectPath "$PROJECT" ${ARGS[@]+"${ARGS[@]}"}
