#Requires -Version 7.0
<#
.SYNOPSIS
    Proves find-uipath-tools.ps1 finds Studio and UiRobot wherever they are, and never reports a
    missed path as "not installed".

.DESCRIPTION
    The defect this suite exists for was not a crash. `preflight` tested three fixed paths under
    `...\UiPath\Studio\`, missed a real install under `...\UiPathPlatform\Studio\<version>\`, and
    a person was told "Studio is not installed" on a PC where it was running. Two stages stopped
    short of L3 for a wrong sentence.

    So every case asserts the SOURCE as well as the path. "It found something" is not the
    assertion -- a discovery function that fell through to a lucky known layout when the
    environment variable should have answered is wrong in a way that only shows up on the next
    machine, where the known layout is absent.

    HOW THE MACHINE IS FAKED. `find-uipath-tools.ps1` takes a context object holding one
    scriptblock per call that reaches outside the filesystem: the environment, `uip rpa instances
    list`, Get-Process, Win32_Service, the registry uninstall keys, Get-Command, and the roots for
    the known-layout search. A case replaces all of them. What is NOT faked is the filesystem --
    each case materialises a real directory tree of placeholder executables in a temp folder, and
    the layout walking, version sorting and beside-Studio derivation run against it for real. That
    is deliberate: the layout logic is the part that was wrong, and a stubbed Test-Path would
    assert nothing about it.

    Because the roots are stubbed too, a case cannot accidentally pass on the HOST machine's real
    UiPath install. A fixture that found `C:\Program Files\UiPathPlatform\...` would be reporting
    the test runner's PC, not the fixture.

    NOT under tests/fixtures/. That suite asserts one directory per `validate-project` RULE and
    fails on any directory that is not one -- the same reason run-capture-pin.ps1 is separate.

.PARAMETER Case
    Run only the named case directory(ies). Default: all.

.PARAMETER KeepTemp
    Leave the materialised trees on disk and print the path.

.OUTPUTS
    One line per assertion. Exit 0 when every assertion holds, 1 otherwise.

.EXAMPLE
    pwsh -NoProfile -File tests/run-tool-discovery.ps1
#>
[CmdletBinding()]
param(
    [string[]] $Case,
    [switch] $KeepTemp
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$here = Split-Path -Parent $PSCommandPath
$repo = Split-Path -Parent $here
$script:Target = Join-Path $repo '.claude/skills/project-scaffolding/scripts/find-uipath-tools.ps1'
$caseRoot = Join-Path $here 'tool-discovery'

if (-not (Test-Path -LiteralPath $script:Target)) { throw "find-uipath-tools.ps1 not found at $script:Target" }
if (-not (Test-Path -LiteralPath $caseRoot)) { throw "no cases at $caseRoot" }

. $script:Target

$caseDirs = @(Get-ChildItem -LiteralPath $caseRoot -Directory | ForEach-Object Name | Sort-Object)
if ($Case) {
    $unknown = @($Case | Where-Object { $_ -notin $caseDirs })
    if ($unknown) { throw "no such case: $($unknown -join ', ')" }
    $caseDirs = @($caseDirs | Where-Object { $_ -in $Case })
}
if ($caseDirs.Count -eq 0) { throw "no case directories under $caseRoot" }

$tempRoot = Join-Path ([System.IO.Path]::GetTempPath()) ("tool-discovery-" + [guid]::NewGuid().ToString('N').Substring(0, 8))
New-Item -ItemType Directory -Path $tempRoot -Force | Out-Null

$results = [System.Collections.Generic.List[object]]::new()
function Add-Result([string] $CaseName, [string] $Assertion, [bool] $Pass, [string] $Detail) {
    $results.Add([pscustomobject]@{ Case = $CaseName; Assertion = $Assertion; Pass = $Pass; Detail = $Detail })
}

# {WORK} is the case's materialised tree. Every path in a case.json is written with it, so a
# fixture reads as a path and nothing has to be inferred from whether a string looks relative.
#
# Separators are normalised to the PLATFORM's, not to `\`. UiPath installs on Windows only, but
# this suite runs on the Linux CI runner, where `\` is an ordinary character in a file name --
# write `ProgramFiles\UiPath` there and you create one file with a backslash in its name, every
# Test-Path misses, and all ten cases fail for a reason that has nothing to do with the code.
# Fixtures are therefore written with `/` and converted here.
$script:Sep = [string] [IO.Path]::DirectorySeparatorChar

# Every separator, whichever way it was written, becomes the platform's. Note that `\` is not
# special in a .NET replacement string (only `$` is), so this is safe on Windows too.
function ConvertTo-PlatformPath {
    param([string] $Text)
    if ($null -eq $Text) { return $null }
    $Text -replace '[\\/]', $script:Sep
}

function Expand-Token {
    param([string] $Text, [string] $Work)
    if ($null -eq $Text) { return $null }
    # .Replace, not -replace: the substituted value is a filesystem path, and `$` in a -replace
    # REPLACEMENT string is a capture-group reference.
    ConvertTo-PlatformPath ($Text.Replace('{WORK}', $Work))
}

function Get-CaseProp {
    param($Object, [string] $Name, $Default = $null)
    if ($Object -and $Object.PSObject.Properties[$Name] -and $null -ne $Object.$Name) { return $Object.$Name }
    return $Default
}

try {
    foreach ($name in $caseDirs) {
        $dir = Join-Path $caseRoot $name
        $cfgPath = Join-Path $dir 'case.json'
        if (-not (Test-Path -LiteralPath $cfgPath)) {
            Add-Result $name 'case.json' $false 'missing - a case has to say what it expects'
            continue
        }
        if (-not (Test-Path -LiteralPath (Join-Path $dir 'notes.md'))) {
            Add-Result $name 'notes.md' $false 'missing - a case has to say what it is for'
            continue
        }
        $cfg = Get-Content -LiteralPath $cfgPath -Raw | ConvertFrom-Json

        # --- materialise the fake install tree -------------------------------
        $work = Join-Path $tempRoot $name
        New-Item -ItemType Directory -Path $work -Force | Out-Null
        foreach ($rel in @(Get-CaseProp $cfg 'tree' @())) {
            $full = Join-Path $work (ConvertTo-PlatformPath $rel)
            New-Item -ItemType Directory -Path (Split-Path -Parent $full) -Force | Out-Null
            # 0 bytes on purpose: no VersionInfo, so the version has to come from the path, which
            # is what the real new-layout install makes it do anyway.
            Set-Content -LiteralPath $full -Value '' -NoNewline
        }

        $agentsMd = Get-CaseProp $cfg 'agentsMd' $null
        if ($agentsMd) {
            Set-Content -LiteralPath (Join-Path $work 'AGENTS.md') -Value (Expand-Token $agentsMd $work)
        }

        # --- build the fake machine ------------------------------------------
        $ctx = New-UiPathDiscoveryContext

        $envMap = @{}
        foreach ($p in (Get-CaseProp $cfg 'env' ([pscustomobject]@{})).PSObject.Properties) {
            $envMap[$p.Name] = Expand-Token ([string] $p.Value) $work
        }
        $ctx.GetEnv = { param([string] $Name) if ($envMap.ContainsKey($Name)) { $envMap[$Name] } else { $null } }.GetNewClosure()

        $instances = @(Get-CaseProp $cfg 'instances' @())
        $ctx.GetStudioInstances = { $instances }.GetNewClosure()

        $processPaths = @{}
        foreach ($p in (Get-CaseProp $cfg 'processPaths' ([pscustomobject]@{})).PSObject.Properties) {
            $processPaths[[string] $p.Name] = Expand-Token ([string] $p.Value) $work
        }
        $ctx.GetProcessPath = { param([int] $ProcessId)
            $k = [string] $ProcessId
            if ($processPaths.ContainsKey($k)) { $processPaths[$k] } else { $null }
        }.GetNewClosure()

        $processByName = @{}
        foreach ($p in (Get-CaseProp $cfg 'processByName' ([pscustomobject]@{})).PSObject.Properties) {
            $processByName[$p.Name] = @(@($p.Value) | ForEach-Object { Expand-Token ([string] $_) $work })
        }
        $ctx.GetProcessPathsByName = { param([string] $Name)
            if ($processByName.ContainsKey($Name)) { @($processByName[$Name]) } else { @() }
        }.GetNewClosure()

        $services = @(@(Get-CaseProp $cfg 'services' @()) | ForEach-Object {
                [pscustomobject]@{
                    Name        = [string] (Get-CaseProp $_ 'Name' '')
                    DisplayName = [string] (Get-CaseProp $_ 'DisplayName' '')
                    PathName    = Expand-Token ([string] (Get-CaseProp $_ 'PathName' '')) $work
                }
            })
        $ctx.GetServices = { $services }.GetNewClosure()

        $registry = @(@(Get-CaseProp $cfg 'registry' @()) | ForEach-Object {
                [pscustomobject]@{
                    DisplayName     = [string] (Get-CaseProp $_ 'DisplayName' '')
                    DisplayVersion  = [string] (Get-CaseProp $_ 'DisplayVersion' '')
                    InstallLocation = Expand-Token ([string] (Get-CaseProp $_ 'InstallLocation' '')) $work
                    UninstallString = Expand-Token ([string] (Get-CaseProp $_ 'UninstallString' '')) $work
                    DisplayIcon     = Expand-Token ([string] (Get-CaseProp $_ 'DisplayIcon' '')) $work
                }
            })
        $ctx.GetUninstallEntries = { $registry }.GetNewClosure()

        $pathMap = @{}
        foreach ($p in (Get-CaseProp $cfg 'pathCommand' ([pscustomobject]@{})).PSObject.Properties) {
            $pathMap[$p.Name] = Expand-Token ([string] $p.Value) $work
        }
        $ctx.GetCommandPath = { param([string] $Name) if ($pathMap.ContainsKey($Name)) { $pathMap[$Name] } else { $null } }.GetNewClosure()

        # The roots for the known-layout search. Stubbed, so a case can never pass by finding the
        # HOST's real UiPath install. A case that wants no known layout at all leaves them unset.
        $rootCfg = Get-CaseProp $cfg 'roots' ([pscustomobject]@{})
        $ctx.Roots = [pscustomobject]@{
            ProgramFiles    = Expand-Token ([string] (Get-CaseProp $rootCfg 'ProgramFiles' '')) $work
            ProgramFilesX86 = Expand-Token ([string] (Get-CaseProp $rootCfg 'ProgramFilesX86' '')) $work
            LocalAppData    = Expand-Token ([string] (Get-CaseProp $rootCfg 'LocalAppData' '')) $work
        }
        $ctx.Cache = @{}

        # --- run ---------------------------------------------------------------
        $argsCfg = Get-CaseProp $cfg 'args' ([pscustomobject]@{})
        $found = Find-UiPathTools `
            -StudioPath (Expand-Token ([string] (Get-CaseProp $argsCfg 'StudioPath' '')) $work) `
            -RobotPath (Expand-Token ([string] (Get-CaseProp $argsCfg 'RobotPath' '')) $work) `
            -ProjectPath $(if (Get-CaseProp $argsCfg 'ProjectPath' $null) { $work } else { '' }) `
            -SearchRoot (Expand-Token ([string] (Get-CaseProp $argsCfg 'SearchRoot' '')) $work) `
            -Context $ctx

        # --- assert ------------------------------------------------------------
        foreach ($prodProp in (Get-CaseProp $cfg 'expect' ([pscustomobject]@{})).PSObject.Properties) {
            $product = $prodProp.Name
            $want = $prodProp.Value
            $got = $found.$product

            $wantFound = [bool] (Get-CaseProp $want 'found' $false)
            Add-Result $name "$product found" ($got.Found -eq $wantFound) `
                $(if ($got.Found -eq $wantFound) { "$($got.Found)" } else { "expected Found=$wantFound, got $($got.Found)" })

            if ($wantFound) {
                $wantEnds = [string] (Get-CaseProp $want 'pathEndsWith' '')
                if ($wantEnds) {
                    $normalised = ConvertTo-PlatformPath ([string] $got.Path)
                    $wantNorm = ConvertTo-PlatformPath $wantEnds
                    $ok = $normalised.EndsWith($wantNorm, [StringComparison]::OrdinalIgnoreCase)
                    Add-Result $name "$product path" $ok `
                        $(if ($ok) { $wantNorm } else { "expected to end with '$wantNorm', got '$normalised'" })
                }

                $wantSource = [string] (Get-CaseProp $want 'source' '')
                if ($wantSource) {
                    $ok = ($got.Source -eq $wantSource)
                    Add-Result $name "$product source" $ok `
                        $(if ($ok) { $wantSource } else { "expected source '$wantSource', got '$($got.Source)' ($($got.SourceLabel))" })
                }

                $wantVersion = [string] (Get-CaseProp $want 'version' '')
                if ($wantVersion) {
                    $ok = ($got.Version -eq $wantVersion)
                    Add-Result $name "$product version" $ok `
                        $(if ($ok) { $wantVersion } else { "expected '$wantVersion', got '$($got.Version)'" })
                }

                $wantAlt = Get-CaseProp $want 'alternatives' $null
                if ($null -ne $wantAlt) {
                    $ok = ($got.Alternatives.Count -eq [int] $wantAlt)
                    Add-Result $name "$product other installs" $ok `
                        $(if ($ok) { "$wantAlt reported" } else { "expected $wantAlt, got $($got.Alternatives.Count): $($got.Alternatives -join '; ')" })
                }
            }

            # The message assertions matter most on the NOT-found path: that is where the false
            # "not installed" was produced, and where the exact replacement wording is the fix.
            # .Contains, NOT -like. In a PowerShell wildcard pattern the BACKTICK is the escape
            # character and `[`/`]` are a character class, so a needle quoting a command or a
            # version pin silently matches something other than itself. These needles are literal
            # strings lifted from the script's own messages.
            $text = (@($got.Message) + @($got.Notes)) -join ' '
            foreach ($needle in @(Get-CaseProp $want 'messageContains' @())) {
                $ok = $text.Contains([string] $needle)
                Add-Result $name "$product says '$needle'" $ok $(if ($ok) { 'yes' } else { "MISSING from: $text" })
            }
            foreach ($needle in @(Get-CaseProp $want 'messageNotContains' @())) {
                $ok = -not $text.Contains([string] $needle)
                Add-Result $name "$product never says '$needle'" $ok `
                    $(if ($ok) { 'correct' } else { "PRESENT in: $text" })
            }
        }
    }
}
finally {
    if ($KeepTemp) { Write-Host "`ntrees left at: $tempRoot" -ForegroundColor Cyan }
    else { Remove-Item -LiteralPath $tempRoot -Recurse -Force -ErrorAction SilentlyContinue }
}

