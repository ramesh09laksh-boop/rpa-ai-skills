#Requires -Version 7.0
<#
.SYNOPSIS
    Finds UiPath Studio and UiRobot wherever they are installed, and says which source found them.

.DESCRIPTION
    A fixed list of install paths cannot find UiPath on this estate's machines, and a missed path
    was reported to a person as "Studio is not installed".

    That happened. On a PC with Studio RUNNING and the project OPEN, `preflight` section 5 tested
    three paths under `...\UiPath\Studio\`, found none of them, and said "not found in the usual
    locations". The agent reported "Studio is not installed" and stopped two stages short of L3.
    The actual install was:

        C:\Program Files\UiPathPlatform\Studio\27.0.207-cloud.26361\UiPath.Studio.exe
        C:\Program Files\UiPathPlatform\Robot\27.0.207-cloud.26361\UiRobot.exe

    That `UiPathPlatform\<product>\<version>\` layout was already recorded in this repo -- the
    `standards` skill, `references/end-to-end-run.md` has UiRobot 26.0.204 under it, and notes
    that `C:\Program Files\UiPath\Studio\` was correct one day and an EMPTY DIRECTORY the next.
    Machines in this estate also install to other drives and custom folders, e.g. `D:\Install\...`.

    So this script does not carry a longer list of paths. It asks the machine, in order of how
    much the answer can be trusted, and REPORTS WHICH SOURCE ANSWERED:

      1  -StudioPath / -RobotPath            the person said so. Always wins
      2  UIPATH_STUDIO_PATH / UIPATH_ROBOT_PATH   set once per PC; every script and session sees it
      3  the project's AGENTS.md Environment block  recorded by an earlier session on this PC
      4  a running Studio / UiRobot process   exact, any drive, any folder
      5  the Robot service's PathName         exact for service-mode robot installs, any drive
      6  registry uninstall entries           finds D:\Install\... without scanning drives
      7  PATH                                 cheap
      8  the known install layouts            the common defaults, newest version first

    (Robot only, between 7 and 8: beside the Studio install. UiRobot ships next to Studio in the
    old layout and in its own `Robot\` folder in the new one, so once Studio is located both are
    one Test-Path away. It sits below the service and the registry because those are exact and
    this one is a derived guess, and above the known layouts because it is a better-aimed guess.)

    WHAT IT DOES NOT DO: recursively scan whole drives. It is slow on network-mapped and large
    drives -- people here run from `U:\` -- and sources 4-6 find custom locations without it. When
    every source fails, the answer is to ASK for the path, or the parent folder, and search only
    there (-StudioPath / -RobotPath accept a folder; -SearchRoot adds one for both products).

    "NOT FOUND" IS NEVER REPORTED AS "NOT INSTALLED". The message names every source that was
    checked and how to supply the path. That distinction is the whole point of this file.

.PARAMETER StudioPath
    An explicit path to UiPath.Studio.exe, or to a folder to search for it. Wins over everything.
    A path that does not resolve is reported as an error rather than silently ignored -- the
    person typed it a moment ago.

.PARAMETER RobotPath
    The same for UiRobot.exe.

.PARAMETER ProjectPath
    A UC project folder. Enables source 3: the `Studio path` / `UiRobot path` rows of the
    project's own AGENTS.md Environment block, recorded by an earlier session on this PC.

.PARAMETER SearchRoot
    One extra folder to search, bounded, after the known layouts. This is where the answer to
    "if it is installed, give me the path, or the parent folder" goes -- e.g. `D:\Install`.

.PARAMETER Product
    Studio, Robot or Both (default).

.PARAMETER Json
    Emit the result as JSON on stdout instead of a human-readable report.

.OUTPUTS
    Without -Json, one block per product and exit 0 when everything asked for was found, 1 when
    something was not. With -Json, a single JSON object keyed by product.

    Dot-source it instead to use the functions directly:

        . ./find-uipath-tools.ps1
        $studio = Find-UiPathStudio
        $robot  = Find-UiPathRobot -StudioResult $studio

.EXAMPLE
    pwsh -NoProfile -File find-uipath-tools.ps1

.EXAMPLE
    pwsh -NoProfile -File find-uipath-tools.ps1 -Json -ProjectPath ./UC99_Something

.EXAMPLE
    pwsh -NoProfile -File find-uipath-tools.ps1 -StudioPath 'D:\Install\UiPath'
#>
[CmdletBinding()]
param(
    [string] $StudioPath,
    [string] $RobotPath,
    [string] $ProjectPath,
    [string] $SearchRoot,
    [ValidateSet('Studio', 'Robot', 'Both')] [string] $Product = 'Both',
    [switch] $Json
)

Set-StrictMode -Version Latest

# ---------------------------------------------------------------------------
# What each product is called, and where its answers come from.
# ---------------------------------------------------------------------------
$script:UiPathToolSpec = @{
    Studio = [pscustomobject]@{
        Key           = 'Studio'
        Exe           = 'UiPath.Studio.exe'
        Display       = 'UiPath Studio'
        EnvVar        = 'UIPATH_STUDIO_PATH'
        Param         = '-StudioPath'
        ProcessNames  = @('UiPath.Studio')
        AgentsRows    = @('Studio path')
        ProductFolder = 'Studio'
        RegistryNames = @('UiPath Studio', 'UiPath Platform')
    }
    Robot  = [pscustomobject]@{
        Key           = 'Robot'
        Exe           = 'UiRobot.exe'
        Display       = 'UiRobot'
        EnvVar        = 'UIPATH_ROBOT_PATH'
        Param         = '-RobotPath'
        ProcessNames  = @('UiRobot')
        AgentsRows    = @('UiRobot path', 'Robot path')
        ProductFolder = 'Robot'
        RegistryNames = @('UiPath Robot', 'UiPath Platform')
    }
}

# ---------------------------------------------------------------------------
# The machine, behind one seam.
#
# Every call that reaches outside the filesystem goes through this object, so the tests can hand
# in a fake `uip`, a fake service list and a fake registry while the directory-walking code runs
# for real against a fixture tree. Stubbing the filesystem too would leave the layout logic --
# which is the part that was wrong -- untested.
# ---------------------------------------------------------------------------
function New-UiPathDiscoveryContext {
    [CmdletBinding()]
    param()

    [pscustomobject]@{
        GetEnv = {
            param([string] $Name)
            [Environment]::GetEnvironmentVariable($Name)
        }

        ReadFile = {
            param([string] $Path)
            if ($Path -and (Test-Path -LiteralPath $Path -PathType Leaf)) {
                Get-Content -LiteralPath $Path -Raw
            }
            else { $null }
        }

        GetFileVersion = {
            param([string] $Path)
            try {
                $info = (Get-Item -LiteralPath $Path -ErrorAction Stop).VersionInfo
                if ($info.ProductVersion) { [string] $info.ProductVersion }
                elseif ($info.FileVersion) { [string] $info.FileVersion }
                else { $null }
            }
            catch { $null }
        }

        # Source 4, Studio. `uip rpa instances list` is the authoritative answer when Studio is
        # running: it reports the ProcessId, and the process knows its own image path.
        #
        # STDOUT ONLY. `uip` writes timing lines such as "[perf] process enumeration ..." to
        # STDERR, and Windows PowerShell 5.1 renders those as a red NativeCommandError that reads
        # like a crash. They are noise. `2>$null` drops them; a non-empty stderr is NEVER treated
        # as failure here. See the `standards` skill, references/troubleshooting.md.
        GetStudioInstances = {
            if (-not (Get-Command 'uip' -ErrorAction SilentlyContinue)) { return @() }
            try {
                $out = & uip rpa instances list --output json 2>$null | Out-String
                if (-not $out.Trim()) { return @() }
                $parsed = $out | ConvertFrom-Json
                if ($parsed.PSObject.Properties['Data']) { return @($parsed.Data) }
                return @($parsed)
            }
            catch { return @() }
        }

        GetProcessPath = {
            param([int] $ProcessId)
            try { (Get-Process -Id $ProcessId -ErrorAction Stop).Path } catch { $null }
        }

        # Source 4, either product, when `uip` cannot answer: the running image itself.
        GetProcessPathsByName = {
            param([string] $Name)
            try {
                @(Get-Process -Name $Name -ErrorAction Stop |
                    ForEach-Object { $_.Path } |
                    Where-Object { $_ })
            }
            catch { @() }
        }

        # Source 5. Exact for a service-mode robot install on any drive.
        #
        # NOT keyed on the service being called "UiRobot". Verified on this estate's 27.0
        # platform install: the robot's service is `UiPath RobotJS Service`, whose PathName is
        # `...\Robot\27.0.207-cloud.26361\UiPath.RobotJS.ServiceHost.exe` -- UiRobot.exe sits
        # beside it but appears nowhere in the service record. Matching on "UiRobot" alone
        # therefore found nothing on exactly the machine this source exists for. The match is on
        # a UiPath robot service, and the ANSWER is taken from the folder its binary lives in.
        GetServices = {
            try {
                @(Get-CimInstance -ClassName Win32_Service -ErrorAction Stop |
                    Select-Object Name, DisplayName, PathName)
            }
            catch { @() }
        }

        # Source 6. HKLM and HKCU, both bitnesses. InstallLocation is what finds a custom folder
        # such as D:\Install\... without a drive scan.
        #
        # HONEST LIMIT, verified 2026-12-15: the 27.0 platform installer writes `UiPath Platform`
        # with InstallLocation, UninstallString and DisplayIcon all EMPTY or pathless
        # (`MsiExec.exe /I{A05F4C21-...}`), so this source returns nothing on that machine. It
        # earns its place for installers that do record a location -- which is the custom-folder
        # `D:\Install\...` case it was added for -- and it is cheap. UninstallString and
        # DisplayIcon are read as secondary hints because some UiPath MSIs record a path in one
        # of them and nothing in InstallLocation.
        GetUninstallEntries = {
            $keys = @(
                'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*'
                'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*'
                'HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*'
                'HKCU:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*'
            )
            $out = foreach ($k in $keys) {
                try {
                    Get-ItemProperty -Path $k -ErrorAction SilentlyContinue |
                        Select-Object DisplayName, DisplayVersion, InstallLocation, UninstallString, DisplayIcon
                }
                catch { }
            }
            @($out | Where-Object { $_ -and $_.DisplayName })
        }

        GetCommandPath = {
            param([string] $Name)
            try { (Get-Command $Name -ErrorAction Stop | Select-Object -First 1).Source } catch { $null }
        }

        # Memo store for the three expensive providers. See Invoke-UiPathProvider.
        Cache = @{}

        # Source 8's roots. A LIST of roots, never a drive to walk.
        Roots = [pscustomobject]@{
            ProgramFiles   = [Environment]::GetEnvironmentVariable('ProgramFiles')
            ProgramFilesX86 = [Environment]::GetEnvironmentVariable('ProgramFiles(x86)')
            LocalAppData   = [Environment]::GetEnvironmentVariable('LOCALAPPDATA')
        }
    }
}

# ---------------------------------------------------------------------------
# Version ordering.
#
# `27.0.207-cloud.26361` vs `26.0.204-cloud.25540` sorts the wrong way as a string in the cases
# that matter (`9.x` beats `10.x`), so compare the NUMBERS. Every digit group is zero-padded to a
# fixed width and joined, which makes a plain string sort a correct numeric sort and needs no
# comparer. Six groups is more than any UiPath version carries; missing groups pad to zero so a
# shorter version sorts below a longer one with the same prefix.
# ---------------------------------------------------------------------------
function ConvertTo-UiPathVersionKey {
    [CmdletBinding()]
    param([string] $Text)

    $groups = @([regex]::Matches(([string] $Text), '\d+') | ForEach-Object { $_.Value })
    $padded = @(0..5 | ForEach-Object {
            $g = if ($_ -lt $groups.Count) { $groups[$_] } else { '0' }
            # A pathological 20-digit run would overflow [long]; clamp rather than throw.
            if ($g.Length -gt 18) { $g = $g.Substring(0, 18) }
            '{0:D19}' -f [long] $g
        })
    $padded -join '.'
}

function Get-UiPathProp {
    param($Object, [string] $Name)
    if ($null -eq $Object) { return $null }
    if ($Object.PSObject.Properties[$Name]) { return $Object.$Name }
    return $null
}

# Studio and Robot are resolved in one call and both read the registry, so the enumeration is
# memoised per context. Measured on this machine: Win32_Service 1.8 s, the uninstall keys 0.4 s,
# `uip rpa instances list` 0.7 s. Paying that twice is what turns a readable preflight into one
# that looks hung.
function Invoke-UiPathProvider {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)] $Context,
        [Parameter(Mandatory)] [string] $Name
    )
    if (-not $Context.PSObject.Properties['Cache'] -or $null -eq $Context.Cache) {
        return @(& $Context.$Name)
    }
    if (-not $Context.Cache.ContainsKey($Name)) {
        $Context.Cache[$Name] = @(& $Context.$Name)
    }
    @($Context.Cache[$Name])
}

# ---------------------------------------------------------------------------
# Resolving "a path someone gave me" to an executable.
#
# It may be the .exe itself, the folder holding it, or the folder ABOVE the version folders
# (`D:\Install\UiPathPlatform`). All three are things a person reasonably types, so all three
# work -- bounded to -Depth, which is a targeted search inside one folder and not a drive scan.
# ---------------------------------------------------------------------------
function Resolve-UiPathExePath {
    [CmdletBinding()]
    param(
        [string] $PathOrFolder,
        [string] $ExeName,
        [int] $Depth = 4
    )

    if (-not $PathOrFolder) { return @() }

    if (Test-Path -LiteralPath $PathOrFolder -PathType Leaf) {
        if ([IO.Path]::GetFileName($PathOrFolder) -ieq $ExeName) {
            return @((Resolve-Path -LiteralPath $PathOrFolder).Path)
        }
        # A file, but the wrong one. Say nothing here; the caller reports the mismatch.
        return @()
    }

    if (Test-Path -LiteralPath $PathOrFolder -PathType Container) {
        $hits = @(Get-ChildItem -LiteralPath $PathOrFolder -Recurse -Depth $Depth -Filter $ExeName `
                -File -ErrorAction SilentlyContinue | ForEach-Object { $_.FullName })
        return @(Sort-UiPathCandidate $hits)
    }

    return @()
}

