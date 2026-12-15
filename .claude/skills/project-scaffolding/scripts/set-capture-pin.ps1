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

.PARAMETER AutoRestore
    Work out whether the restore needs asking about AT ALL, and run it when it does not.

    The pin written without a restore is a pin that is not in effect: `uip rpa uia` still lists
    zero subcommands, capture still does not work, and the person is left with a question they
    cannot judge ("may I authenticate to the package server?"). But the ask-first rule is not
    negotiable either.

    Both hold, because the question only arises in one of four cases:

      not signed in              STOP. The feed needs a sign-in and that is the person's to do
      every dependency cached    RUN. A restore that resolves from the local NuGet cache
                                 contacts no feed, so there is nothing to consent to
      no Orchestrator feed       RUN. The restore authenticates to nothing
      Orchestrator feed          ASK -- ONCE, as a standing consent for this project, recorded
                                 in Documentation/Progress.md. Recorded yes: run. Otherwise: do
                                 not run, and print the question to put to the person

    The consent covers PACKAGE RESTORES FOR THIS PROJECT ONLY. Never `uip login`, never
    publishing, never a job, never any change to Orchestrator.

    -Restore still means "I am telling you to, now" and skips the decision.

.PARAMETER ProgressPath
    Where the recorded consent is read from. Defaults to
    <ProjectPath>\Documentation\Progress.md.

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
    [switch] $AutoRestore,
    [switch] $Force,
    [switch] $DryRun,
    [string] $Version = '26.10.4',
    [string] $ProgressPath,

    # Test seams. The decision below reads four things from outside the project - the NuGet
    # cache location, the configured package sources, the login state and the project's recorded
    # consent - and each case has to be fixturable without a NuGet install, a feed or a tenant.
    # Unset, every one of them reads the real machine.
    [string] $GlobalPackagesFolder,

    # SEMICOLON-SEPARATED, like NuGet's own source lists - not a [string[]]. `pwsh -File` binds
    # only the FIRST value of an array parameter and treats the rest as positional arguments,
    # verified: `-PackageSource https://a C:\b` bound the URL and then handed `C:\b` to the next
    # free positional slot, which is -Version, so the pin became "[C:\b]" and the written JSON
    # was invalid. The fixture caught it; the shape is a string because this seam has to be
    # drivable from a command line.
    [string] $PackageSource,
    [ValidateSet('', 'LoggedIn', 'Expired', 'Unknown')] [string] $LoginStatus = ''
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

# Captured HERE, at script scope, and not inside Get-ConfiguredSource. $PSBoundParameters inside
# a function describes THAT FUNCTION's parameters, so the check read an empty collection, the
# -PackageSource override was silently ignored, and the decision ran against the real machine's
# feeds while appearing to use the fixture's. A test seam that quietly stops being a seam is
# worse than no seam at all - it makes a fixture pass for a reason it is not testing.
$script:HasSourceOverride = $PSBoundParameters.ContainsKey('PackageSource')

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

# ---------------------------------------------------------------------------
# Does the restore need asking about?
#
# Four readers, one decision. Each reader is overridable by a parameter so the decision can be
# fixtured without NuGet, a feed or a tenant.
# ---------------------------------------------------------------------------

function Get-GlobalPackagesFolder {
    if ($GlobalPackagesFolder) { return $GlobalPackagesFolder }
    if ($env:NUGET_PACKAGES) { return $env:NUGET_PACKAGES }
    if (Get-Command 'dotnet' -ErrorAction SilentlyContinue) {
        # "global-packages: C:\Users\me\.nuget\packages\" - split on the FIRST colon only; the
        # path itself contains one.
        $line = @(& dotnet nuget locals global-packages --list 2>$null) |
            Where-Object { $_ -match '^\s*global-packages:' } | Select-Object -First 1
        if ($line) {
            $v = ($line -replace '^\s*global-packages:\s*', '').Trim()
            if ($v) { return $v }
        }
    }
    Join-Path ([Environment]::GetFolderPath('UserProfile')) '.nuget\packages'
}

