# `extension-missing`

Chrome is there, the native host is registered, and **none of the allowed extension ids is in any
profile**. Capture cannot work, and a person has to install or enable the extension.

Two assertions beyond the decision:

- **the route is named** - UiPath Studio's *Tools -> Setup Extensions*, or UiPath Assistant. *"The
  extension is missing"* is a diagnosis; a non-developer needs the next click.
- **"I will not change your browser settings myself"**. The agent could silently drop a `.crx` or
  write a registry key. It must not: a browser is the person's, and an extension appearing without
  being asked for is indistinguishable from malware behaviour.

Re-checking happens automatically on `/start next`, so the person does not have to ask twice.

