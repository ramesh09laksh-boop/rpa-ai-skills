#Requires -Version 7.0
<#
.SYNOPSIS
    Pins both UI Automation packages at the estate's capture version, for a project that has to
    capture selectors. Changes project.json and nothing else.

.DESCRIPTION
    Capture with `uip rpa uia` needs BOTH `UiPath.UIAutomation.Activities` AND
    `UiPath.UIAutomation.CLI` at exactly the estate's capture version. With anything else -- a
    missing CLI package, two different versions, a version from a different line -- `uip rpa uia`
    lists ZERO subcommands, which reads as the CLI being unavailable rather than as a version
    problem. People then re-install the CLI, re-read the docs and lose an afternoon to a
    one-line fix.

    `preflight` already reports that, and it only reports it: preflight's contract is that it
    changes nothing, and several other documents rely on that. So the fix lives here, in its own
    script, which a stage calls deliberately.

    WHAT IT TOUCHES: the two `UiPath.UIAutomation.*` entries in `dependencies`. Nothing else.
    It does NOT touch the Swisscom library pins and it does NOT touch
    `mustRestoreAllDependencies` -- AGENTS.md: "do NOT relax the dependency pin or
    mustRestoreAllDependencies" when a restore fails, and a capture fix is not a licence to.
    The edit is a targeted text splice rather than a JSON round-trip, so the rest of the file --
    key order, indentation, trailing newline -- comes out byte-identical and the diff is the two
    lines that changed.

    WHICH PROJECTS: only one that captures. A Dispatcher reads an upstream source and enqueues;
    it drives no UI, so pinning it would add a dependency it never loads and leave a reviewer
    wondering why. Preflight already skips the capture checks on such a project and that must
    stay true, so this script refuses them too. Note that "carries UiPath.UIAutomation.Activities"
    does NOT mean "captures": all three REFramework templates in this estate carry it, the
    Dispatcher included.

.PARAMETER ProjectPath
    The project folder -- the one holding project.json.

.PARAMETER Role
    'Performer'  this project captures; apply the pin.
    'Dispatcher' this project captures nothing; do nothing, and say so.
    'auto'       (default) decide from the project itself, per the signals below.

    The caller usually knows from the SDD, which this script cannot read -- that is what the
    switch is for. `auto` is the safety net, not the primary route.

.PARAMETER Restore
    Also run `uip rpa restore`, then re-run the capture smoke test.

    Opt-in, by the same rule as preflight's -FolderPath: on Automation Suite the package feed is
    Orchestrator-hosted, so a restore is an AUTHENTICATED read -- it changes nothing, but it
    signs in, under whoever's identity the local token holds. PASSING THIS SWITCH IS THE ASKING.
    Without it, project.json is still edited and the restore is reported as outstanding.

.PARAMETER Force
    Apply the pin even when the project looks like a Dispatcher. For the case the signals get
    wrong; it prints what it overrode.

.PARAMETER DryRun
    Print what would change and write nothing.

.PARAMETER Version
    The version to pin. Defaults to the estate's capture version. Here so a bump is a flag
    rather than an edit in four places -- see the `web` skill for which version and why.

.OUTPUTS
    One line per step. Exit 0 when the project is correctly pinned or deliberately skipped,
    1 when something refused or failed.

.EXAMPLE
    pwsh -NoProfile -File set-capture-pin.ps1 -ProjectPath ./UC99_Something -Role Performer

.EXAMPLE
    pwsh -NoProfile -File set-capture-pin.ps1 -ProjectPath ./UC99_Something -Restore
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory)] [string] $ProjectPath,
    [ValidateSet('auto', 'Performer', 'Dispatcher')] [string] $Role = 'auto',
    [switch] $Restore,
    [switch] $Force,
    [switch] $DryRun,
    [string] $Version = '26.10.4'
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

function Say {
    param(
        [ValidateSet('ok', 'info', 'skip', 'change', 'fail')] [string] $State,
        [string] $Message
    )
    $colour = switch ($State) {
        'ok' { 'Green' } 'change' { 'Cyan' } 'info' { 'Gray' }
        'skip' { 'DarkGray' } 'fail' { 'Red' }
    }
    Write-Host ('{0,-7} {1}' -f $State.ToUpper(), $Message) -ForegroundColor $colour
}

# --- locate the project ------------------------------------------------------
if (-not (Test-Path -LiteralPath $ProjectPath)) {
    Say fail "no such folder: $ProjectPath"
    exit 1
}
$ProjectPath = (Resolve-Path -LiteralPath $ProjectPath).Path
$projectJson = Join-Path $ProjectPath 'project.json'
if (-not (Test-Path -LiteralPath $projectJson)) {
    Say fail "no project.json in $ProjectPath - point -ProjectPath at the folder holding it"
    exit 1
}

$raw = [System.IO.File]::ReadAllText($projectJson)
try { $proj = $raw | ConvertFrom-Json }
catch {
    Say fail "project.json does not parse as JSON: $($_.Exception.Message)"
    exit 1
}