# Newest first, by the numeric key of the whole path -- the version lives in a folder name, so the
# path is the only place to read it before the file is opened.
function Sort-UiPathCandidate {
    [CmdletBinding()]
    param([string[]] $Paths)

    @($Paths | Where-Object { $_ } | Sort-Object -Unique |
        Sort-Object -Property @{ Expression = { ConvertTo-UiPathVersionKey $_ } } -Descending)
}

# ---------------------------------------------------------------------------
# Source 8: the known layouts.
#
# Expressed as globs over a short list of roots. `UiPath\Studio\` holds UiRobot.exe as well as
# Studio in the old per-machine layout, which is why that entry is not Studio-only.
# ---------------------------------------------------------------------------
function Get-UiPathKnownLayoutCandidate {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)] $Spec,
        [Parameter(Mandatory)] $Context
    )

    $roots = $Context.Roots
    $globs = [System.Collections.Generic.List[string]]::new()

    # Built with nested Join-Path rather than embedded backslashes: UiPath only installs on
    # Windows, but this suite's fixtures run on the Linux CI runner, where a literal `\` is part
    # of a FILE NAME rather than a separator and every layout silently stops matching.
    foreach ($root in @($roots.ProgramFiles, $roots.ProgramFilesX86)) {
        if (-not $root) { continue }
        # New layout: UiPathPlatform\<product>\<version>\
        $globs.Add((Join-Path (Join-Path (Join-Path $root 'UiPathPlatform') $Spec.ProductFolder) '*'))
        # Old layout: UiPath\Studio\ -- Studio and UiRobot together
        $globs.Add((Join-Path (Join-Path $root 'UiPath') 'Studio'))
    }
    if ($roots.LocalAppData) {
        $globs.Add((Join-Path (Join-Path (Join-Path $roots.LocalAppData 'Programs') 'UiPath') 'Studio'))
    }

    $found = [System.Collections.Generic.List[string]]::new()
    foreach ($glob in $globs) {
        $dirs = @(Get-ChildItem -Path $glob -Directory -ErrorAction SilentlyContinue |
                ForEach-Object { $_.FullName })
        # A glob with no wildcard resolves to the directory itself, which Get-ChildItem -Directory
        # would list the CONTENTS of rather than return. Handle the literal case separately.
        if ($glob -notmatch '[*?]' -and (Test-Path -LiteralPath $glob -PathType Container)) {
            $dirs = @($glob)
        }
        foreach ($d in $dirs) {
            $exe = Join-Path $d $Spec.Exe
            if (Test-Path -LiteralPath $exe -PathType Leaf) { $found.Add($exe) }
        }
    }

    Sort-UiPathCandidate $found.ToArray()
}

