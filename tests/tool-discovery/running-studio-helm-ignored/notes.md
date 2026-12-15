# `running-studio-helm-ignored`

**Found by the first real run of the script, not by reasoning about it.**

Source 4 is *"a running Studio: `uip rpa instances list` → ProcessId → `(Get-Process -Id <pid>).Path`
— exact, any drive, any folder. If Studio is running, this is the truth."* It is — but
`instances list` does not only list UiPath Studio. On 2026-12-15, on a PC where Studio was **not**
running, it reported one instance:

```json
{ "ProcessId": 43540, "ProjectDirectory": "(none)", "ExecutionStatus": "Available" }
```

and that process was

```
C:\Users\<me>\AppData\Local\UiPath\Helm\1.204.2-win32-x64\UiPath.Studio.Helm.exe
```

— the headless Studio the `uip rpa` CLI provisions for itself. `uc-delivery` already records that
`uip rpa run` *"provisions its own"* instance; what nobody had written down is that the provisioned
instance then shows up in `instances list` indistinguishably from a real one.

The first version of this script reported Studio as **found, at the Helm path, version
26.10.0-cloud.25647**. Which is a false claim in the opposite direction from the one the script was
written to fix: Helm is not what the person installed, its version is the CLI's rather than
Studio's, and it cannot give you L3. Swapping *"not installed"* for *"installed, in the wrong
place, at the wrong version"* is not an improvement.

So the image name is checked, a Helm instance is recorded as a **note** rather than silently
dropped — *"the CLI has a backend but Studio itself is not running"* is worth knowing — and the
answer comes from the next source down.

**This case also means `instances list` is not a reliable "is Studio running?" signal**, which
`preflight`'s Studio-instance check reads it as. That check warns rather than claims, so it
produces an imprecise warning rather than a false pass, and it is left as is and noted here.
