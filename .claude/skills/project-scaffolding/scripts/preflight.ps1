#Requires -Version 7.0
<#
.SYNOPSIS
    Checks the environment before a UC build starts, and prints a one-line fix per failure.

.DESCRIPTION
    On a real build run, environment problems cost more time than the automation logic did:
    an unauthenticated git, a UIAutomation version mismatch that makes `uip rpa uia` list zero
    subcommands, a Studio that was never started, a feed the libraries are not on. Each one
    surfaces later as a confusing error about something else.

    This fails early instead, in plain words. It changes nothing - every finding comes with the
    command that fixes it.

    Checks that need a project (the UIAutomation pin, the library feed) are skipped with a note
    when -ProjectPath is not given.

.PARAMETER ProjectPath
    A UC project folder (the one holding project.json). Enables the project-specific checks.

.PARAMETER SkipCapture
    Skip the capture smoke test, which needs a project with matching UIAutomation packages.

.PARAMETER FolderPath
    Orchestrator folder path (e.g. "Modern/RAP-Demo"). Checks the folder, process, assets and
    queue an end-to-end run needs. This estate is Automation Suite, so `uip login` must have
    been pointed at its host with --authority. Most robot-side prerequisites are NOT scriptable
    from a developer machine - see standards/references/end-to-end-run.md Part 1.

.OUTPUTS
    One line per check. Exit code 0 when nothing is blocking, 1 otherwise.

.EXAMPLE
    pwsh -File preflight.ps1
    pwsh -File preflight.ps1 -ProjectPath ./UC99_Something