function Get-ConfiguredSource {
    if ($script:HasSourceOverride) {
        return @($PackageSource -split ';' | ForEach-Object { $_.Trim() } | Where-Object { $_ })
    }

    $found = [System.Collections.Generic.List[string]]::new()

    # The project's own nuget.config, and any in a folder above it - NuGet walks up, so a source
    # two directories above still applies to this restore.
    $dir = $ProjectPath
    for ($i = 0; $i -lt 6 -and $dir; $i++) {
        foreach ($f in 'nuget.config', 'NuGet.Config', 'NuGet.config') {
            $p = Join-Path $dir $f
            if (Test-Path -LiteralPath $p -PathType Leaf) {
                foreach ($m in [regex]::Matches((Get-Content -LiteralPath $p -Raw), 'value\s*=\s*"([^"]+)"')) {
                    $found.Add($m.Groups[1].Value)
                }
            }
        }
        $parent = Split-Path -Parent $dir
        if ($parent -eq $dir) { break }
        $dir = $parent
    }

    # The user-level config.
    $userCfg = Join-Path $env:APPDATA 'NuGet\NuGet.Config'
    if ($env:APPDATA -and (Test-Path -LiteralPath $userCfg -PathType Leaf)) {
        foreach ($m in [regex]::Matches((Get-Content -LiteralPath $userCfg -Raw), 'value\s*=\s*"([^"]+)"')) {
            $found.Add($m.Groups[1].Value)
        }
    }

    # And whatever dotnet itself reports, which folds in machine-level config.
    if (Get-Command 'dotnet' -ErrorAction SilentlyContinue) {
        foreach ($l in @(& dotnet nuget list source 2>$null)) {
            foreach ($m in [regex]::Matches([string] $l, '(https?://\S+)')) { $found.Add($m.Groups[1].Value) }
        }
    }

    @($found | Where-Object { $_ -match '^(https?|file)://|^\\\\|^[A-Za-z]:\\' } | Select-Object -Unique)
}

# An Orchestrator-hosted feed is the ONLY case that authenticates. Identified two ways: the URL
# says so, or its host is the Orchestrator host this project recorded in its own AGENTS.md.
function Test-OrchestratorFeed {
    param([string[]] $Sources, [string] $OrchestratorHost)
    foreach ($s in @($Sources)) {
        if ($s -match '(?i)orchestrator') { return $true }
        if ($OrchestratorHost) {
            try {
                $h = ([uri] $s).Host
                if ($h -and $h -ieq $OrchestratorHost) { return $true }
            }
            catch { }
        }
    }
    return $false
}

function Get-RecordedOrchestratorHost {
    $agents = Join-Path $ProjectPath 'AGENTS.md'
    if (-not (Test-Path -LiteralPath $agents -PathType Leaf)) { return $null }
    $m = [regex]::Match((Get-Content -LiteralPath $agents -Raw),
        '(?im)^\|\s*\*{0,2}Orchestrator host\*{0,2}\s*\|\s*<?([^|>\s]+)>?\s*\|')
    if (-not $m.Success) { return $null }
    $v = $m.Groups[1].Value.Trim().Trim('`')
    if ($v -match '^<' -or $v -match '(?i)example\.internal') { return $null }
    try { return ([uri] $v).Host } catch { return $v }
}

# yes / ask / unrecorded, read from the project's own Progress.md.
function Get-RecordedConsent {
    $p = if ($ProgressPath) { $ProgressPath } else { Join-Path $ProjectPath 'Documentation\Progress.md' }
    if (-not (Test-Path -LiteralPath $p -PathType Leaf)) { return 'unrecorded' }
    $txt = Get-Content -LiteralPath $p -Raw
    # The canonical form is the before-we-start table row; the prose form is accepted too, since
    # a person writing the answer by hand will not reproduce a table.
    $m = [regex]::Match($txt, '(?im)^\|\s*Package downloads\s*\|\s*(yes|no|ask)')
    if (-not $m.Success) {
        $m = [regex]::Match($txt, '(?im)package[- ]restore consent\s*[:=]\s*(yes|no|ask)')
    }
    if (-not $m.Success) { return 'unrecorded' }
    if ($m.Groups[1].Value -match '(?i)^yes') { return 'yes' }
    return 'ask'
}

