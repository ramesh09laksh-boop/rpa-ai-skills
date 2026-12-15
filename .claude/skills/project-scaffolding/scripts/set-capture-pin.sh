#!/usr/bin/env bash
# Pin both UI Automation packages at the estate's capture version, for a project that has to
# capture selectors. Thin wrapper around set-capture-pin.ps1 - the logic lives there for the
# same reason preflight and validate-project do: one implementation, not two drifting ones.
#
# Usage:
#   ./set-capture-pin.sh <project-dir> [--role performer|dispatcher]
#                                      [--auto-restore | --restore]
#                                      [--force] [--dry-run] [--version <x.y.z>]
#
# THE PIN DOES NOT TAKE EFFECT UNTIL THE PACKAGES ARE RESTORED. A project.json saying [26.10.4]
# with the packages not installed behaves exactly like one that was never pinned -- `uip rpa uia`
# lists zero subcommands -- while looking fixed in the diff.
#
# --auto-restore works out whether the restore needs ASKING ABOUT AT ALL, and runs it when it
# does not. On Automation Suite the package feed is Orchestrator-hosted, so a restore is an
# AUTHENTICATED read -- it changes nothing, but it signs in -- which puts it on the ask-first list
# (AGENTS.md). But the question only arises in one of four cases:
#
#   every dependency already cached  RUN. Resolves from disk; contacts no feed
#   no Orchestrator feed configured  RUN. Authenticates to nothing
#   not signed in                    STOP. Do not attempt it -- it fails as "package not on the
#                                    feed", which is the wrong diagnosis
#   Orchestrator feed                ASK, ONCE, as a standing consent for this project, recorded
#                                    in Documentation/Progress.md. Recorded yes: run
#
# That consent covers PACKAGE RESTORES FOR THIS PROJECT ONLY -- never `uip login`, publishing,
# jobs or any Orchestrator change. See the security skill, references/orchestrator-assets.md.
#
# --restore means "I am telling you to, now" and skips the decision. PASSING IT IS THE ASKING.
#
# With neither, project.json is still edited -- that touches only the project's own files -- and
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
        --restore)      ARGS+=("-Restore");     shift ;;
        --auto-restore) ARGS+=("-AutoRestore"); shift ;;
        --progress-path)
            [ $# -ge 2 ] || { echo "error: --progress-path needs a value" >&2; exit 2; }
            ARGS+=("-ProgressPath" "$2")
            shift 2
            ;;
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