# ---------------------------------------------------------------------------
# Source 6: registry uninstall entries -> InstallLocation -> the exe inside it.
# ---------------------------------------------------------------------------
function Get-UiPathRegistryCandidate {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)] $Spec,
        [Parameter(Mandatory)] $Context
    )

    $entries = @(Invoke-UiPathProvider -Context $Context -Name 'GetUninstallEntries')
    $found = [System.Collections.Generic.List[string]]::new()

    foreach ($e in $entries) {
        $name = [string] (Get-UiPathProp $e 'DisplayName')
        if (-not $name) { continue }
        $matched = $false
        foreach ($wanted in $Spec.RegistryNames) {
            if ($name -like "*$wanted*") { $matched = $true; break }
        }
        if (-not $matched) { continue }

        # InstallLocation first; then the two places a UiPath MSI sometimes records a path when
        # InstallLocation is blank. `MsiExec.exe /I{GUID}` carries no path and is skipped by the
        # Test-Path below rather than by a special case.
        $hints = @(
            (Get-UiPathProp $e 'InstallLocation')
            (Get-UiPathProp $e 'DisplayIcon')
            (Get-UiPathProp $e 'UninstallString')
        )
        foreach ($hint in $hints) {
            $loc = [string] $hint
            if (-not $loc) { continue }
            # DisplayIcon is "<path>,<index>"; UninstallString may be quoted and carry arguments.
            $loc = ($loc -split ',')[0].Trim().Trim('"').TrimEnd('\')
            if (-not $loc) { continue }
            if (Test-Path -LiteralPath $loc -PathType Leaf) { $loc = Split-Path -Parent $loc }
            if (-not ($loc -and (Test-Path -LiteralPath $loc -PathType Container))) { continue }

            foreach ($hit in (Resolve-UiPathExePath -PathOrFolder $loc -ExeName $Spec.Exe -Depth 4)) {
                $found.Add($hit)
            }
            if ($found.Count -gt 0) { break }
        }
    }

    Sort-UiPathCandidate $found.ToArray()
}

