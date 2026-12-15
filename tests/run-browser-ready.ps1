#Requires -Version 7.0
<#
.SYNOPSIS
    Proves check-browser-ready.ps1 decides correctly, and pauses only when a person is really
    needed.

.DESCRIPTION
    After stage 3 of a real run the agent stopped with "stage 4-5 needs a live Chrome session on
    your machine" and waited. Chrome AND the UiPath extension were already installed on that PC,
    and the target needed no login. The pause cost a whole stage and nothing required a person.

    So the assertion here is the DECISION and the SENTENCE, not the checks. A readiness report
    that gets every check right and still says "waiting for you" is the exact defect.

    HOW THE MACHINE IS FAKED. Four seams on the script: -BrowserPath, -UserDataRoot,
    -NativeHostManifest and -CaptureSmokeTest. Each case materialises a real browser-profile tree
    (Extensions/<id>/ and a Secure Preferences JSON) and a real native-host manifest in a temp
    folder, so the profile walking and the manifest parsing run for real; only the registry, the
    installed browser and the `uip` call are stubbed.

    NOT fixtured, and recorded rather than implied: the registry App Paths / default-folder SEARCH
    for the browser itself. `browser-not-found` drives it through -BrowserPath instead, which
    reaches the same decision and the same sentence by a different message. That search is covered
    by the real run on this estate's PC, where Chrome came back from registry App Paths.

    No browser is ever launched: -OpenUrl is never passed.

.PARAMETER Case
    Run only the named case directory(ies). Default: all.

.OUTPUTS
    One line per assertion. Exit 0 when every assertion holds, 1 otherwise.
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
$target = Join-Path $repo '.claude/skills/project-scaffolding/scripts/check-browser-ready.ps1'
$caseRoot = Join-Path $here 'browser-ready'

if (-not (Test-Path -LiteralPath $target)) { throw "check-browser-ready.ps1 not found at $target" }
if (-not (Test-Path -LiteralPath $caseRoot)) { throw "no cases at $caseRoot" }

$caseDirs = @(Get-ChildItem -LiteralPath $caseRoot -Directory | ForEach-Object Name | Sort-Object)
if ($Case) {
    $unknown = @($Case | Where-Object { $_ -notin $caseDirs })
    if ($unknown) { throw "no such case: $($unknown -join ', ')" }
    $caseDirs = @($caseDirs | Where-Object { $_ -in $Case })
}

$tempRoot = Join-Path ([System.IO.Path]::GetTempPath()) ("browser-ready-" + [guid]::NewGuid().ToString('N').Substring(0, 8))
New-Item -ItemType Directory -Path $tempRoot -Force | Out-Null

$results = [System.Collections.Generic.List[object]]::new()
function Add-Result([string] $CaseName, [string] $Assertion, [bool] $Pass, [string] $Detail) {
    $results.Add([pscustomobject]@{ Case = $CaseName; Assertion = $Assertion; Pass = $Pass; Detail = $Detail })
}
function Get-CaseProp { param($Object, [string] $Name, $Default = $null)
    if ($Object -and $Object.PSObject.Properties[$Name] -and $null -ne $Object.$Name) { return $Object.$Name }
    return $Default
}

