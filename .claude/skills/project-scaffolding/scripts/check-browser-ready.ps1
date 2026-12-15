#Requires -Version 7.0
<#
.SYNOPSIS
    Is this PC ready to capture a browser? Reports each item in plain words, and decides whether a
    person is actually needed.

.DESCRIPTION
    After stage 3 of a real run the agent stopped with "stage 4-5 needs a live Chrome session on
    your machine" and waited. Chrome AND the UiPath extension were already installed on that PC,
    and the target (google.ch) needs no login. Nothing required a person: the check could have
    been made, the page opened, and capture carried on.

    PR #8 made "no live session" a stop. That was right for an application that needs a login and
    too blunt for one that does not. So this script answers the question instead of assuming it:

      browser + extension work, start page needs NO login   open the URL and carry on. No pause
      browser + extension work, a login IS needed           open the URL, then pause ONCE
      browser found, extension missing or disabled          pause, with instructions
      browser not found                                     ask which browser / where
      static checks pass, functional check fails            say what failed; do not loop

    WHAT IT NEVER DOES: close or kill an existing browser. The `web` skill's rule 6 is "never
    KillProcess chrome" and it applies here - the person may be using that window. A new window or
    tab only.

    WHAT IT DOES NOT PROVE: anything about the ROBOT's session. This is about THIS PC and THE
    CURRENT USER. The browser extension being present for your Chrome profile says nothing about
    the service account's profile on the unattended machine - that stays an open item for stage
    7b/8, as `standards`, references/end-to-end-run.md row 4 already says. Do not mark it verified
    from here.

    EXTENSION IDS ARE READ, NOT REMEMBERED. There is no single "the UiPath extension ID": the
    installed native-messaging-host manifest lists SIXTEEN allowed extension origins for Chrome
    and ten for Edge (read off this estate's 27.0 install, 2026-12-15). So the manifest is the
    source of truth and this script parses `allowed_origins` out of it. The fallback list, for a
    machine where no manifest can be found, is in the `web` skill,
    references/browser-extension-ids.md, with where each value came from.

.PARAMETER Browser
    chrome, edge, or auto (default) - auto prefers whatever the solution design names, then Chrome.

.PARAMETER StartUrl
    The solution design's start URL. Required for the open-and-continue decision; without it the
    static checks still run and the decision is reported as needing the URL.

.PARAMETER LoginRequired
    Does the start page need a login? From the solution design, or the before-we-start answer.
    'no' is what lets this stage proceed without a pause. 'unknown' (default) is reported as a
    question to settle, NOT assumed either way.

.PARAMETER ProjectPath
    The UC project. Enables the capture smoke test and is where the result is recorded.

.PARAMETER OpenUrl
    Actually open the start URL in a NEW WINDOW of the chosen browser. Off by default so the
    checks can be run without touching anyone's screen.

.PARAMETER Json
    Emit the result as JSON instead of a report.

.OUTPUTS
    One line per check, then the decision. Exit 0 when capture can proceed without a person, 1
    when a person is needed.

.EXAMPLE
    pwsh -NoProfile -File check-browser-ready.ps1 -StartUrl https://www.google.ch -LoginRequired no

.EXAMPLE
    pwsh -NoProfile -File check-browser-ready.ps1 -ProjectPath ./UC99 -StartUrl https://portal -LoginRequired yes -OpenUrl
#>
[CmdletBinding()]
param(
    [ValidateSet('auto', 'chrome', 'edge')] [string] $Browser = 'auto',
    [string] $StartUrl,
    [ValidateSet('yes', 'no', 'unknown')] [string] $LoginRequired = 'unknown',
    [string] $ProjectPath,
    [switch] $OpenUrl,
    [switch] $Json,

    # Test seams. Everything that reaches outside the filesystem goes through one of these, so the
    # decision table can be fixtured without Chrome, an extension or a registry.
    [string] $BrowserPath,
    [string] $UserDataRoot,
    [string] $NativeHostManifest,
    [ValidateSet('', 'yes', 'no', 'skip')] [string] $CaptureSmokeTest = ''
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Continue'

$script:Checks = [System.Collections.Generic.List[object]]::new()
function Note {
    param(
        [ValidateSet('ok', 'warn', 'fail', 'skip')] [string] $State,
        [string] $Check,
        [string] $Detail
    )
    $script:Checks.Add([pscustomobject]@{ State = $State; Check = $Check; Detail = $Detail })
}

$script:BrowserSpec = @{
    chrome = [pscustomobject]@{
        Key          = 'chrome'
        Display      = 'Google Chrome'
        Exe          = 'chrome.exe'
        UserData     = 'Google\Chrome\User Data'
        DefaultDirs  = @('Google\Chrome\Application')
        HostKeyRoots = @(
            'HKLM:\SOFTWARE\Google\Chrome\NativeMessagingHosts'
            'HKLM:\SOFTWARE\WOW6432Node\Google\Chrome\NativeMessagingHosts'
            'HKCU:\SOFTWARE\Google\Chrome\NativeMessagingHosts'
        )
    }
    edge   = [pscustomobject]@{
        Key          = 'edge'
        Display      = 'Microsoft Edge'
        Exe          = 'msedge.exe'
        UserData     = 'Microsoft\Edge\User Data'
        DefaultDirs  = @('Microsoft\Edge\Application')
        HostKeyRoots = @(
            'HKLM:\SOFTWARE\Microsoft\Edge\NativeMessagingHosts'
            'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Edge\NativeMessagingHosts'
            'HKCU:\SOFTWARE\Microsoft\Edge\NativeMessagingHosts'
        )
    }
}

# The native-messaging host names UiPath registers. Read off a real 27.0 install, 2026-12-15 -
# not from memory. `_v2` is the current one; the portable host is the Assistant-less variant.
$script:UiPathHostNames = @('com.uipath.chromenativemsg_v2', 'com.uipath.portable_host')

# ---------------------------------------------------------------------------
# 1. Is the browser installed?
#
# Registry App Paths first, then the default folders - the same "found / not found, checked ..."
# discipline as find-uipath-tools.ps1, and for the same reason: a missed path is not an absent
# product, and must never be reported as one.
#
# NOTE the bitness trap, verified on this PC: chrome.exe is registered under BOTH
# HKLM\SOFTWARE\...\App Paths and HKLM\SOFTWARE\WOW6432Node\...\App Paths, but msedge.exe is
# under WOW6432Node ONLY. Checking the 64-bit view alone finds Chrome and misses Edge.
# ---------------------------------------------------------------------------
function Find-Browser {
    param([Parameter(Mandatory)] $Spec)

    $checked = [System.Collections.Generic.List[string]]::new()

    if ($BrowserPath) {
        $checked.Add('the -BrowserPath parameter')
        if (Test-Path -LiteralPath $BrowserPath -PathType Leaf) {
            return [pscustomobject]@{ Found = $true; Path = $BrowserPath; Source = 'parameter'; Checked = @($checked) }
        }
        return [pscustomobject]@{
            Found = $false; Path = $null; Source = 'parameter'; Checked = @($checked)
            Message = "-BrowserPath was given as '$BrowserPath' and there is no file there."
        }
    }

    $checked.Add('the registry App Paths entries (HKLM, HKLM\WOW6432Node and HKCU)')
    foreach ($hive in 'HKLM:\SOFTWARE', 'HKLM:\SOFTWARE\WOW6432Node', 'HKCU:\SOFTWARE') {
        $key = "$hive\Microsoft\Windows\CurrentVersion\App Paths\$($Spec.Exe)"
        try {
            if (Test-Path -LiteralPath $key) {
                $v = [string] (Get-ItemProperty -LiteralPath $key -ErrorAction Stop).'(default)'
                if ($v) {
                    $v = $v.Trim('"')
                    if (Test-Path -LiteralPath $v -PathType Leaf) {
                        return [pscustomobject]@{ Found = $true; Path = $v; Source = 'registry App Paths'; Checked = @($checked) }
                    }
                }
            }
        }
        catch { }
    }

    $checked.Add('the default install folders under Program Files and %LOCALAPPDATA%')
    $roots = @(
        [Environment]::GetEnvironmentVariable('ProgramFiles')
        [Environment]::GetEnvironmentVariable('ProgramFiles(x86)')
        [Environment]::GetEnvironmentVariable('LOCALAPPDATA')
    ) | Where-Object { $_ }
    foreach ($root in $roots) {
        foreach ($d in $Spec.DefaultDirs) {
            $p = Join-Path (Join-Path $root $d) $Spec.Exe
            if (Test-Path -LiteralPath $p -PathType Leaf) {
                return [pscustomobject]@{ Found = $true; Path = $p; Source = 'a default install folder'; Checked = @($checked) }
            }
        }
    }

    [pscustomobject]@{
        Found = $false; Path = $null; Source = 'none'; Checked = @($checked)
        Message = ("$($Spec.Display) not found. Checked: " + ($checked -join '; ') +
                   '. If it is installed, give me the path - or tell me which browser the robot will use.')
    }
}

# ---------------------------------------------------------------------------
# 2. Which extension IDs count as "the UiPath extension"?
#
# READ, NOT REMEMBERED. The installed native-messaging-host manifest lists every extension origin
# UiPath's host will talk to, so it is both authoritative and co-versioned with the install. On
# this estate's 27.0 install that is 16 ids for Chrome and 10 for Edge - there is no single "the"
# id, and any file in this repo naming one would be wrong on some machine.
# ---------------------------------------------------------------------------
function Get-UiPathExtensionId {
    param([Parameter(Mandatory)] $Spec)

    $manifests = [System.Collections.Generic.List[string]]::new()
    if ($NativeHostManifest) {
        # Existence-checked like every other source. Adding it unconditionally reported the host
        # as "registered" on the strength of a path that was not there, and then threw reading it.
        if (Test-Path -LiteralPath $NativeHostManifest -PathType Leaf) { $manifests.Add($NativeHostManifest) }
    }
    else {
        foreach ($root in $Spec.HostKeyRoots) {
            foreach ($hostName in $script:UiPathHostNames) {
                $key = "$root\$hostName"
                try {
                    if (Test-Path -LiteralPath $key) {
                        $v = [string] (Get-ItemProperty -LiteralPath $key -ErrorAction Stop).'(default)'
                        if ($v -and (Test-Path -LiteralPath $v -PathType Leaf)) { $manifests.Add($v) }
                    }
                }
                catch { }
            }
        }
    }

    $ids = [System.Collections.Generic.List[string]]::new()
    foreach ($m in @($manifests | Select-Object -Unique)) {
        try {
            # -ErrorAction Stop: this script runs with $ErrorActionPreference = 'Continue', under
            # which Get-Content's failure is NON-TERMINATING - it skips the catch entirely and
            # writes to the error stream, where it corrupts -Json output.
            $j = Get-Content -LiteralPath $m -Raw -ErrorAction Stop | ConvertFrom-Json
            foreach ($o in @($j.allowed_origins)) {
                $mm = [regex]::Match([string] $o, 'chrome-extension://([a-p]{32})')
                if ($mm.Success) { $ids.Add($mm.Groups[1].Value) }
            }
        }
        catch { }
    }

    [pscustomobject]@{
        Ids       = @($ids | Select-Object -Unique)
        Manifests = @($manifests | Select-Object -Unique)
    }
}

# ---------------------------------------------------------------------------
# 3. Is one of them installed in THIS user's profile, and is it enabled?
# ---------------------------------------------------------------------------
function Test-ExtensionInProfile {
    param([Parameter(Mandatory)] $Spec, [string[]] $Ids)

    $root = if ($UserDataRoot) { $UserDataRoot }
            else { Join-Path ([Environment]::GetEnvironmentVariable('LOCALAPPDATA')) $Spec.UserData }

    if (-not (Test-Path -LiteralPath $root -PathType Container)) {
        return [pscustomobject]@{ Found = $false; Profile = $null; Id = $null; Enabled = 'unknown'
            Detail = "no browser profile folder at $root - this user has never run $($Spec.Display)" }
    }

    $profiles = @(Get-ChildItem -LiteralPath $root -Directory -ErrorAction SilentlyContinue |
        Where-Object { $_.Name -eq 'Default' -or $_.Name -like 'Profile *' -or $_.Name -like 'Profile*' })

    foreach ($p in $profiles) {
        $extRoot = Join-Path $p.FullName 'Extensions'
        if (-not (Test-Path -LiteralPath $extRoot -PathType Container)) { continue }
        foreach ($id in @($Ids)) {
            if (-not (Test-Path -LiteralPath (Join-Path $extRoot $id) -PathType Container)) { continue }

            # Enabled state, best effort, read from `Secure Preferences` (where a webstore install
            # lands) or `Preferences`.
            #
            # TWO SHAPES, and only the second one exists on current Chrome. The documented-everywhere
            # `state` property (1 = enabled, 0 = disabled) was ABSENT from every extension on
            # Chrome 159 when this was checked, 2026-12-15 - all ten carried `disable_reasons`
            # instead, empty for the enabled ones. Keying on `state` alone therefore reported
            # "enabled state could not be read" for a perfectly enabled extension, on the machine
            # this check was written for. Both are read; `state` first, because where it exists it
            # is unambiguous.
            #
            # When neither can be read we say "unknown" rather than guessing. An extension reported
            # as disabled when it is not sends someone to fix something that is not broken, which
            # is the same class of mistake as "Studio is not installed".
            $enabled = 'unknown'
            foreach ($prefFile in 'Secure Preferences', 'Preferences') {
                $pf = Join-Path $p.FullName $prefFile
                if (-not (Test-Path -LiteralPath $pf -PathType Leaf)) { continue }
                try {
                    $prefs = Get-Content -LiteralPath $pf -Raw -ErrorAction Stop | ConvertFrom-Json
                    $settings = $prefs.extensions.settings
                    if (-not ($settings -and $settings.PSObject.Properties[$id])) { continue }
                    $st = $settings.$id

                    if ($st.PSObject.Properties['state']) {
                        $enabled = if ([int] $st.state -eq 1) { 'yes' } else { 'no' }
                        break
                    }
                    if ($st.PSObject.Properties['disable_reasons']) {
                        $reasons = @($st.disable_reasons | Where-Object { $_ -and $_ -ne 0 })
                        $enabled = if ($reasons.Count -eq 0) { 'yes' } else { 'no' }
                        break
                    }
                }
                catch { }
            }

            return [pscustomobject]@{ Found = $true; Profile = $p.Name; Id = $id; Enabled = $enabled
                Detail = "$id in profile '$($p.Name)'" }
        }
    }

    [pscustomobject]@{ Found = $false; Profile = $null; Id = $null; Enabled = 'unknown'
        Detail = ("none of the $(@($Ids).Count) allowed extension id(s) is present in any of the " +
                  "$($profiles.Count) profile(s) under $root") }
}

# ---------------------------------------------------------------------------
# 4. The capture tool itself.
#
# THE BRIEF ASKED FOR MORE THAN THIS, AND THE REPO FORBIDS IT. The brief's functional check is to
# "run the capture CLI's lightest read (e.g. list or snapshot the window) through `uip rpa uia`".
# AGENTS.md, Tooling, and the `web` skill both quote the co-versioned package docs:
#
#     Never manually call internal selector-building `uip rpa uia` CLIs. Direct calls bypass
#     improvement and OR registration, leaving fragile unregistered selectors.
#
# and record that `uip rpa uia --help` "deliberately exposes no standard subcommands". So a
# snapshot call here would be the forbidden thing, written into a script, against a surface this
# repo is not allowed to enumerate. AGENTS.md wins over the brief.
#
# What is sanctioned, and is what this runs, is the SMOKE TEST the rest of the repo already uses:
# does `uip rpa uia --project-dir <dir> --help` list its subcommands? A yes needs both UI
# Automation packages at the capture pin AND a Studio session with the project open, so it is a
# real end-to-end check of the capture toolchain - it just does not touch the page.
#
# The honest consequence, stated rather than implied: THE FIRST REAL CAPTURE IS THE FUNCTIONAL
# PROOF that the extension talks to the page. The checks above are static, and they are the ones
# that distinguish "ready" from "needs a person" - which is the decision this script exists for.
# ---------------------------------------------------------------------------
function Test-CaptureSmokeTest {
    if ($CaptureSmokeTest) { return $CaptureSmokeTest }
    if (-not $ProjectPath) { return 'skip' }
    if (-not (Get-Command 'uip' -ErrorAction SilentlyContinue)) { return 'skip' }
    $out = & uip rpa uia --project-dir $ProjectPath --help 2>$null | Out-String
    if ($out -match '(?m)^\s*│\s*(snapshot|interact|target-app|object-repository)\b') { return 'yes' }
    return 'no'
}

# ---------------------------------------------------------------------------
# Run the checks
# ---------------------------------------------------------------------------
$wanted = if ($Browser -eq 'auto') { @('chrome', 'edge') } else { @($Browser) }

$spec = $null
$found = $null
foreach ($w in $wanted) {
    $candidate = Find-Browser -Spec $script:BrowserSpec[$w]
    if ($candidate.Found) { $spec = $script:BrowserSpec[$w]; $found = $candidate; break }
    if (-not $found) { $spec = $script:BrowserSpec[$w]; $found = $candidate }
}

if ($found.Found) {
    $ver = try { (Get-Item -LiteralPath $found.Path).VersionInfo.ProductVersion } catch { $null }
    Note ok $spec.Display ("$($found.Path)$(if ($ver) { " (version $ver)" }) - found by $($found.Source)")
}
else {
    Note fail $spec.Display $found.Message
}

$extIds = Get-UiPathExtensionId -Spec $spec
if ($extIds.Manifests.Count -gt 0) {
    Note ok 'UiPath native host' ("registered for $($spec.Display): " + ($extIds.Manifests -join '; ') +
        " - $($extIds.Ids.Count) allowed extension id(s), read from the manifest")
}
else {
    Note fail 'UiPath native host' ("not registered for $($spec.Display). Checked " +
        ($spec.HostKeyRoots -join ', ') + " for " + ($script:UiPathHostNames -join ' / ') +
        '. Without it the extension cannot reach UiPath even when the browser shows it as installed')
}

$ext = if ($extIds.Ids.Count -gt 0) { Test-ExtensionInProfile -Spec $spec -Ids $extIds.Ids }
       else { [pscustomobject]@{ Found = $false; Profile = $null; Id = $null; Enabled = 'unknown'
                                 Detail = 'no allowed extension ids to look for (no native host manifest)' } }
if ($ext.Found) {
    $enabledText = switch ($ext.Enabled) {
        'yes' { 'enabled' }
        'no' { 'DISABLED in this profile' }
        default { 'enabled state could not be read - the functional check is what counts' }
    }
    if ($ext.Enabled -eq 'no') { Note fail 'UiPath extension' "$($ext.Detail) - $enabledText" }
    else { Note ok 'UiPath extension' "$($ext.Detail) - $enabledText" }
}
else {
    Note fail 'UiPath extension' $ext.Detail
}

$smoke = Test-CaptureSmokeTest
switch ($smoke) {
    'yes' { Note ok 'capture toolchain' '`uip rpa uia` lists its subcommands' }
    'no' { Note fail 'capture toolchain' ('`uip rpa uia` lists no subcommands - the capture pin, or no Studio ' +
            'session with this project open. See preflight') }
    default { Note skip 'capture toolchain' 'not checked - no -ProjectPath, or uip not on PATH' }
}

Note skip 'the robot''s own session' ('NOT CHECKABLE FROM HERE. Everything above is about THIS PC and ' +
    'THE CURRENT USER. Whether the extension exists for the service account''s profile on the ' +
    'unattended machine stays an open item for stage 7b/8')

# ---------------------------------------------------------------------------
# The decision
# ---------------------------------------------------------------------------
$blocking = @($script:Checks | Where-Object { $_.State -eq 'fail' })
$staticOk = -not ($blocking | Where-Object { $_.Check -in @($spec.Display, 'UiPath extension', 'UiPath native host') })

$decision = 'needs-a-person'
$say = ''

if (-not $found.Found) {
    $decision = 'browser-not-found'
    $say = ("I could not find $($spec.Display) on this PC. Which browser will the robot use, and " +
            'where is it installed? (Nothing is broken - I just need the path.)')
}
elseif (-not $staticOk) {
    $decision = 'extension-missing-or-disabled'
    $say = ("$($spec.Display) is installed, but the UiPath browser extension is not ready for your " +
            'profile. Install or enable it - UiPath Studio''s Tools / Setup Extensions page, or ' +
            'UiPath Assistant - then type `/start next` and I will re-check. I will not change your ' +
            'browser settings myself.')
}
elseif ($smoke -eq 'no') {
    $decision = 'capture-toolchain-not-ready'
    $say = ('The browser and the UiPath extension are ready, but the capture tool is not: ' +
            '`uip rpa uia` lists no subcommands. That is the capture pin or a missing Studio ' +
            'session, not the browser. Run preflight; the steps are in the `web` skill, ' +
            'references/capture-troubleshooting.md.')
}
elseif (-not $StartUrl) {
    $decision = 'need-the-start-url'
    $say = 'Everything on this PC is ready. I need the start URL from the solution design.'
}
elseif ($LoginRequired -eq 'no') {
    $decision = 'ready-open-and-continue'
    $say = ("$($spec.Display) and the UiPath extension are ready; I've opened $StartUrl and I'm " +
            'capturing.')
}
elseif ($LoginRequired -eq 'yes') {
    $decision = 'ready-pause-for-login'
    $say = ("Please log in on the page I've opened ($StartUrl), with the robot's account (not an " +
            'admin account), then type `/start next`. I will never ask you to type a password here.')
}
else {
    $decision = 'need-the-login-answer'
    $say = ("$($spec.Display) and the UiPath extension are ready. One thing the solution design " +
            "does not say: does $StartUrl need a login? If it does not, I can open it and carry " +
            'on without stopping.')
}

# Open the page - a NEW WINDOW, never reusing or closing an existing one. `web` rule 6: never
# KillProcess chrome. The person may be working in that browser.
$opened = $false
if ($OpenUrl -and $found.Found -and $StartUrl -and $decision -in 'ready-open-and-continue', 'ready-pause-for-login') {
    try {
        Start-Process -FilePath $found.Path -ArgumentList '--new-window', $StartUrl | Out-Null
        $opened = $true
    }
    catch {
        Note warn 'opening the page' "could not start $($found.Path): $($_.Exception.Message)"
    }
}

$result = [pscustomobject]@{
    Browser       = $spec.Key
    BrowserPath   = $found.Path
    BrowserFound  = $found.Found
    ExtensionId   = $ext.Id
    ExtensionProfile = $ext.Profile
    ExtensionEnabled = $ext.Enabled
    NativeHosts   = $extIds.Manifests
    AllowedIdCount = $extIds.Ids.Count
    CaptureSmokeTest = $smoke
    StartUrl      = $StartUrl
    LoginRequired = $LoginRequired
    Decision      = $decision
    SayToThePerson = $say
    Opened        = $opened
    Checks        = @($script:Checks)
}

if ($Json) {
    $result | ConvertTo-Json -Depth 6
}
else {
    Write-Host ''
    Write-Host 'Browser readiness - nothing here changes your browser settings.' -ForegroundColor Cyan
    Write-Host ''
    foreach ($c in $script:Checks) {
        $colour = switch ($c.State) { 'ok' { 'Green' } 'warn' { 'Yellow' } 'fail' { 'Red' } 'skip' { 'DarkGray' } }
        Write-Host ('{0,-6} {1,-22} {2}' -f $c.State.ToUpper(), $c.Check, $c.Detail) -ForegroundColor $colour
    }
    Write-Host ''
    Write-Host "Decision: $decision" -ForegroundColor Cyan
    Write-Host "Say: $say"
    if ($opened) { Write-Host "Opened $StartUrl in a new window." -ForegroundColor Green }
    Write-Host ''
}

exit ($(if ($decision -eq 'ready-open-and-continue') { 0 } else { 1 }))