# ---------------------------------------------------------------------------
# Source 3: the project's own AGENTS.md Environment block.
#
# `| **UiRobot path** | C:\... |`. A recorded path is a cache, not a guarantee: end-to-end-run.md
# records `C:\Program Files\UiPath\Studio\` being correct on one day and an empty directory the
# next. So a recorded path that no longer resolves is REPORTED AND STEPPED OVER, never trusted
# and never fatal. Template placeholders ("found by preflight", "<something>") are not paths.
# ---------------------------------------------------------------------------
function Get-UiPathAgentsMdCandidate {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)] $Spec,
        [Parameter(Mandatory)] $Context,
        [string] $ProjectPath
    )

    if (-not $ProjectPath) { return @() }
    $agents = Join-Path $ProjectPath 'AGENTS.md'
    $text = & $Context.ReadFile $agents
    if (-not $text) { return @() }

    $values = [System.Collections.Generic.List[string]]::new()
    foreach ($row in $Spec.AgentsRows) {
        $m = [regex]::Match($text, '(?im)^\|\s*\*{0,2}' + [regex]::Escape($row) + '\*{0,2}\s*\|\s*([^|]+?)\s*\|')
        if (-not $m.Success) { continue }
        $v = $m.Groups[1].Value.Trim().Trim('`')
        if (-not $v) { continue }
        if ($v -match '^<.*>$' -or $v -match '(?i)found by preflight|not found|unknown|n/?a|tbd') { continue }
        $values.Add($v)
    }
    @($values)
}

