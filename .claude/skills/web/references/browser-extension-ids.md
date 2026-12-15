# The UiPath browser extension — ids and native hosts, in one place

**There is no single "the UiPath extension id", and anything in this repo that named one would be
wrong on some machine.** The installed native-messaging-host manifest lists **sixteen** allowed
extension origins for Chrome and **ten** for Edge. That is the fact this file exists to record.

So the rule is: **read the ids from the installed manifest, never from memory and never from a
list in a document — including this one.** The `project-scaffolding` skill,
`scripts/check-browser-ready.ps1`, parses `allowed_origins` out of the manifest the registry points
at, which makes it co-versioned with the install and impossible to get wrong by recall. The values
below are recorded so a reader can recognise them and so there is a fallback for a machine where no
manifest can be found.

## Where every value below came from

**Read off a real installation, 2026-12-15** — not from documentation and not from memory:

| | |
|---|---|
| Machine | this repo's development PC |
| UiPath Platform | `27.0.207-cloud.26361` (Studio, Robot, Assistant, BrowserExtensions) |
| `UiPath.Common` | `26.10.214.52669` — note it does **not** track the platform version |
| Chrome | `159.0.8154.58`, `C:\Program Files\Google\Chrome\Application\chrome.exe` |

## The native messaging hosts

Two host names, and **the registry hive they live in is not the obvious one**:

| Host name | Browser | Registry key, as observed |
|---|---|---|
| `com.uipath.chromenativemsg_v2` | Chrome | `HKLM:\SOFTWARE\`**`WOW6432Node`**`\Google\Chrome\NativeMessagingHosts\` |
| `com.uipath.portable_host` | Chrome | the same, **WOW6432Node** |
| `com.uipath.chromenativemsg_v2` | Edge | `HKCU:\SOFTWARE\Microsoft\Edge\NativeMessagingHosts\` |
| `com.uipath.portable_host` | Edge | the same, **HKCU** |

> **Chrome's UiPath hosts were in the 32-bit view (`WOW6432Node`) and Edge's were in `HKCU`.**
> Neither was in `HKLM:\SOFTWARE\Google\Chrome\NativeMessagingHosts`, which is where you would look
> first — that key exists and holds Microsoft's and Symantec's hosts, so it reads as the right
> place and is not. A check against that one key alone reports "the extension is not registered"
> on a machine where it is. All three hives are checked, per browser.

The manifests the keys point at:

```
C:\Program Files (x86)\Common Files\UiPath\UiPath.Common\26.10.214.52669\
    native_host_manifest_chrome.json            -> BrowserExtension\ChromeNativeMessaging.exe
    native_host_manifest_msedge.json            -> the same executable
    native_host_manifest_portable_chrome.json   -> UiPath.BrowserBridge.Portable\...exe
    native_host_manifest_portable_msedge.json
```

Note that `native_host_manifest_msedge.json` carries `"description": "UiPath Native Messaging Host
for Chrome"` — a copy-paste in UiPath's own file. Do not use the description to tell the two apart.

## The allowed extension ids

Sixteen for Chrome, ten for Edge (the Edge list is a subset). Recorded for recognition and as a
fallback — **not** as something to hardcode:

```
aolkfhjgbinoablafekggeglohbacjih   bhchaenngmlcobfechfkikaofjlmejop
cdfjcmjmgdnojgaojdnefhjjpaijapci   dkgencfabioofgdmhhjljpkbbchbikbh
dknkgjgkdpkmddgdjlgdhfojlaehikmk   femlfgkoahmpkceibadfboihnjmmldnb  (Chrome only)
gflmmjnkmhahgnfcgjckfaekifpehnjk   (Chrome only)
hfmfadgldlfpdagjlglajpeppomelhnm   jfcmnbofjlffnejneillkgbniiidiigd  (Chrome only)
kcgmcmhhfbcacnlnopghneecffhelmhe   kmejkhcmhgilmppjodlgaklnmdmmhhcl  (Chrome only)
mbmcfnpgjlfabjgfghopojlpjjhfoinb   ndmegdjihnhfmljjoaiimbipfhodnbgf
panimgephjhgjkfloepibbdmodkigmhk   pgbnimfaaifjpebleldfhgcjdnaeafdi  (Chrome only)
philfmnjbnkhlkdaofflpdmflfofkfdb   (Chrome only)
```

**The one actually installed on that PC was `ndmegdjihnhfmljjoaiimbipfhodnbgf`**, in the `Default`
Chrome profile. Which of the sixteen a given machine has depends on how the extension was
installed (web store, policy, the platform installer's `SetupExtensions.exe`, or a `.crx` —
`BrowserExtensions\<version>\BrowserExtension\uipath_extension_for_chrome_21.10.4.crx` ships with
the platform). **Why there are sixteen is unverified**; presumably channels, generations and
policy-deployed variants.

## Reading the enabled state

In `<profile>\Secure Preferences` (a web-store install) or `<profile>\Preferences`, under
`extensions.settings.<id>`. **Two shapes, and only the second exists on current Chrome:**

| Property | Meaning | Observed on Chrome 159 |
|---|---|---|
| `state` | `1` enabled, `0` disabled | **absent from all ten extensions** |
| `disable_reasons` | empty ⇒ enabled; non-empty ⇒ disabled | present on all ten; empty for the enabled ones |

Keying on `state` alone — which is what every description of this file format says to do — reported
*"enabled state could not be read"* for a perfectly enabled extension, on the machine the check was
written for. Both are read, `state` first.

When neither can be read, the answer is **unknown**, said out loud. An extension reported as
disabled when it is not sends someone to fix something that is not broken, which is the same class
of mistake as *"Studio is not installed"*.

## Finding the browser itself

`chrome.exe` was registered under **both** `HKLM:\SOFTWARE\...\App Paths` and
`HKLM:\SOFTWARE\WOW6432Node\...\App Paths`; `msedge.exe` under **WOW6432Node only**
(`C:\Program Files (x86)\Microsoft\Edge\Application\msedge.exe`). So the 64-bit view alone finds
Chrome and misses Edge. `HKCU` is checked too, for a per-user install.

## Re-verifying this file

It is a dated observation of one machine, like every install path in this repo. On a platform
upgrade, re-read the four manifests and the three registry hives and update the table — or, better,
do nothing, because `check-browser-ready.ps1` reads the manifest rather than this file. The
fallback list is the only part that can go stale in a way that matters.