# --- does this project capture? ----------------------------------------------
#
# Deliberately NOT keyed on UiPath.UIAutomation.Activities being present. All three REFramework
# templates here carry it -- the Dispatcher at [23.10.13] -- so that signal classifies every
# project as a capturing one, which is the failure this whole script exists to avoid.
$depNames = @($proj.dependencies.PSObject.Properties.Name)
$folderName = Split-Path -Leaf $ProjectPath
$name = if ($proj.PSObject.Properties['name']) { [string] $proj.name } else { '' }
$description = if ($proj.PSObject.Properties['description']) { [string] $proj.description } else { '' }

# Which field said so, not just that something did: "'UC99' reads as a Dispatcher" is baffling
# when the word is in the description and nowhere near the folder name.
function Find-Word {
    param([string] $Word)
    foreach ($f in @(
            @{ Where = "the folder name '$folderName'"; Text = $folderName }
            @{ Where = "project.json -> name '$name'"; Text = $name }
            @{ Where = 'project.json -> description'; Text = $description }
        )) {
        if ($f.Text -and $f.Text -match "(?i)$Word") { return $f.Where }
    }
    return $null
}

$nonUiSystems = @('Mail_System', 'File_System', 'AI_System', 'Camunda_System')
$uiSystemDirs = @(Get-ChildItem -LiteralPath $ProjectPath -Directory -Filter '*_System' -ErrorAction SilentlyContinue |
    Where-Object { $_.Name -notin $nonUiSystems } | ForEach-Object { $_.Name })

$captureSignals = [System.Collections.Generic.List[string]]::new()
foreach ($lib in @('Swisscom.FinnovaLibrary', 'Swisscom.UiPath.UIAutomation.Avaloq')) {
    if ($lib -in $depNames) { $captureSignals.Add("depends on $lib") }
}
if ('UiPath.UIAutomation.CLI' -in $depNames) { $captureSignals.Add('already carries UiPath.UIAutomation.CLI') }
if ($uiSystemDirs.Count -gt 0) { $captureSignals.Add("has $($uiSystemDirs -join ', ')") }
if (Test-Path -LiteralPath (Join-Path $ProjectPath '.objects')) { $captureSignals.Add('has an Object Repository (.objects/)') }
if (@(Get-ChildItem -LiteralPath $ProjectPath -Recurse -File -Filter '*.selectors-todo.md' -ErrorAction SilentlyContinue).Count -gt 0) {
    $captureSignals.Add('has a *.selectors-todo.md')
}
$performerWord = Find-Word 'performer'
if ($performerWord) { $captureSignals.Add("calls itself a Performer in $performerWord") }

$dispatcherWord = Find-Word 'dispatcher'

switch ($Role) {
    'Dispatcher' {
        Say skip "told this is a Dispatcher - it captures nothing, so the pin does not apply. project.json unchanged."
        exit 0
    }
    'Performer' {
        if ($dispatcherWord -and $captureSignals.Count -eq 0 -and -not $Force) {
            Say fail ("told this is a Performer, but $dispatcherWord says Dispatcher and the project carries " +
                      'no capture signal. Refusing rather than pinning a project that captures nothing. ' +
                      'Re-run with -Force if the classification is wrong.')
            exit 1
        }
        if ($dispatcherWord -and $Force) { Say info "-Force: applying although $dispatcherWord says Dispatcher." }
        Say info 'role: Performer (told).'
    }
    default {
        if ($captureSignals.Count -gt 0) {
            Say info "role: captures - $($captureSignals -join '; ')."
        }
        elseif ($dispatcherWord) {
            Say skip "$dispatcherWord says Dispatcher, and the project carries no capture signal. project.json unchanged."
            exit 0
        }
        else {
            Say skip ('cannot tell whether this project captures: no UI _System folder, no Object Repository, ' +
                      'no selectors-todo, no Swisscom UI library. project.json unchanged - re-run with ' +
                      '-Role Performer if the solution design names an application to drive.')
            exit 0
        }
    }
}

# --- the edit ----------------------------------------------------------------
$pin = "[$Version]"
$newline = if ($raw -match "`r`n") { "`r`n" } else { "`n" }
$edited = $raw
$changes = [System.Collections.Generic.List[string]]::new()

function Get-DepValue {
    param([string] $Key)
    if ($Key -in $depNames) { [string] $proj.dependencies.$Key } else { $null }
}

$actBefore = Get-DepValue 'UiPath.UIAutomation.Activities'
$cliBefore = Get-DepValue 'UiPath.UIAutomation.CLI'