# ---------------------------------------------------------------------------
# The resolver.
# ---------------------------------------------------------------------------
function Resolve-UiPathTool {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)] [ValidateSet('Studio', 'Robot')] [string] $Product,
        [string] $ExplicitPath,
        [string] $ProjectPath,
        [string] $SearchRoot,
        $StudioResult,
        $Context
    )

    if (-not $Context) { $Context = New-UiPathDiscoveryContext }
    $spec = $script:UiPathToolSpec[$Product]

    $checked = [System.Collections.Generic.List[string]]::new()
    $notes = [System.Collections.Generic.List[string]]::new()
    $alternatives = @()

    function New-Result {
        param([string] $Path, [string] $Source, [string] $SourceLabel, [string[]] $Alternatives)
        $version = & $Context.GetFileVersion $Path
        # ProductVersion on these binaries carries the whole build stamp --
        # `27.0.207-cloud.26361+Branch.release-s207.Sha.09b794e2...` twice over. Everything after
        # `+` is SemVer build metadata and is noise in a report a person reads.
        if ($version) { $version = ([string] $version -split '\+')[0] }
        if (-not $version) {
            # No file version (a fixture's placeholder file, or a stripped binary): fall back to
            # the version folder in the path, which is where the new layout keeps it anyway.
            # The LAST match, not the first -- the version folder is the one nearest the
            # executable, and any directory above it may happen to start with digits and a dot.
            $m = @([regex]::Matches($Path, '[\\/](\d+\.\d+[\w.\-]*)[\\/]'))
            if ($m.Count -gt 0) { $version = $m[-1].Groups[1].Value }
        }
        [pscustomobject]@{
            Product      = $spec.Key
            Display      = $spec.Display
            Found        = $true
            Path         = $Path
            Version      = if ($version) { [string] $version } else { 'unknown' }
            Source       = $Source
            SourceLabel  = $SourceLabel
            Checked      = @($checked)
            Alternatives = @($Alternatives | Where-Object { $_ -and $_ -ne $Path })
            Notes        = @($notes)
            Message      = $null
        }
    }

    # --- 1. the explicit parameter. The person said so, a moment ago. -------------
    $checked.Add("the $($spec.Param) parameter")
    if ($ExplicitPath) {
        $hits = @(Resolve-UiPathExePath -PathOrFolder $ExplicitPath -ExeName $spec.Exe)
        if ($hits.Count -gt 0) {
            return New-Result -Path $hits[0] -Source 'parameter' `
                -SourceLabel "the $($spec.Param) parameter" -Alternatives $hits
        }
        # Do NOT fall through quietly. A parameter that resolves to nothing is a typo to fix, and
        # silently searching on would report a different path than the one that was asked for.
        return [pscustomobject]@{
            Product      = $spec.Key
            Display      = $spec.Display
            Found        = $false
            Path         = $null
            Version      = $null
            Source       = 'parameter'
            SourceLabel  = "the $($spec.Param) parameter"
            Checked      = @($checked)
            Alternatives = @()
            Notes        = @($notes)
            Message      = ("$($spec.Param) was given as '$ExplicitPath', and no $($spec.Exe) is " +
                            'there. Give the path to the executable, or to a folder that contains it.')
        }
    }

    # --- 2. the environment variable, set once per PC ----------------------------
    $checked.Add("the $($spec.EnvVar) environment variable")
    $envValue = & $Context.GetEnv $spec.EnvVar
    if ($envValue) {
        $hits = @(Resolve-UiPathExePath -PathOrFolder $envValue -ExeName $spec.Exe)
        if ($hits.Count -gt 0) {
            return New-Result -Path $hits[0] -Source 'environment' `
                -SourceLabel "the $($spec.EnvVar) environment variable" -Alternatives $hits
        }
        $notes.Add("$($spec.EnvVar) is set to '$envValue', and no $($spec.Exe) is there - ignored.")
    }

    # --- 3. what an earlier session recorded in the project's AGENTS.md ----------
    $checked.Add("the project's AGENTS.md Environment block")
    foreach ($recorded in (Get-UiPathAgentsMdCandidate -Spec $spec -Context $Context -ProjectPath $ProjectPath)) {
        $hits = @(Resolve-UiPathExePath -PathOrFolder $recorded -ExeName $spec.Exe)
        if ($hits.Count -gt 0) {
            return New-Result -Path $hits[0] -Source 'agents-md' `
                -SourceLabel "the project's AGENTS.md Environment block" -Alternatives $hits
        }
        $notes.Add("AGENTS.md records '$recorded', which no longer exists - the install moved. " +
                   'Update the Environment block with what is found below.')
    }

    # --- 4. a running process. Exact, any drive, any folder. ---------------------
    #
    # ONE TRAP, and it bit on the first real run of this script: `uip rpa instances list` does
    # not only list UiPath Studio. On 2026-12-15 it reported a single instance whose ProcessId
    # resolved to
    #     C:\Users\<me>\AppData\Local\UiPath\Helm\1.204.2-win32-x64\UiPath.Studio.Helm.exe
    # -- the headless Studio the `uip rpa` CLI provisions for itself (uc-delivery records that
    # `uip rpa run` "provisions its own"). Reporting that as "UiPath Studio, found" would be a
    # false claim in the opposite direction from the one this file exists to fix: Helm cannot
    # give you L3, it is not what the person installed, and its version is the CLI's.
    #
    # So the image name is CHECKED. A Helm instance is recorded as a note, because "the CLI has a
    # backend but Studio itself is not running" is a true and useful thing to know.
    if ($Product -eq 'Studio') {
        $checked.Add('a running Studio (uip rpa instances list)')
        foreach ($inst in @(Invoke-UiPathProvider -Context $Context -Name 'GetStudioInstances')) {
            $instancePid = Get-UiPathProp $inst 'ProcessId'
            if (-not $instancePid) { continue }
            $p = & $Context.GetProcessPath ([int] $instancePid)
            if (-not ($p -and (Test-Path -LiteralPath $p -PathType Leaf))) { continue }
            if ([IO.Path]::GetFileName($p) -ine $spec.Exe) {
                $notes.Add("uip rpa instances list reported $([IO.Path]::GetFileName($p)) " +
                           "(the CLI's own headless backend), which is not $($spec.Exe) - skipped.")
                continue
            }
            return New-Result -Path $p -Source 'running-studio' `
                -SourceLabel 'a running Studio (uip rpa instances list -> ProcessId)' -Alternatives @($p)
        }
    }

    $checked.Add("a running $($spec.Exe) process")
    foreach ($procName in $spec.ProcessNames) {
        $paths = @(& $Context.GetProcessPathsByName $procName)
        $sorted = @(Sort-UiPathCandidate $paths)
        if ($sorted.Count -gt 0) {
            return New-Result -Path $sorted[0] -Source 'running-process' `
                -SourceLabel "a running $($spec.Exe) process" -Alternatives $sorted
        }
    }

    # --- 5. the Robot service -----------------------------------------------------
    # Studio has no service, so this is Robot-only and is not claimed as "checked" for Studio.
    if ($Product -eq 'Robot') {
        $checked.Add('the Windows service list (Win32_Service PathName)')
        $svcHits = [System.Collections.Generic.List[string]]::new()
        foreach ($svc in @(Invoke-UiPathProvider -Context $Context -Name 'GetServices')) {
            $svcName = [string] (Get-UiPathProp $svc 'Name')
            $svcDisplay = [string] (Get-UiPathProp $svc 'DisplayName')
            $svcPath = [string] (Get-UiPathProp $svc 'PathName')
            if (-not $svcPath) { continue }

            # Match a UiPath ROBOT service, not the string "UiRobot". On the 27.0 platform install
            # the service is `UiPath RobotJS Service` and its binary is
            # UiPath.RobotJS.ServiceHost.exe -- "UiRobot" appears nowhere in the record, so the
            # narrower match found nothing on the very machine this source is for. The updater
            # service (`UiPath.Connected.Updater.Service`) must not match: it is UiPath, but it is
            # not the robot and its folder holds no UiRobot.exe.
            $looksLikeRobot = ($svcName -match '(?i)ui-?robot' -or $svcDisplay -match '(?i)ui-?robot' -or
                               $svcPath -match '(?i)ui-?robot' -or
                               (($svcName -match '(?i)uipath' -or $svcDisplay -match '(?i)uipath') -and
                                $svcName -match '(?i)robot'))
            if (-not $looksLikeRobot) { continue }

            # PathName is a command line: "D:\Install\...\UiRobot.exe" --service
            $m = [regex]::Match($svcPath, '(?i)^\s*"([^"]+\.exe)"|^\s*(\S+\.exe)')
            if (-not $m.Success) { continue }
            $svcExe = if ($m.Groups[1].Value) { $m.Groups[1].Value } else { $m.Groups[2].Value }

            # The service binary itself when it already IS UiRobot.exe, otherwise the UiRobot.exe
            # that lives beside it. The folder is the exact, any-drive part of this source; which
            # binary the service happens to run is not.
            if ([IO.Path]::GetFileName($svcExe) -ieq $spec.Exe) {
                if (Test-Path -LiteralPath $svcExe -PathType Leaf) { $svcHits.Add($svcExe) }
                continue
            }
            $svcDir = Split-Path -Parent $svcExe
            if (-not $svcDir) { continue }
            foreach ($hit in (Resolve-UiPathExePath -PathOrFolder $svcDir -ExeName $spec.Exe -Depth 2)) {
                $svcHits.Add($hit)
            }
        }
        $sorted = @(Sort-UiPathCandidate $svcHits.ToArray())
        if ($sorted.Count -gt 0) {
            return New-Result -Path $sorted[0] -Source 'robot-service' `
                -SourceLabel 'the Robot Windows service (Win32_Service PathName)' -Alternatives $sorted
        }
    }

    # --- 6. registry uninstall entries -------------------------------------------
    $checked.Add('the registry uninstall entries (HKLM and HKCU, including WOW6432Node)')
    $regHits = @(Get-UiPathRegistryCandidate -Spec $spec -Context $Context)
    if ($regHits.Count -gt 0) {
        return New-Result -Path $regHits[0] -Source 'registry' `
            -SourceLabel 'a registry uninstall entry (InstallLocation)' -Alternatives $regHits
    }

    # --- 7. PATH --------------------------------------------------------------------
    $checked.Add('PATH (Get-Command)')
    $onPath = & $Context.GetCommandPath $spec.Exe
    if ($onPath -and (Test-Path -LiteralPath $onPath -PathType Leaf)) {
        return New-Result -Path $onPath -Source 'path' -SourceLabel 'PATH' -Alternatives @($onPath)
    }

    # --- 7b. Robot only: beside the Studio install -----------------------------------
    if ($Product -eq 'Robot' -and $StudioResult -and (Get-UiPathProp $StudioResult 'Found')) {
        $checked.Add('beside the Studio install')
        $studioDir = Split-Path -Parent ([string] $StudioResult.Path)
        $besides = [System.Collections.Generic.List[string]]::new()

        # Old layout: UiRobot.exe sits in the same folder as UiPath.Studio.exe.
        $sibling = Join-Path $studioDir $spec.Exe
        if (Test-Path -LiteralPath $sibling -PathType Leaf) { $besides.Add($sibling) }

        # New layout: ...\UiPathPlatform\Studio\<version>\ -> ...\UiPathPlatform\Robot\<version>\
        # Try the MATCHING version first -- Studio and Robot are installed as a pair by the
        # platform installer -- then any other version under Robot\.
        $versionDir = Split-Path -Leaf $studioDir
        $platformRoot = Split-Path -Parent (Split-Path -Parent $studioDir)
        if ($platformRoot) {
            $sameVersion = Join-Path $platformRoot (Join-Path $spec.ProductFolder (Join-Path $versionDir $spec.Exe))
            if (Test-Path -LiteralPath $sameVersion -PathType Leaf) { $besides.Add($sameVersion) }
            $anyVersion = Join-Path $platformRoot $spec.ProductFolder
            foreach ($hit in (Resolve-UiPathExePath -PathOrFolder $anyVersion -ExeName $spec.Exe -Depth 2)) {
                $besides.Add($hit)
            }
        }

        $sorted = @($besides | Where-Object { $_ } | Select-Object -Unique)
        if ($sorted.Count -gt 0) {
            return New-Result -Path $sorted[0] -Source 'beside-studio' `
                -SourceLabel "beside the Studio install ($studioDir)" -Alternatives $sorted
        }
    }

    # --- 8. the known layouts, newest version first ----------------------------------
    $checked.Add('the known install layouts under Program Files, Program Files (x86) and %LOCALAPPDATA%')
    $layoutHits = @(Get-UiPathKnownLayoutCandidate -Spec $spec -Context $Context)
    if ($layoutHits.Count -gt 0) {
        return New-Result -Path $layoutHits[0] -Source 'known-layout' `
            -SourceLabel 'a known install layout' -Alternatives $layoutHits
    }

    # --- 9. one folder the person named ----------------------------------------------
    if ($SearchRoot) {
        $checked.Add("-SearchRoot '$SearchRoot'")
        $rootHits = @(Resolve-UiPathExePath -PathOrFolder $SearchRoot -ExeName $spec.Exe -Depth 6)
        if ($rootHits.Count -gt 0) {
            return New-Result -Path $rootHits[0] -Source 'search-root' `
                -SourceLabel "-SearchRoot '$SearchRoot'" -Alternatives $rootHits
        }
    }

    # --- not found. Which is NOT "not installed". --------------------------------------
    #
    # The demo run turned a missed path into a false blocker and stopped two stages short. The
    # wording below has to make that impossible: it says what was checked, and it asks.
    [pscustomobject]@{
        Product      = $spec.Key
        Display      = $spec.Display
        Found        = $false
        Path         = $null
        Version      = $null
        Source       = 'none'
        SourceLabel  = $null
        Checked      = @($checked)
        Alternatives = @()
        Notes        = @($notes)
        Message      = ("$($spec.Display) not found. Checked: " + ($checked -join '; ') +
                        ". If it is installed, give me the path, or set $($spec.EnvVar).")
    }
}