#>
[CmdletBinding()]
param(
    [string] $ProjectPath,
    [switch] $SkipCapture,

    # An Orchestrator folder path, e.g. "Modern/RAP-Demo". Enables the L4 readiness checks:
    # does the folder exist, and does it hold a process, the Assets-sheet assets and the queue.
    # Needs `uip login` against the Automation Suite host first.
    #
    # Those checks are `uip or ...` commands, which authenticate to Orchestrator. Passing this
    # switch IS the consent for them - see AGENTS.md, "Ask before anything that authenticates
    # to, or changes, Orchestrator". Omitted, they are skipped.
    [string] $FolderPath,

    # Skip the library-feed check, which runs `uip rpa restore`. On Automation Suite the package
    # feed is Orchestrator-hosted, so that restore is an AUTHENTICATED read - it changes
    # nothing, but it signs in. Use this on a machine where that is not wanted, or where the
    # feed is known good and the restore is just slow.
    [switch] $SkipFeedCheck,

    # Where UiPath Studio / UiRobot are, when they are somewhere this script would not look.
    # Either the executable or a folder to search. Normally unnecessary: the discovery below
    # asks the machine rather than guessing, including a running process, the Robot service and
    # the registry. Set UIPATH_STUDIO_PATH / UIPATH_ROBOT_PATH instead to answer once per PC.
    [string] $StudioPath,
    [string] $RobotPath
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Continue'

$script:Blocking = 0
$script:Warned = 0
$script:StudioHasProject = $false
$script:StudioVersion = $null  # printed next to the capture pin: the pin was verified on 26.x
$script:AssetKeys = @()      # Assets-sheet row names, if we can read them
$script:QueueName = $null    # configured OrchestratorQueueName, if we can read it

# Tool discovery lives in its own file so preflight, report-execution-log and anything else that
# needs a path all ask the same question the same way. Dot-sourced: the functions are used here,
# and the file's own report is not.
#
# AND THEN THE PARAMETERS ARE PUT BACK, which is not optional.
#
# `find-uipath-tools.ps1` has its own `param()` block declaring -ProjectPath, -StudioPath and
# -RobotPath. Dot-sourcing runs that block IN THIS SCOPE, which re-declares those three variables
# and BLANKS them. The first run of this against a real project reported
# "SKIP project.json checks - no -ProjectPath given" on an invocation that passed -ProjectPath:
# every project check silently disabled, and -StudioPath / -RobotPath silently ignored, on a
# script whose whole job is to not report things falsely.
#
# $PSBoundParameters survives the dot-source (verified), so it is the source of truth for what
# the caller actually passed.
$script:FindToolsPath = Join-Path (Split-Path -Parent $PSCommandPath) 'find-uipath-tools.ps1'
. $script:FindToolsPath
foreach ($p in 'ProjectPath', 'SkipCapture', 'FolderPath', 'SkipFeedCheck', 'StudioPath', 'RobotPath') {
    if ($PSBoundParameters.ContainsKey($p)) {
        Set-Variable -Name $p -Value $PSBoundParameters[$p] -Scope Local
    }
}

function Report {
    param(
        [ValidateSet('ok', 'warn', 'fail', 'skip')] [string] $State,
        [string] $Check,
        [string] $Detail,
        [string] $Fix
    )
    $colour = switch ($State) { 'ok' { 'Green' } 'warn' { 'Yellow' } 'fail' { 'Red' } 'skip' { 'DarkGray' } }
    Write-Host ('{0,-6} {1,-26} {2}' -f $State.ToUpper(), $Check, $Detail) -ForegroundColor $colour
    if ($Fix) { Write-Host ('       {0,-26} fix: {1}' -f '', $Fix) -ForegroundColor DarkGray }
    if ($State -eq 'fail') { $script:Blocking++ }
    if ($State -eq 'warn') { $script:Warned++ }
}

function Test-Cmd([string] $name) { return [bool](Get-Command $name -ErrorAction SilentlyContinue) }

Write-Host ''
Write-Host 'Preflight - nothing here changes your machine.' -ForegroundColor Cyan
Write-Host ''

# --- 1. Node, for `npx skills` -------------------------------------------------
if (-not (Test-Cmd 'node')) {
    Report fail 'Node.js' 'not on PATH' 'install Node 22.20 or newer: https://nodejs.org'
}
else {
    $raw = (& node --version 2>$null) -replace '^v', ''
    try {
        $v = [version]$raw
        if ($v -lt [version]'22.20') {
            Report fail 'Node.js' "$raw is too old for the skills CLI" 'install Node 22.20 or newer'
        }
        else { Report ok 'Node.js' $raw }
    }
    catch { Report warn 'Node.js' "could not parse version '$raw'" 'check `node --version` by hand' }
}

# --- 2. git, and GitHub auth (the skills repo is private) ----------------------
if (-not (Test-Cmd 'git')) {
    Report fail 'git' 'not on PATH' 'install Git'
}
else {
    Report ok 'git' ((& git --version 2>$null) -replace '^git version ', '')

    if (Test-Cmd 'gh') {
        & gh auth status *> $null
        if ($LASTEXITCODE -eq 0) { Report ok 'GitHub auth' 'gh is signed in' }
        else {
            Report fail 'GitHub auth' 'gh is not signed in - a private-repo clone or `skills update` will fail' `
                'gh auth login'
        }
    }
    else {
        Report warn 'GitHub auth' 'gh not installed, so auth cannot be confirmed' `
            'install the GitHub CLI and run `gh auth login`, or confirm a VS Code GitHub sign-in / SSH key'
    }
}

# --- 3. PowerShell 7 (validate-project.sh needs it) ---------------------------
if ($PSVersionTable.PSVersion.Major -ge 7) {
    Report ok 'PowerShell 7' $PSVersionTable.PSVersion.ToString()
}
else {
    Report fail 'PowerShell 7' "running $($PSVersionTable.PSVersion) - validate-project needs 7+" `
        'winget install --id Microsoft.PowerShell'
}

# --- 3b. .NET SDK 8.0, which `uip rpa` is built on ----------------------------
#
# This is a prerequisite of the `uip rpa` TOOL, not of selector capture specifically. The
# official uipath-rpa skill states that `uip rpa` runs against a headless Studio (codename
# Helm, shipped as the UiPath.Studio.Helm.<Platform> NuGet package) which is "auto-launched the
# first time a command needs it" by a silent `dotnet restore` - so `validate`, `build`, `pack`,
# `analyze`, `restore`, `activities find` and the `uia` group all sit on top of it. The `uip`
# HOST is Node-based and needs no .NET; `uip rpa` does.
#
# WARN rather than FAIL: `uip login`, `uip or ...` and this repo's own checks work without it,
# and a machine that only reads Orchestrator should not be told it is broken.
#
# The symptom when it is missing is not "install .NET" - it is a first `uip rpa` invocation
# that sits near-silent and then fails somewhere inside a restore, which reads as a feed or
# network problem.
$wantedSdk = [version]'8.0'
if (-not (Test-Cmd 'dotnet')) {
    Report warn '.NET SDK' 'dotnet not on PATH - `uip rpa` cannot restore its headless Studio' `
        'the official UiPath CLI installer provisions .NET SDK 8.0; or install it directly from https://dotnet.microsoft.com/download/dotnet/8.0'
}
else {
    $sdks = @(& dotnet --list-sdks 2>$null)
    $runtimes = @(& dotnet --list-runtimes 2>$null)

    $parsed = @($sdks | ForEach-Object {
            $m = [regex]::Match($_, '^(\d+)\.(\d+)\.(\d+)')
            if ($m.Success) { [version]"$($m.Groups[1].Value).$($m.Groups[2].Value)" }
        } | Where-Object { $_ })

    $has8 = @($parsed | Where-Object { $_ -ge $wantedSdk })

    if ($sdks.Count -eq 0) {
        # A runtime-only install: `dotnet` resolves, `--list-sdks` is empty. Easy to miss,
        # because `dotnet --version` still prints something.
        Report warn '.NET SDK' `
            "dotnet is on PATH but --list-sdks is EMPTY ($($runtimes.Count) runtime(s) only)" `
            'install the SDK, not just the runtime: https://dotnet.microsoft.com/download/dotnet/8.0'
    }
    elseif ($has8.Count -gt 0) {
        Report ok '.NET SDK' (($sdks | ForEach-Object { ($_ -split ' ')[0] }) -join ', ')
    }
    else {
        Report warn '.NET SDK' `
            ("found $(($sdks | ForEach-Object { ($_ -split ' ')[0] }) -join ', ') - none at $wantedSdk or newer") `
            "install .NET SDK $wantedSdk; the official UiPath CLI installer does this for you"
    }
}

# --- 4. the uip CLI, and its login ------------------------------------------
$uipOk = Test-Cmd 'uip'
if (-not $uipOk) {
    Report fail 'uip CLI' 'not on PATH' 'install the UiPath CLI, then re-run this script'
}
else {
    $uipHostVersion = (& uip --version 2>$null | Select-Object -First 1)
    Report ok 'uip CLI (host)' $uipHostVersion

    # `uip` is a host plus separately-versioned tools that update INDEPENDENTLY, and a tool
    # auto-installs on first use. That is not trivia: on this machine rpa-tool was rewritten
    # mid-day between two agent sessions, and the verb names differed either side of it
    # (search-templates/create-project vs templates search/init). So print the tool versions,
    # and compare rpa-tool against whatever the project recorded.
    $rpaToolVersion = $null
    try {
        $tools = & uip tools list --output json 2>$null | ConvertFrom-Json
        foreach ($t in @($tools.Data)) {
            $line = "$($t.Name) $($t.Version) [$($t.CommandPrefix)] $($t.Status)"
            if ($t.Name -eq 'rpa-tool') { $rpaToolVersion = $t.Version }
            if ($t.Status -eq 'ok') { Report ok "  tool: $($t.Name)" "$($t.Version) (prefix '$($t.CommandPrefix)')" }
            else {
                Report warn "  tool: $($t.Name)" "$($t.Version) - status '$($t.Status)'" `
                    'do NOT run `uip tools update` mid-project; update between projects and record the versions'
            }
        }
    }
    catch { Report warn 'uip tools list' 'could not read the tool versions' 'uip tools list' }

    $status = $null
    try {
        $json = & uip login status --output json 2>$null | ConvertFrom-Json
        $status = $json.Data.Status
    }
    catch { $status = $null }

    # Accept every string the CLI actually uses for "signed in". Observed on cli 1.204.0:
    #     uip login status --output json  ->  .Data.Status = "Logged in"
    # The check previously accepted only 'Success' and 'Authenticated', so a correctly
    # signed-in machine was WARNed at and - worse - the Orchestrator folder checks below were
    # skipped with "cannot query - uip login status is 'Logged in'". The L4 readiness checks
    # were therefore unreachable on exactly the machines that could run them.
    if ($status -in 'Success', 'Authenticated', 'Logged in', 'LoggedIn') {
        Report ok 'uip login' $status
    }
    elseif ($null -eq $status) {
        Report warn 'uip login' 'could not read login status' 'uip login status'
    }
    else {
        # Not blocking on its own: analyze/build work offline. But Orchestrator feeds are
        # skipped and a tenant governance policy cannot be resolved, which changes what the
        # analyzer actually enforces - so it must not pass silently.
        Report warn 'uip login' "$status - Orchestrator feeds and tenant governance will be skipped" 'uip login'
    }
}

# --- 4b. rpa-tool version vs what the project recorded ------------------------
# A tool change mid-project silently alters verb names and flags. Progress.md is where the
# project records what it was built against; this is the comparison that makes a change visible
# rather than mysterious.
if ($ProjectPath -and $rpaToolVersion) {
    $progress = Join-Path $ProjectPath 'Documentation/Progress.md'
    if (-not (Test-Path -LiteralPath $progress)) {
        Report skip 'rpa-tool vs Progress.md' 'no Documentation/Progress.md to compare against' `
            "record `"rpa-tool: $rpaToolVersion`" in Documentation/Progress.md"
    }
    else {
        $txt = Get-Content -LiteralPath $progress -Raw
        $m = [regex]::Match($txt, '(?im)rpa-tool\s*[:=]?\s*v?([0-9]+\.[0-9]+\.[0-9]+)')
        if (-not $m.Success) {
            Report warn 'rpa-tool vs Progress.md' "Progress.md records no rpa-tool version (running $rpaToolVersion)" `
                "add `"rpa-tool: $rpaToolVersion`" to Documentation/Progress.md"
        }
        elseif ($m.Groups[1].Value -ne $rpaToolVersion) {
            Report fail 'rpa-tool vs Progress.md' `
                ("Progress.md records rpa-tool $($m.Groups[1].Value) but $rpaToolVersion is installed. " +
                 'Verb names and flags may have changed under this project') `
                'recheck the commands you rely on with --help, then update Progress.md'
        }
        else { Report ok 'rpa-tool vs Progress.md' "both $rpaToolVersion" }
    }
}

# --- 4c. the official `uipath-rpa` skill -------------------------------------
#
# Every `uip rpa` invocation prints: "Before using this tool, make sure you have loaded the
# uipath-rpa skill and read its documentation. uipath-rpa/SKILL.md is the canonical reference."
# This estate's skills now route CLI mechanics there on purpose (the `web` skill no longer
# carries a uia command table), so a missing official skill is a real gap rather than a nicety.
#
# WHERE it lands depends on the agent AND the install route, so this checks every known
# location rather than one. Observed on this machine: present in the `uip skills install` store,
# in .github/skills, .agents/skills and .copilot/skills - and NOT in ~/.claude/skills, because
# Claude Code gets it as a marketplace PLUGIN instead.
#
# Preflight does not install it. It changes nothing - that is the whole contract of this script -
# and installing a skill is a decision, not a fix. The agent asks once and then installs; see
# AGENTS.md "Ask before anything that authenticates to, or changes, Orchestrator" and the
# uc-delivery skill.
$skillName = 'uipath-rpa'
$cands = @(
    @{ Label = 'uip skills store'; Path = "$env:USERPROFILE\.uipath\.skills\skills\$skillName" }
    @{ Label = 'Claude Code plugin'; Path = "$env:USERPROFILE\.claude\plugins\marketplaces\uipath-marketplace\skills\$skillName" }
    @{ Label = 'Claude Code (global)'; Path = "$env:USERPROFILE\.claude\skills\$skillName" }
    @{ Label = 'Codex / Antigravity (global)'; Path = "$env:USERPROFILE\.agents\skills\$skillName" }
    @{ Label = 'Copilot (global)'; Path = "$env:USERPROFILE\.copilot\skills\$skillName" }
    @{ Label = 'Copilot (user)'; Path = "$env:USERPROFILE\.github\skills\$skillName" }
    @{ Label = 'OpenCode (global)'; Path = "$env:USERPROFILE\.config\opencode\skills\$skillName" }
)
if ($ProjectPath) {
    foreach ($d in '.claude', '.agents', '.github', '.cursor', '.opencode', '.autopilot', '.windsurf', '.kiro') {
        $cands += @{ Label = "project $d"; Path = (Join-Path $ProjectPath "$d\skills\$skillName") }
    }
}

# A copy's version lives in a version-manifest.json somewhere above it - at the store root for
# `uip skills install`, at the marketplace root for the plugin. Walk up rather than hard-coding
# a depth per route.
# NOTE: no Get-Prop here. That helper lives in validate-project.ps1; calling it from this
# script silently returned $null through the catch and reported every copy as "version
# unknown" even where a manifest existed. Read the properties directly instead.
function Get-SkillsVersion([string] $SkillDir) {
    $dir = $SkillDir
    for ($i = 0; $i -lt 5 -and $dir; $i++) {
        $manifest = Join-Path $dir 'version-manifest.json'
        if (Test-Path -LiteralPath $manifest) {
            try {
                $j = Get-Content -LiteralPath $manifest -Raw | ConvertFrom-Json
                $sv = if ($j.PSObject.Properties['skillsVersion']) { [string] $j.skillsVersion } else { '?' }
                $tc = if ($j.PSObject.Properties['targetCli']) { [string] $j.targetCli } else { '' }
                return [pscustomobject]@{ SkillsVersion = $sv; TargetCli = $tc }
            }
            catch { return $null }
        }
        $dir = Split-Path -Parent $dir
    }
    return $null
}

$found = @($cands | Where-Object { Test-Path -LiteralPath (Join-Path $_.Path 'SKILL.md') } |
    ForEach-Object {
        $v = Get-SkillsVersion $_.Path
        [pscustomobject]@{
            Label         = $_.Label
            SkillsVersion = if ($v) { $v.SkillsVersion } else { '?' }
            TargetCli     = if ($v) { $v.TargetCli } else { '' }
        }
    })

if ($found.Count -eq 0) {
    Report warn "official $skillName" 'not installed for any agent on this machine' `
        ("ASK FIRST, then: npx skills add https://github.com/uipath/skills --skill $skillName " +
         "--agent <id> -y   (confirm <id> with ``npx skills add --help`` - 'claude-code', " +
         "'github-copilot', 'codex', 'opencode'; 'copilot' is NOT valid). " +
         'Or `uip skills install`, which keeps it updated.')
}
else {
    # One line, not one per copy: six OK lines for the same skill buries the rest of the report.
    $versions = @($found | ForEach-Object { $_.SkillsVersion } | Select-Object -Unique) -join ', '
    Report ok "official $skillName" `
        "$($found.Count) copy(ies), skills $versions - $(($found | ForEach-Object { $_.Label }) -join '; ')"

    # The official skill is CO-VERSIONED with the CLI: its own docs say the package guides
    # "always source-of-truth over anything in this skill when they diverge". A copy built for
    # a different CLI line is documenting a different tool, quietly. Observed on this machine:
    # the Claude Code plugin copy at skills 1.201.0 / targetCli ^1.201.0 against a 1.204.0 host,
    # while the `uip skills install` store is at 1.204.1 / ^1.204.0. Claude Code loads the
    # PLUGIN copy, so the agent that reads these docs was reading the older line.
    $hostMm = if ($uipHostVersion) { [regex]::Match($uipHostVersion, '(\d+)\.(\d+)') } else { $null }
    if ($hostMm -and $hostMm.Success) {
        foreach ($f in $found) {
            if (-not $f.TargetCli) { continue }
            $tgtMm = [regex]::Match($f.TargetCli, '(\d+)\.(\d+)')
            if (-not $tgtMm.Success -or $tgtMm.Value -eq $hostMm.Value) { continue }
            Report warn "  $skillName co-version" `
                ("$($f.Label): skills $($f.SkillsVersion) targets CLI $($f.TargetCli), host is " +
                 "$uipHostVersion - that copy documents a different tool version") `
                'ASK FIRST, then update that copy (`uip skills install` for the store; for Claude Code the plugin route owns it)'
        }
    }
}

# --- 5. Studio (needed by the Studio-IPC commands: validate, run, uia) --------
#
# This used to test three fixed paths under `...\UiPath\Studio\` and report "not found in the
# usual locations" otherwise. On a PC with Studio installed under
# `C:\Program Files\UiPathPlatform\Studio\27.0.207-cloud.26361\` and RUNNING with the project
# open, that produced "Studio is not installed" and stopped two stages short of L3. The layout
# it missed was already recorded in this repo. See find-uipath-tools.ps1 for the full story and
# the search order.
$tools = Find-UiPathTools -StudioPath $StudioPath -RobotPath $RobotPath -ProjectPath $ProjectPath
$studioResult = $tools.Studio
$studio = if ($studioResult.Found) { $studioResult.Path } else { $null }

if ($studio) {
    $script:StudioVersion = $studioResult.Version
    Report ok 'UiPath Studio' "$($studioResult.Version) - $studio (found by $($studioResult.SourceLabel))"
    foreach ($n in $studioResult.Notes) { Report warn '  Studio note' $n '' }
    if ($studioResult.Alternatives.Count -gt 0) {
        # Two Studios installed is a fact a person needs told rather than a thing to silently
        # pick from: the newest is chosen here, and a stage may well want the other one.
        Report warn '  other Studio installs' `
            ("$($studioResult.Alternatives.Count) other version(s) present: " +
             ($studioResult.Alternatives -join '; ')) `
            'the newest was chosen; pass -StudioPath to use a different one'
    }
    if ($uipOk) {
        try {
            $inst = & uip rpa instances list --output json 2>$null | ConvertFrom-Json
            $running = @($inst.Data)
            $script:StudioHasProject = $false
            if ($running.Count -eq 0) {
                Report warn 'Studio instance' 'none running - validate / run / uia need one' 'uip rpa studio start'
            }
            else {
                $withProject = @($running | Where-Object { $_.ProjectDirectory -and $_.ProjectDirectory -ne '(none)' })
                if ($withProject.Count -eq 0) {
                    # `instances list` lists the CLI's own headless Studio (Helm) alongside real
                    # ones, so "N running" on its own is misleading: on this machine the single
                    # instance was UiPath.Studio.Helm.exe with Studio not started at all. Saying
                    # "none with a project open - open the project in Studio" there sends someone
                    # to a window that is not on screen. Name what is actually running.
                    $images = @($running | ForEach-Object {
                            $instId = if ($_.PSObject.Properties['ProcessId']) { $_.ProcessId } else { $null }
                            if ($instId) {
                                try { [IO.Path]::GetFileName((Get-Process -Id ([int] $instId) -ErrorAction Stop).Path) }
                                catch { $null }
                            }
                        } | Where-Object { $_ })
                    $realStudio = @($images | Where-Object { $_ -ieq 'UiPath.Studio.exe' })

                    if ($images.Count -gt 0 -and $realStudio.Count -eq 0) {
                        Report warn 'Studio instance' `
                            ("$($running.Count) instance(s), but only $(($images | Select-Object -Unique) -join ', ') - " +
                             'the CLI provisions its own headless Studio, and UiPath Studio itself is NOT running') `
                            'uip rpa studio start, then open this project in Studio - validate / run / uia need a real instance with the project open'
                    }
                    else {
                        Report warn 'Studio instance' `
                            "$($running.Count) running, none with a project open (ProjectDirectory '(none)')" `
                            'open the project in Studio - a run will otherwise fail with "The workflow cannot be found"'
                    }
                }
                else {
                    $script:StudioHasProject = $true
                    Report ok 'Studio instance' (($withProject | ForEach-Object { $_.ProjectDirectory }) -join '; ')
                }
            }
        }
        catch { Report warn 'Studio instance' 'could not query instances' 'uip rpa instances list' }
    }
}
else {
    # NOT "not installed". This is a statement about the search, and it ends in a question.
    # The fix line names a parameter that EXISTS -- the old one pointed at `--studio-dir`, which
    # never did, so the one actionable thing in the message was unusable.
    foreach ($n in $studioResult.Notes) { Report warn '  Studio note' $n '' }
    Report warn 'UiPath Studio' $studioResult.Message `
        'needed for L3/L4 and the Studio-IPC commands. Re-run with -StudioPath <path-or-folder>, or set UIPATH_STUDIO_PATH once for this PC'
}

# --- 5b. UiRobot --------------------------------------------------------------
# Stage 7b's L4-local run is `UiRobot execute`, so the robot's path is a prerequisite of a
# documented stage and was never checked here at all. It is reported, not required: plenty of
# useful work happens on a machine with no robot, and `uip rpa run` needs none.
$robotResult = $tools.Robot
if ($robotResult.Found) {
    Report ok 'UiRobot' "$($robotResult.Version) - $($robotResult.Path) (found by $($robotResult.SourceLabel))"
    foreach ($n in $robotResult.Notes) { Report warn '  UiRobot note' $n '' }
    if ($robotResult.Alternatives.Count -gt 0) {
        Report warn '  other UiRobot installs' `
            ("$($robotResult.Alternatives.Count) other version(s) present: " +
             ($robotResult.Alternatives -join '; ')) `
            'the newest was chosen; pass -RobotPath to use a different one'
    }
}
else {
    foreach ($n in $robotResult.Notes) { Report warn '  UiRobot note' $n '' }
    Report warn 'UiRobot' $robotResult.Message `
        'needed for L2b `UiRobot pack` and the L4-local run at stage 7b, not before. Re-run with -RobotPath <path-or-folder>, or set UIPATH_ROBOT_PATH'
}

# --- 6. project-specific checks ----------------------------------------------
if (-not $ProjectPath) {
    Report skip 'project.json checks' 'no -ProjectPath given' 'pass -ProjectPath <project> for the capture-pin and feed checks'
}
elseif (-not (Test-Path -LiteralPath (Join-Path $ProjectPath 'project.json'))) {
    Report fail 'project.json' "no project.json in $ProjectPath" 'point -ProjectPath at the folder holding project.json'
}
else {
    $proj = Get-Content -LiteralPath (Join-Path $ProjectPath 'project.json') -Raw | ConvertFrom-Json
    $deps = $proj.dependencies

    # Read the Assets rows and the queue name from Data/config-contents.md - the generated,
    # diffable rendering of the workbooks. Deliberately NOT a second OOXML reader: one
    # implementation of that lives in validate-project.ps1 and two would drift. When the
    # rendering is absent the folder checks degrade to a count rather than a comparison, which
    # is stated in their output rather than silently assumed.
    $contents = Join-Path $ProjectPath 'Data/config-contents.md'
    if (Test-Path -LiteralPath $contents) {
        $md = Get-Content -LiteralPath $contents -Raw
        $assetsSection = [regex]::Match($md, '(?s)##\s*`?Assets`?\s*sheet(.*?)(?=
##\s|\z)')
        if ($assetsSection.Success) {
            $script:AssetKeys = @([regex]::Matches($assetsSection.Groups[1].Value, '(?m)^\|\s*([A-Za-z0-9_][^|]*?)\s*\|') |
                ForEach-Object { $_.Groups[1].Value.Trim() } |
                Where-Object { $_ -and $_ -notin @('Name', 'Asset') -and $_ -notmatch '^-+$' })
        }
        $qm = [regex]::Match($md, '(?m)^\|\s*OrchestratorQueueName\s*\|\s*([^|]+?)\s*\|')
        if ($qm.Success) {
            $v = $qm.Groups[1].Value.Trim()
            if ($v -and $v -notmatch 'UC-SPECIFIC|not used|^\*?\(empty\)') { $script:QueueName = $v }
        }
    }

    # 6a. the capture pin: both UIAutomation packages, both at 26.10.4
    #
    # Read via PSObject.Properties, not dot-access: under Set-StrictMode, $deps.'Missing.Key'
    # THROWS rather than returning $null, and a project with no UIAutomation dependency at all
    # (the Dispatcher template is exactly that) is the normal case this check has to survive.
    $wanted = '26.10.4'
    $depNames = @($deps.PSObject.Properties.Name)
    $act = if ('UiPath.UIAutomation.Activities' -in $depNames) { $deps.'UiPath.UIAutomation.Activities' } else { $null }
    $cli = if ('UiPath.UIAutomation.CLI' -in $depNames) { $deps.'UiPath.UIAutomation.CLI' } else { $null }
    $norm = { param($v) if ($v) { $v -replace '[\[\]()]', '' } else { $null } }
    $actV = & $norm $act
    $cliV = & $norm $cli

    # No UiPath.UIAutomation.CLI means this project does not capture selectors - `uip rpa uia`
    # needs that package. Several templates legitimately carry UIAutomation.Activities (for UI
    # activities at runtime) without the CLI, so keying the skip on Activities alone reported a
    # blocking failure on the Dispatcher template, which never captures anything.
    # The pin and the TOOLING it was verified against are reported together, because the pin
    # alone is not the whole claim.
    #
    # 27.x IS NOW PROVEN, and the version it was proven on is named rather than implied.
    # Verified 2026-12-15: Studio 27.0.207-cloud.26361 with the pin at 26.10.4, real Studio
    # holding the project open, `uip rpa uia` listing all eight subcommands. Before that run this
    # line said the pairing was unproven and to suspect it first; saying so after it has been
    # proven would be the same class of false claim this script exists to stop. A LATER major --
    # 28 and up -- is unproven again, and says so.
    $pinVerifiedOn = '27.0.207-cloud.26361'
    $studioNote = if ($script:StudioVersion) {
        $major = [regex]::Match([string] $script:StudioVersion, '^(\d+)')
        $majorNum = if ($major.Success) { [int] $major.Groups[1].Value } else { 0 }
        if ($majorNum -ge 28) {
            " (Studio $($script:StudioVersion) - the pin is verified only up to $pinVerifiedOn, so this pairing is UNPROVEN; if capture fails below, suspect it first)"
        }
        else { " (Studio $($script:StudioVersion); the pin is verified on $pinVerifiedOn)" }
    }
    else { ' (Studio version unknown - not found above)' }

    if (-not $cli) {
        $detail = if ($act) {
            "no UiPath.UIAutomation.CLI - this project does not capture selectors (Activities is $actV)"
        } else { 'no UIAutomation packages - this project does not capture selectors' }
        Report skip 'capture pin' $detail 'to enable capture, add BOTH packages at 26.10.4'
    }
    elseif ($actV -eq $wanted -and $cliV -eq $wanted) {
        Report ok 'capture pin' "Activities and CLI both $wanted$studioNote"
    }
    else {
        Report fail 'capture pin' `
            ("Activities='$actV' CLI='$cliV' - both must be $wanted$studioNote. A mismatch makes " +
             '`uip rpa uia` list ZERO subcommands, which reads as the CLI being unavailable') `
            "set both to [$wanted] in project.json and restore"
    }

    # 6b. the banking libraries have to be ON THE FEED, not just referenced
    $libs = @(@('Swisscom.FinnovaLibrary', 'Swisscom.PHI', 'Swisscom.UiPath.UIAutomation.Avaloq') |
        Where-Object { $deps.PSObject.Properties.Name -contains $_ })
    if ($libs.Count -eq 0) {
        Report skip 'library feed' 'no Swisscom library referenced' ''
    }
    elseif ($SkipFeedCheck) {
        Report skip 'library feed' '-SkipFeedCheck given' `
            'the restore is an authenticated read against an Orchestrator-hosted feed; drop the switch to run it'
    }
    elseif (-not $uipOk) {
        Report skip 'library feed' 'uip not available to test a restore' ''
    }
    else {
        Write-Host ('       {0,-26} testing restore of {1}...' -f '', ($libs -join ', ')) -ForegroundColor DarkGray
        & uip rpa restore $ProjectPath *> $null
        if ($LASTEXITCODE -eq 0) { Report ok 'library feed' "restore succeeded ($($libs -join ', '))" }
        else {
            Report fail 'library feed' `
                "restore failed - $($libs -join ', ') may not be published to your feed" `
                'publish the .nupkg(s) to the feed first; do NOT relax the dependency pin or mustRestoreAllDependencies'
        }
    }

    # 6c. capture smoke test
    if ($SkipCapture) {
        Report skip 'capture smoke test' '-SkipCapture given' ''
    }
    elseif (-not $uipOk) {
        Report skip 'capture smoke test' 'uip not available' ''
    }
    else {
        $uiaHelp = & uip rpa uia --project-dir $ProjectPath --help 2>$null | Out-String
        if ($uiaHelp -match '(?m)^\s*│\s*(snapshot|interact|target-app|object-repository)\b') {
            Report ok 'capture smoke test' '`uip rpa uia` lists subcommands'
        }
        elseif (-not $script:StudioHasProject) {
            # Do not call this blocking when the only missing piece is a Studio session - that
            # is the warning two lines up, and reporting it twice as a capture failure sends
            # people to re-check package versions that are already correct.
            Report warn 'capture smoke test' `
                '`uip rpa uia` lists no subcommands - no Studio instance has this project open' `
                'uip rpa studio start, open this project, then re-run'
        }
        else {
            Report fail 'capture smoke test' `
                '`uip rpa uia` lists no subcommands, with a Studio session present' `
                'check the capture pin above: both UIAutomation packages must be 26.10.4, then restore'
        }
    }
}

# --- 7. Orchestrator folder readiness (L4) ------------------------------------
# Only what is genuinely checkable from here. The robot-side prerequisites - robot version vs
# package pins, the robot's own package sources, an interactive session, the browser extension
# for the service account, the application being reachable from the robot machine - cannot be
# established from a developer machine and are listed as manual in
# standards/references/end-to-end-run.md. Do not let a green preflight imply they hold.
if (-not $FolderPath) {
    Report skip 'Orchestrator folder' 'no -FolderPath given' 'pass -FolderPath "Modern/RAP-Demo" for the L4 readiness checks'
}
elseif (-not $uipOk) {
    Report skip 'Orchestrator folder' 'uip not available' ''
}
elseif ($status -notin 'Success', 'Authenticated', 'Logged in', 'LoggedIn') {
    Report warn 'Orchestrator folder' "cannot query - uip login status is '$status'" `
        'uip login --authority <automation-suite-host> --tenant <tenant>'
}
else {
    $folderOk = $false
    try {
        $f = & uip or folders list --output json 2>$null | ConvertFrom-Json
        $names = @($f.Data | ForEach-Object { $_.FullyQualifiedName })
        if ($FolderPath -in $names) { Report ok 'Orchestrator folder' $FolderPath; $folderOk = $true }
        else {
            Report fail 'Orchestrator folder' "'$FolderPath' not found among $($names.Count) visible folder(s)" `
                'check the path, or that your identity has access to it'
        }
    }
    catch { Report warn 'Orchestrator folder' 'could not list folders' 'uip or folders list' }

    if ($folderOk) {
        # process
        try {
            $pr = & uip or processes list --folder-path $FolderPath --output json 2>$null | ConvertFrom-Json
            $n = @($pr.Data).Count
            if ($n -gt 0) { Report ok 'process in folder' "$n process(es)" }
            else { Report warn 'process in folder' 'none - nothing to start a job from' 'uip rpa pack, uip or packages upload, uip or processes create' }
        }
        catch { Report warn 'process in folder' 'could not list processes' "uip or processes list --folder-path `"$FolderPath`"" }

        # assets, compared against the project's Assets sheet when we have one
        try {
            $as = & uip or assets list --folder-path $FolderPath --output json 2>$null | ConvertFrom-Json
            $have = @($as.Data | ForEach-Object { $_.Name })
            if ($ProjectPath -and $script:AssetKeys -and $script:AssetKeys.Count -gt 0) {
                $missing = @($script:AssetKeys | Where-Object { $_ -notin $have })
                if ($missing.Count -eq 0) { Report ok 'assets in folder' "all $($script:AssetKeys.Count) Assets-sheet row(s) exist" }
                else {
                    Report fail 'assets in folder' ("missing: " + ($missing -join ', ')) `
                        'create them in Orchestrator - a person, not an agent; InitAllSettings resolves every Assets row at startup'
                }
            }
            else { Report ok 'assets in folder' "$($have.Count) asset(s) visible (no Assets sheet read to compare)" }
        }
        catch { Report warn 'assets in folder' 'could not list assets' "uip or assets list --folder-path `"$FolderPath`"" }

        # queue, compared against the configured OrchestratorQueueName when we have one
        try {
            $q = & uip or queues list --folder-path $FolderPath --output json 2>$null | ConvertFrom-Json
            $qnames = @($q.Data | ForEach-Object { $_.Name })
            if ($script:QueueName) {
                if ($script:QueueName -in $qnames) { Report ok 'queue in folder' $script:QueueName }
                else {
                    Report fail 'queue in folder' "'$($script:QueueName)' not found among $($qnames.Count) queue(s)" `
                        'create it, or fix OrchestratorQueueName - a mismatch throws nothing and leaves both jobs green'
                }
            }
            else { Report skip 'queue in folder' 'no OrchestratorQueueName read from config' '' }
        }
        catch { Report warn 'queue in folder' 'could not list queues' "uip or queues list --folder-path `"$FolderPath`"" }
    }

    Report skip 'robot-side prerequisites' 'not checkable from a developer machine' `
        'robot version vs package pins, the robot package sources, interactive session, browser extension for the service account, app reachability - see standards/references/end-to-end-run.md Part 1'
}

# --- summary ------------------------------------------------------------------
Write-Host ''
if ($script:Blocking -gt 0) {
    Write-Host "$($script:Blocking) blocking, $($script:Warned) warning(s). Fix the blocking items before starting." -ForegroundColor Red
    exit 1
}
if ($script:Warned -gt 0) {
    Write-Host "0 blocking, $($script:Warned) warning(s). You can start; read the warnings first." -ForegroundColor Yellow
    exit 0
}
Write-Host 'All clear.' -ForegroundColor Green
exit 0
