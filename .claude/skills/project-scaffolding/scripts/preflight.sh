#!/usr/bin/env bash
# Environment preflight for a UC build. Thin wrapper around preflight.ps1 - the checks live
# there for the same reason validate-project does: one implementation, not two drifting ones.
#
# Usage:
#   ./preflight.sh [<project-dir>] [--skip-capture] [--skip-feed-check]
#                  [--studio-path <path>] [--robot-path <path>]
#
# --studio-path / --robot-path point at UiPath.Studio.exe / UiRobot.exe, or at a folder to search
# for them. Normally unnecessary -- the discovery behind section 5 asks the machine (a running
# process, the Robot service, the registry, then the known layouts) rather than guessing. To
# answer once for the whole PC instead of per invocation, set UIPATH_STUDIO_PATH /
# UIPATH_ROBOT_PATH in the environment; every script and session picks those up.
#
# NOTE: `--studio-dir` is a `uip rpa` flag and is NOT accepted here. preflight used to name it in
# a fix hint, which sent people looking for a parameter this script never had.
#
# --skip-feed-check skips the `uip rpa restore` probe. On Automation Suite the package feed is
# Orchestrator-hosted, so that restore is an AUTHENTICATED read -- it changes nothing, but it
# signs in. See AGENTS.md, "Ask before anything that authenticates to, or changes,
# Orchestrator".
#
# There is no --folder-path here on purpose: the Orchestrator readiness checks run `uip or ...`
# commands, and those are asked for deliberately via the .ps1's -FolderPath rather than reached
# through a convenience wrapper.
#
# Exit code 0 when nothing is blocking, 1 otherwise.

set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PS1_SCRIPT="$HERE/preflight.ps1"

if [ ! -f "$PS1_SCRIPT" ]; then
    echo "error: $PS1_SCRIPT not found." >&2
    exit 2
fi

PWSH="$(command -v pwsh || true)"
if [ -z "$PWSH" ]; then
    cat >&2 <<'EOF'
error: pwsh (PowerShell 7+) is not on PATH.

  PowerShell 7 is itself one of the things preflight checks for, so this message is
  the first finding. Install it:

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
        --skip-capture)    ARGS+=("-SkipCapture") ;;
        --skip-feed-check) ARGS+=("-SkipFeedCheck") ;;
        # These take a value, so the loop consumes two arguments. That is why this is a `while`
        # over "$@" rather than the `for` it used to be.
        --studio-path)
            [ $# -ge 2 ] || { echo "error: --studio-path needs a path" >&2; exit 2; }
            ARGS+=("-StudioPath" "$2"); shift ;;
        --robot-path)
            [ $# -ge 2 ] || { echo "error: --robot-path needs a path" >&2; exit 2; }
            ARGS+=("-RobotPath" "$2"); shift ;;
        -*) echo "error: unknown option '$1'" >&2; exit 2 ;;
        *)  PROJECT="$1" ;;
    esac
    shift
done

if [ -n "$PROJECT" ]; then
    ARGS+=("-ProjectPath" "$PROJECT")
fi

# -NoProfile is not optional. A user PowerShell profile that prompts or loads slowly makes this
# script appear to hang with no output at all - which is exactly the class of confusing
# environment failure preflight exists to prevent.
exec "$PWSH" -NoProfile -File "$PS1_SCRIPT" ${ARGS[@]+"${ARGS[@]}"}