function Find-UiPathStudio {
    [CmdletBinding()]
    param(
        [string] $StudioPath,
        [string] $ProjectPath,
        [string] $SearchRoot,
        $Context
    )
    Resolve-UiPathTool -Product Studio -ExplicitPath $StudioPath -ProjectPath $ProjectPath `
        -SearchRoot $SearchRoot -Context $Context
}

function Find-UiPathRobot {
    [CmdletBinding()]
    param(
        [string] $RobotPath,
        [string] $ProjectPath,
        [string] $SearchRoot,
        $StudioResult,
        $Context
    )
    Resolve-UiPathTool -Product Robot -ExplicitPath $RobotPath -ProjectPath $ProjectPath `
        -SearchRoot $SearchRoot -StudioResult $StudioResult -Context $Context
}

function Find-UiPathTools {
    [CmdletBinding()]
    param(
        [string] $StudioPath,
        [string] $RobotPath,
        [string] $ProjectPath,
        [string] $SearchRoot,
        [ValidateSet('Studio', 'Robot', 'Both')] [string] $Product = 'Both',
        $Context
    )

    if (-not $Context) { $Context = New-UiPathDiscoveryContext }
    $result = [ordered]@{}

    # Studio is resolved first even when only the Robot was asked for: its location is the best
    # hint about the Robot's, and finding it costs one Test-Path per known layout.
    $studio = Find-UiPathStudio -StudioPath $StudioPath -ProjectPath $ProjectPath `
        -SearchRoot $SearchRoot -Context $Context
    if ($Product -in 'Studio', 'Both') { $result['Studio'] = $studio }

    if ($Product -in 'Robot', 'Both') {
        $result['Robot'] = Find-UiPathRobot -RobotPath $RobotPath -ProjectPath $ProjectPath `
            -SearchRoot $SearchRoot -StudioResult $studio -Context $Context
    }

    [pscustomobject] $result
}