# ---------------------------------------------------------------------------
# Wiring check: dot-sourcing discovery into preflight must not break preflight.
#
# Every case above tests find-uipath-tools in ISOLATION, and all of them passed while preflight
# was quietly broken by it. `find-uipath-tools.ps1` has its own param() block declaring
# -ProjectPath, -StudioPath and -RobotPath; dot-sourcing runs that block IN THE CALLER'S SCOPE,
# re-declaring those variables and BLANKING them. Preflight therefore reported
# "SKIP project.json checks - no -ProjectPath given" on an invocation that passed -ProjectPath:
# every project check silently disabled, on a script whose whole job is to not report things
# falsely.
#
# A unit suite could not see it, because the defect was in the seam rather than in either side.
# So this runs the real preflight against a minimal project and asserts the project checks RAN.
# It needs no `uip`, no feed and no tenant: -SkipCapture skips the only uia call, and the
# capture-pin check reads project.json alone. On a runner with no `uip` the surrounding checks
# degrade to WARN/SKIP, which is fine - this asserts one line.
$wiringProject = Join-Path $tempRoot '_preflight-wiring'
try {
    New-Item -ItemType Directory -Path $wiringProject -Force | Out-Null
    @{
        name         = 'WiringProbe'
        dependencies = [ordered]@{
            'UiPath.UIAutomation.Activities' = '[26.10.4]'
            'UiPath.UIAutomation.CLI'        = '[26.10.4]'
        }
    } | ConvertTo-Json -Depth 4 | Set-Content -LiteralPath (Join-Path $wiringProject 'project.json')

    $preflight = Join-Path $repo '.claude/skills/project-scaffolding/scripts/preflight.ps1'

    # BOUNDED. On a developer machine preflight shells out to `uip`, and `uip` can sit
    # unresponsive while Studio is restoring dependencies -- observed once, for minutes, which
    # made this suite look hung with no output. A test that can block indefinitely is a bad test,
    # so the call gets a deadline and a clear failure rather than a stall. On CI there is no
    # `uip` at all, so the same run takes about a second.
    $pfJob = Start-Job -ScriptBlock {
        param($Script, $Project)
        & pwsh -NoProfile -File $Script -ProjectPath $Project -SkipCapture -SkipFeedCheck 2>&1 | Out-String
    } -ArgumentList $preflight, $wiringProject

    if (Wait-Job $pfJob -Timeout 120) {
        $pfOut = [string] (Receive-Job $pfJob)
    }
    else {
        $pfOut = ''
        Add-Result 'preflight wiring' 'preflight answered within 120s' $false `
            'TIMED OUT - preflight hung, most likely on a `uip` call. Not a wiring failure; re-run'
    }
    Remove-Job $pfJob -Force -ErrorAction SilentlyContinue

    $sawSkip = $pfOut.Contains('no -ProjectPath given')
    Add-Result 'preflight wiring' '-ProjectPath survives the dot-source' (-not $sawSkip) `
        $(if ($sawSkip) { 'preflight said "no -ProjectPath given" - the dot-source blanked it again' } else { 'project checks ran' })

    $sawPin = $pfOut.Contains('capture pin')
    Add-Result 'preflight wiring' 'the capture-pin check reports' $sawPin `
        $(if ($sawPin) { 'reported' } else { 'MISSING - the project block did not run' })
}
catch {
    Add-Result 'preflight wiring' 'ran' $false $_.Exception.Message
}
finally {
    if (-not $KeepTemp) { Remove-Item -LiteralPath $wiringProject -Recurse -Force -ErrorAction SilentlyContinue }
}

Write-Host ''
foreach ($r in $results) {
    $tag = if ($r.Pass) { 'PASS' } else { 'FAIL' }
    $colour = if ($r.Pass) { 'Green' } else { 'Red' }
    Write-Host ("{0,-5} {1,-30} {2,-34} {3}" -f $tag, $r.Case, $r.Assertion, $r.Detail) -ForegroundColor $colour
}

$failed = @($results | Where-Object { -not $_.Pass })
Write-Host ''
Write-Host ("$($results.Count) assertion(s) over $($caseDirs.Count) case(s): " +
            "$($results.Count - $failed.Count) passed, $($failed.Count) failed.")

exit ([int] ($failed.Count -gt 0))