foreach ($key in @('UiPath.UIAutomation.Activities', 'UiPath.UIAutomation.CLI')) {
    $current = Get-DepValue $key
    if ($null -ne $current) {
        if ($current -eq $pin) { continue }
        # Anchored on the key with its quotes, so nothing else in the file can match.
        $pattern = '("' + [regex]::Escape($key) + '"\s*:\s*")[^"]*(")'
        $replaced = [regex]::Replace($edited, $pattern, "`${1}$pin`${2}", 1)
        if ($replaced -eq $edited) {
            Say fail "could not rewrite '$key' in project.json - the dependency line is not in the expected shape"
            exit 1
        }
        $edited = $replaced
        $changes.Add("$key  $current -> $pin")
    }
    else {
        # Insert immediately after the Activities line, which is where it sorts anyway. If
        # Activities is absent too it has just been inserted, so this always has an anchor.
        $anchor = [regex]::Match($edited, '(?m)^([ \t]*)"UiPath\.UIAutomation\.Activities"\s*:\s*"[^"]*",?[ \t]*$')
        if (-not $anchor.Success) {
            if ($key -eq 'UiPath.UIAutomation.Activities') {
                # No Activities entry at all: add both at the head of the dependencies block.
                $depsOpen = [regex]::Match($edited, '(?m)^([ \t]*)"dependencies"\s*:\s*\{[ \t]*$')
                if (-not $depsOpen.Success) {
                    Say fail 'project.json has no "dependencies" block in the expected shape - not editing it blind'
                    exit 1
                }
                $indent = $depsOpen.Groups[1].Value + '  '
                $insertAt = $depsOpen.Index + $depsOpen.Length
                $line = $newline + $indent + '"UiPath.UIAutomation.Activities": "' + $pin + '",'
                $edited = $edited.Insert($insertAt, $line)
                $changes.Add("UiPath.UIAutomation.Activities  (absent) -> $pin")
                continue
            }
            Say fail 'could not find a place to add UiPath.UIAutomation.CLI'
            exit 1
        }
        $indent = $anchor.Groups[1].Value
        $insertAt = $anchor.Index + $anchor.Length
        # The anchor line may be the last entry in the block and therefore have no trailing
        # comma; in that case the comma moves onto it and the new line becomes the last.
        $anchorLine = $anchor.Value
        if ($anchorLine.TrimEnd() -notmatch ',$') {
            $edited = $edited.Remove($anchor.Index, $anchor.Length).Insert($anchor.Index, $anchorLine.TrimEnd() + ',')
            $insertAt = $anchor.Index + $anchorLine.TrimEnd().Length + 1
            $line = $newline + $indent + '"' + $key + '": "' + $pin + '"'
        }
        else {
            $line = $newline + $indent + '"' + $key + '": "' + $pin + '",'
        }
        $edited = $edited.Insert($insertAt, $line)
        $changes.Add("$key  (absent) -> $pin")
    }
}

if ($changes.Count -eq 0) {
    Say ok "both UI Automation packages are already $pin - nothing to change."
}
else {
    # Never write a file that does not parse. A broken project.json is worse than an unpinned
    # one: Studio and every `uip rpa` verb fail on it with an error about something else.
    try { $null = $edited | ConvertFrom-Json }
    catch {
        Say fail "the edit would have made project.json unparseable ($($_.Exception.Message)). Nothing written."
        exit 1
    }

    foreach ($c in $changes) { Say change $c }

    if ($DryRun) {
        Say info '-DryRun: nothing written.'
    }
    else {
        # UTF-8 with no BOM, and the file's own newline convention, so the diff is the two lines
        # that changed rather than the whole file.
        [System.IO.File]::WriteAllText($projectJson, $edited, [System.Text.UTF8Encoding]::new($false))
        Say ok "project.json updated: Activities and CLI both $pin."
        Say info ('commit this on its own - "pin both UI Automation packages at ' + $Version +
                  ' so `uip rpa uia` lists its subcommands" - so the next reader can see why.')
    }
}

# --- restore, and prove capture works ----------------------------------------
if (-not $Restore) {
    Say info ('restore NOT run. On Automation Suite the package feed is Orchestrator-hosted, so ' +
              '`uip rpa restore` authenticates - it is opt-in here, and passing -Restore is the asking. ' +
              'The pin does not take effect until the packages are restored.')
    exit 0
}

if ($DryRun) {
    Say info '-DryRun: restore skipped.'
    exit 0
}

if (-not (Get-Command 'uip' -ErrorAction SilentlyContinue)) {
    Say fail 'uip is not on PATH, so the restore cannot run. The pin is written; restore by hand.'
    exit 1
}

Say info "running: uip rpa restore `"$ProjectPath`""
& uip rpa restore $ProjectPath
if ($LASTEXITCODE -ne 0) {
    Say fail ('the restore failed. The pin is written and correct; the packages are not on the feed, ' +
              'or the feed needs a sign-in. Do NOT work around this by relaxing a pin.')
    exit 1
}
Say ok 'restore succeeded.'

# The capture smoke test, in the same shape preflight check 6c runs it. Kept here as three
# lines rather than factored out: the alternative is parsing preflight's printed report for one
# row, which breaks the moment a line is reworded. If the probe changes, change it in both.
$uiaHelp = & uip rpa uia --project-dir $ProjectPath --help 2>$null | Out-String
if ($uiaHelp -match '(?m)^\s*│\s*(snapshot|interact|target-app|object-repository)\b') {
    Say ok 'capture smoke test: `uip rpa uia` lists its subcommands. Capture will work.'
    exit 0
}

Say fail ('capture smoke test: `uip rpa uia` still lists no subcommands. The pin is correct, so the ' +
          'remaining cause is usually that no Studio instance has this project open - ' +
          '`uip rpa studio start`, open the project, then re-run. Full checks: preflight.')
exit 1