try {
    foreach ($name in $caseDirs) {
        $dir = Join-Path $caseRoot $name
        foreach ($required in 'case.json', 'notes.md') {
            if (-not (Test-Path -LiteralPath (Join-Path $dir $required))) {
                Add-Result $name $required $false 'missing'
            }
        }
        if (@($results | Where-Object { $_.Case -eq $name -and -not $_.Pass }).Count -gt 0) { continue }

        $cfg = Get-Content -LiteralPath (Join-Path $dir 'case.json') -Raw | ConvertFrom-Json
        $work = Join-Path $tempRoot $name
        New-Item -ItemType Directory -Path $work -Force | Out-Null

        $argsList = @()

        # The browser executable: a real file so Get-Item's VersionInfo call cannot throw.
        if (Get-CaseProp $cfg 'browserInstalled' $true) {
            $exe = Join-Path $work 'chrome.exe'
            Set-Content -LiteralPath $exe -Value '' -NoNewline
            $argsList += @('-BrowserPath', $exe)
        }
        else {
            $argsList += @('-BrowserPath', (Join-Path $work 'nowhere\chrome.exe'))
        }

        # The native-messaging-host manifest, which is where the allowed extension ids come from.
        $ids = @(Get-CaseProp $cfg 'allowedIds' @())
        if (Get-CaseProp $cfg 'nativeHost' $true) {
            $manifest = Join-Path $work 'native_host_manifest_chrome.json'
            $origins = @($ids | ForEach-Object { "chrome-extension://$_/" })
            @{
                name            = 'com.uipath.chromenativemsg_v2'
                description     = 'UiPath Native Messaging Host for Chrome'
                type            = 'stdio'
                allowed_origins = $origins
            } | ConvertTo-Json -Depth 4 | Set-Content -LiteralPath $manifest
            $argsList += @('-NativeHostManifest', $manifest)
        }
        else {
            # Point at a path that does not exist: the script finds no manifest, so it has no ids
            # to look for - which is the "extension cannot reach UiPath" case.
            $argsList += @('-NativeHostManifest', (Join-Path $work 'no-manifest.json'))
        }

        # The browser profile.
        $userData = Join-Path $work 'User Data'
        $profileDir = Join-Path $userData 'Default'
        New-Item -ItemType Directory -Path (Join-Path $profileDir 'Extensions') -Force | Out-Null
        $installed = [string] (Get-CaseProp $cfg 'installedExtensionId' '')
        if ($installed) {
            New-Item -ItemType Directory -Path (Join-Path (Join-Path $profileDir 'Extensions') $installed) -Force | Out-Null
            # Chrome 159 carries `disable_reasons` and no `state`, so the fixture reproduces that
            # shape rather than the one every description of this file format describes.
            $settings = @{ $installed = @{ disable_reasons = @(Get-CaseProp $cfg 'disableReasons' @()) } }
            @{ extensions = @{ settings = $settings } } | ConvertTo-Json -Depth 6 |
                Set-Content -LiteralPath (Join-Path $profileDir 'Secure Preferences')
        }
        $argsList += @('-UserDataRoot', $userData)

        $argsList += @('-CaptureSmokeTest', [string] (Get-CaseProp $cfg 'captureSmokeTest' 'yes'))
        $argsList += @('-LoginRequired', [string] (Get-CaseProp $cfg 'loginRequired' 'no'))
        $url = [string] (Get-CaseProp $cfg 'startUrl' '')
        if ($url) { $argsList += @('-StartUrl', $url) }
        $argsList += '-Json'

        # -OpenUrl is deliberately NEVER passed: a test suite must not open a browser window.
        $out = & pwsh -NoProfile -File $target @argsList 2>&1 | Out-String
        $exit = $LASTEXITCODE

        $parsed = $null
        try { $parsed = $out | ConvertFrom-Json } catch { }
        if (-not $parsed) {
            Add-Result $name 'JSON output' $false "did not parse: $($out.Trim())"
            continue
        }

        $wantDecision = [string] (Get-CaseProp $cfg 'decision' '')
        Add-Result $name 'decision' ($parsed.Decision -eq $wantDecision) `
            $(if ($parsed.Decision -eq $wantDecision) { $wantDecision } else { "expected '$wantDecision', got '$($parsed.Decision)'" })

        if ($cfg.PSObject.Properties['exitCode']) {
            Add-Result $name 'exit code' ($exit -eq $cfg.exitCode) "expected $($cfg.exitCode), got $exit"
        }

        # .Contains, not -like: these needles are literal sentences, and a backtick or a bracket
        # in a wildcard pattern matches something other than itself.
        foreach ($needle in @(Get-CaseProp $cfg 'says' @())) {
            $ok = ([string] $parsed.SayToThePerson).Contains([string] $needle)
            Add-Result $name "says '$(if ($needle.Length -gt 40) { $needle.Substring(0,40) + '...' } else { $needle })'" `
                $ok $(if ($ok) { 'yes' } else { "MISSING from: $($parsed.SayToThePerson)" })
        }
        foreach ($needle in @(Get-CaseProp $cfg 'neverSays' @())) {
            $all = ([string] $parsed.SayToThePerson) + ' ' + (@($parsed.Checks | ForEach-Object { $_.Detail }) -join ' ')
            $ok = -not $all.Contains([string] $needle)
            Add-Result $name "never says '$needle'" $ok $(if ($ok) { 'correct' } else { 'PRESENT' })
        }

        if ($cfg.PSObject.Properties['extensionEnabled']) {
            $ok = ($parsed.ExtensionEnabled -eq [string] $cfg.extensionEnabled)
            Add-Result $name 'extension enabled state' $ok `
                $(if ($ok) { [string] $cfg.extensionEnabled } else { "expected '$($cfg.extensionEnabled)', got '$($parsed.ExtensionEnabled)'" })
        }

        # Nothing in this suite may ever open a browser.
        Add-Result $name 'opened nothing' (-not $parsed.Opened) `
            $(if (-not $parsed.Opened) { 'correct - no window opened' } else { 'OPENED A WINDOW' })
    }
}
finally {
    if ($KeepTemp) { Write-Host "`ntrees left at: $tempRoot" -ForegroundColor Cyan }
    else { Remove-Item -LiteralPath $tempRoot -Recurse -Force -ErrorAction SilentlyContinue }
}

Write-Host ''
foreach ($r in $results) {
    $tag = if ($r.Pass) { 'PASS' } else { 'FAIL' }
    $colour = if ($r.Pass) { 'Green' } else { 'Red' }
    Write-Host ("{0,-5} {1,-26} {2,-30} {3}" -f $tag, $r.Case, $r.Assertion, $r.Detail) -ForegroundColor $colour
}
$failed = @($results | Where-Object { -not $_.Pass })
Write-Host ''
Write-Host ("$($results.Count) assertion(s) over $($caseDirs.Count) case(s): " +
            "$($results.Count - $failed.Count) passed, $($failed.Count) failed.")
exit ([int] ($failed.Count -gt 0))
