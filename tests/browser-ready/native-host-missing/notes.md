# `native-host-missing`

**The extension is in the profile and enabled, and it still cannot reach UiPath.**

The browser extension talks to UiPath through a **native messaging host** registered in the
registry. Without it, Chrome shows the extension as installed and working, and capture fails with
nothing to point at.

This is also where the registry trap bites: UiPath's Chrome hosts are in the **32-bit view**
(`HKLM:\SOFTWARE\WOW6432Node\Google\Chrome\NativeMessagingHosts`) and the Edge ones in `HKCU`.
Neither is in `HKLM:\SOFTWARE\Google\Chrome\NativeMessagingHosts` - which exists, holds
Microsoft's and Symantec's hosts, and therefore reads as the right place. A check against that one
key reports this case on a machine where everything is fine. All three hives are checked per
browser; the observation is in the `web` skill, `references/browser-extension-ids.md`.

With no manifest there are **no allowed ids to look for**, so the extension check cannot pass
either - which is correct, and is why this reaches the same decision as a missing extension.