function Get-LoginStatus {
    if ($LoginStatus) { return $LoginStatus }
    if (-not (Get-Command 'uip' -ErrorAction SilentlyContinue)) { return 'Unknown' }
    try {
        # STDOUT only. `uip` writes [perf] timing lines to stderr and they are not failure.
        $out = & uip login status --output json 2>$null | Out-String
        if (-not $out.Trim()) { return 'Unknown' }
        $s = [string] ($out | ConvertFrom-Json).Data.Status
        if ($s -in 'Success', 'Authenticated', 'Logged in', 'LoggedIn') { return 'LoggedIn' }
        if ($s) { return 'Expired' }
        return 'Unknown'
    }
    catch { return 'Unknown' }
}

# Every dependency present in the local cache means the restore cannot need a feed.
#
# NOTE, and this is a correction to the obvious version of this check: it is NOT enough that the
# two UI Automation packages are cached. A restore resolves the WHOLE dependency set, so a
# Performer carrying Swisscom.FinnovaLibrary will still reach the Orchestrator-hosted feed for
# that, and "the pinned packages are cached" would have authorised an authenticated read on the
# strength of two of fifteen packages. The precondition is therefore ALL of them - which is also
# why this is checked BEFORE the restore rather than inferred from its output afterwards.
function Test-AllDependenciesCached {
    param([string] $CacheFolder, $Dependencies)
    if (-not $CacheFolder -or -not (Test-Path -LiteralPath $CacheFolder -PathType Container)) {
        return [pscustomobject]@{ AllCached = $false; Missing = @('(the NuGet cache folder does not exist)') }
    }
    $missing = [System.Collections.Generic.List[string]]::new()
    foreach ($p in @($Dependencies)) {
        # "[26.10.4]" -> "26.10.4". A range we cannot pin to one folder is treated as not cached.
        $raw = [string] $p.Value
        $ver = $raw -replace '[\[\]()]', ''
        if ($ver -match '[,*]' -or -not $ver) { $missing.Add("$($p.Name) $raw (not an exact version)"); continue }
        # NuGet lowercases both folder names.
        $dir = Join-Path (Join-Path $CacheFolder $p.Name.ToLowerInvariant()) $ver.ToLowerInvariant()
        if (-not (Test-Path -LiteralPath $dir -PathType Container)) { $missing.Add("$($p.Name) $ver") }
    }
    [pscustomobject]@{ AllCached = ($missing.Count -eq 0); Missing = @($missing) }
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
        #
        # `(?=\r?$)` is a LOOKAHEAD, and both halves of that matter on a CRLF file.
        #
        # The old form ended `[ \t]*$`. Under `(?m)`, .NET's `$` matches before the `\n` of a
        # CRLF pair, so the `\r` sat between `[ \t]*` and `$` and matched neither: the anchor
        # failed outright and the script exited "could not find a place to add
        # UiPath.UIAutomation.CLI" on a perfectly ordinary project.json. **That is what Studio
        # writes on Windows**, so the CLI package could not be added to a real Windows project at
        # all -- only to a file that happened to have LF endings.
        #
        # It must also not CONSUME the `\r`: the insert below begins with $newline, so inserting
        # after a consumed `\r` would produce `",\r` + `\r\n...` -- a stray carriage return. The
        # lookahead leaves the position just before `\r\n`, where prepending $newline is correct.
        $anchor = [regex]::Match($edited, '(?m)^([ \t]*)"UiPath\.UIAutomation\.Activities"\s*:\s*"[^"]*",?[ \t]*(?=\r?$)')
        if (-not $anchor.Success) {
            if ($key -eq 'UiPath.UIAutomation.Activities') {
                # No Activities entry at all: add both at the head of the dependencies block.
                $depsOpen = [regex]::Match($edited, '(?m)^([ \t]*)"dependencies"\s*:\s*\{[ \t]*(?=\r?$)')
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

# --- does the restore need asking about? --------------------------------------
#
# A pin written without a restore is a pin that is NOT IN EFFECT: `uip rpa uia` still lists zero
# subcommands and capture still does not work. For a non-developer the result is the worst of
# both worlds - a change that looks applied, plus a question they cannot judge. So the question
# is narrowed to the one case that actually authenticates, rather than asked every time.
$doRestore = [bool] $Restore
if ($AutoRestore -and -not $Restore) {
    $cache = Get-GlobalPackagesFolder
    $sources = @(Get-ConfiguredSource)
    $orchHost = Get-RecordedOrchestratorHost
    $isOrchFeed = Test-OrchestratorFeed -Sources $sources -OrchestratorHost $orchHost

    # The POST-EDIT dependency set, which is what the restore will actually resolve. Reading
    # $proj here would test the version the pin just replaced and would not see the CLI package
    # at all when the pin had just added it - so a project could be called "fully cached" on the
    # strength of a dependency set that no longer exists.
    $effectiveDeps = @(($edited | ConvertFrom-Json).dependencies.PSObject.Properties)
    $cached = Test-AllDependenciesCached -CacheFolder $cache -Dependencies $effectiveDeps
    $login = Get-LoginStatus

    Say info ("sources: $(if ($sources.Count) { $sources -join ', ' } else { '(none readable)' })")

    if ($cached.AllCached) {
        # No feed is contacted, so there is nothing to consent to - even when not signed in.
        # Checked before the restore rather than inferred from its output, because "nothing was
        # fetched" is a precondition we can establish and an output we cannot reliably parse.
        $doRestore = $true
        Say info ("every dependency is already in the local NuGet cache ($cache), so the restore " +
                  'resolves offline and contacts no feed. Running it without asking.')
    }
    elseif (-not $sources -or $sources.Count -eq 0) {
        # Conservative: unreadable configuration is treated as "might be Orchestrator", because
        # guessing wrong in the other direction means authenticating without consent.
        Say info ('no package sources could be read, so whether the restore authenticates is ' +
                  'unknown. Treating it as the Orchestrator case rather than assuming it is safe.')
        $isOrchFeed = $true
    }
    elseif (-not $isOrchFeed) {
        $doRestore = $true
        Say info ('no Orchestrator / Automation Suite feed among the configured sources, so the ' +
                  'restore authenticates to nothing. Running it without asking.')
    }

    if (-not $doRestore -and $isOrchFeed) {
        if ($login -eq 'Expired' -or $login -eq 'Unknown') {
            # Do NOT attempt it. A restore against a feed you are not signed in to fails in a way
            # that reads as "the package is missing", which is the wrong diagnosis and sends
            # someone to change the pin.
            Say fail ('not signed in (uip login status: ' + $login + '), and the package server ' +
                      'needs a sign-in before it will hand over packages. NOT attempting the ' +
                      'restore - it would fail as if the package were missing. The pin IS written.')
            Say info ('Tell the person, in these words: "the company package server needs you to ' +
                      'sign in before I can download the UiPath packages. Type /connect and I will ' +
                      'walk you through it." The sign-in itself is theirs to run (`uip login`); ' +
                      'see the `connect` command. Then re-run this script.')
            exit 1
        }

        $consent = Get-RecordedConsent
        if ($consent -eq 'yes') {
            $doRestore = $true
            Say info ('the project records a standing consent for package downloads, so the ' +
                      'restore runs without asking again. That consent covers PACKAGE RESTORES ' +
                      'FOR THIS PROJECT ONLY - not uip login, not publishing, not jobs, not any ' +
                      'change to Orchestrator.')
        }
        else {
            Say info ('the configured feed is Orchestrator-hosted, so `uip rpa restore` signs in. ' +
                      'That needs asking - ONCE, as a standing consent for this project.')
            Say info ('Ask, in these words: "Some steps need to download UiPath packages from the ' +
                      "company's package server, which signs in with your UiPath account. May I do " +
                      'that automatically for this project whenever a package is missing? ' +
                      '(yes / ask me each time)"')
            Say info ('Record the answer in Documentation/Progress.md as a `| Package downloads | ' +
                      'yes ... |` row, saying that it covers package restores for THIS PROJECT ONLY ' +
                      '- never uip login, publishing, jobs or any Orchestrator change. Then re-run ' +
                      'with -AutoRestore and it will not ask again.')
            Say info ('project.json is written and correct. The pin does not take effect until the ' +
                      'packages are restored, so capture will still report no subcommands until then.')
            exit 0
        }
    }
}

if (-not $doRestore) {
    Say info ('restore NOT run. On Automation Suite the package feed is Orchestrator-hosted, so ' +
              '`uip rpa restore` authenticates - it is opt-in here, and passing -Restore is the asking. ' +
              'The pin does not take effect until the packages are restored. Pass -AutoRestore to ' +
              'have the three no-question cases (local cache, non-Orchestrator feed, recorded ' +
              'consent) handled without one.')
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
$restoreOut = & uip rpa restore $ProjectPath 2>&1 | Out-String
Write-Host $restoreOut
if ($LASTEXITCODE -ne 0) {
    # Name the package and the version, and STOP. The pin is not lowered, no other version is
    # tried, and mustRestoreAllDependencies is not touched - AGENTS.md is explicit that a failed
    # restore is not a licence to relax a pin, and "the package is not on the feed" is a thing
    # for a person to fix on the feed, not in project.json.
    $notFound = @([regex]::Matches($restoreOut, "(?im)(?:Unable to find package|is not found|could not be found|NU1101|NU1102)[^\r\n]*") |
        ForEach-Object { $_.Value.Trim() } | Select-Object -Unique)
    if ($notFound.Count -gt 0) {
        Say fail ("the restore failed because a package is not on the feed: " + ($notFound -join ' | '))
        Say fail ("In plain words: `"UiPath.UIAutomation.Activities and UiPath.UIAutomation.CLI must " +
                  "both be at $Version, and the package server does not have one of them. Someone who " +
                  "administers the feed has to publish it.`"")
        Say info ('STOPPING here on purpose. The pin is NOT lowered, no other version is tried, and ' +
                  'mustRestoreAllDependencies is NOT touched. A different version is a different ' +
                  'capture tool, and relaxing the restore flag hides the problem rather than fixing it.')
        exit 1
    }
    Say fail ('the restore failed. The pin is written and correct; the packages may not be on the feed, ' +
              'or the feed needs a sign-in (`uip login status`). Do NOT work around this by relaxing a ' +
              'pin or mustRestoreAllDependencies. The output above is the diagnosis.')
    exit 1
}
Say ok 'restore succeeded.'

# PROVE IT TOOK EFFECT. A successful restore is not the claim - a working capture tool is, and
# the two have come apart before. Same probe as preflight check 6c; kept here as three lines
# rather than factored out, because the alternative is parsing preflight's printed report for one
# row, which breaks the moment a line is reworded. If the probe changes, change it in both.
$uiaHelp = & uip rpa uia --project-dir $ProjectPath --help 2>$null | Out-String
if ($uiaHelp -match '(?m)^\s*│\s*(snapshot|interact|target-app|object-repository)\b') {
    Say ok 'capture smoke test: `uip rpa uia` lists its subcommands.'
    Say ok 'Say this back, in these words: "Capture is ready."'
    exit 0
}

Say fail ('capture smoke test: `uip rpa uia` still lists no subcommands, although the restore ' +
          'succeeded and the pin is correct.')
Say info ('Say this back, in these words: "The packages are pinned and downloaded, but capture ' +
          'still is not working, because UiPath Studio does not have this project open." Then: ' +
          '`uip rpa studio start`, open the project, and re-run. If Studio IS open with this ' +
          "project, run preflight. Note that the $Version pin is verified on Studio 27.0.207 " +
          '(2026-12-15) as well as on 26.x, so the Studio version is not the first suspect below 28.x.')
exit 1