# ---------------------------------------------------------------------------
# Standalone invocation. Dot-sourcing stops above this line.
# ---------------------------------------------------------------------------
if ($MyInvocation.InvocationName -ne '.') {
    $found = Find-UiPathTools -StudioPath $StudioPath -RobotPath $RobotPath `
        -ProjectPath $ProjectPath -SearchRoot $SearchRoot -Product $Product

    if ($Json) {
        $found | ConvertTo-Json -Depth 6
    }
    else {
        Write-Host ''
        foreach ($p in $found.PSObject.Properties) {
            $r = $p.Value
            if ($r.Found) {
                Write-Host ("{0,-10} {1}" -f $r.Display, $r.Path) -ForegroundColor Green
                Write-Host ("{0,-10}   version {1}, found by {2}" -f '', $r.Version, $r.SourceLabel) -ForegroundColor DarkGray
                if ($r.Alternatives.Count -gt 0) {
                    Write-Host ("{0,-10}   {1} other install(s) present: {2}" -f '', $r.Alternatives.Count,
                        ($r.Alternatives -join '; ')) -ForegroundColor DarkGray
                }
            }
            else {
                Write-Host ("{0,-10} {1}" -f $r.Display, $r.Message) -ForegroundColor Yellow
            }
            foreach ($n in $r.Notes) { Write-Host ("{0,-10}   note: {1}" -f '', $n) -ForegroundColor DarkGray }
        }
        Write-Host ''
    }

    $missing = @($found.PSObject.Properties | Where-Object { -not $_.Value.Found })
    exit ($(if ($missing.Count -gt 0) { 1 } else { 0 }))
}
