# `robot-service-platform-27`

Source 5 was specified as *"`Get-CimInstance Win32_Service` where the **name or path matches
`UiRobot`** → `PathName`"*. On the machine it was written for, that matches nothing.

Read off the real PC on 2026-12-15, the only UiPath services present are:

| Name | PathName |
|---|---|
| `UiPath RobotJS Service` | `"…\UiPathPlatform\Robot\27.0.207-cloud.26361\UiPath.RobotJS.ServiceHost.exe"` |
| `UiPath.Connected.Updater.Service` | `"…\UiPathPlatform\Updater\UiPath.Connected.Updater.Service.exe"` |

The string `UiRobot` appears in neither — not in the name, not in the display name, not in the
path. `UiRobot.exe` is right there in the robot service's folder, and the narrow match walked
straight past it.

So the match is on **a UiPath robot service**, and the answer is taken from **the folder its binary
lives in** rather than from the binary itself. The service tells you where the robot is installed,
which is the exact, any-drive fact this source exists to supply; which executable the service
happens to run is incidental.

The updater service is in the fixture on purpose. It is UiPath, it is a service, and it must not
match — its folder holds no `UiRobot.exe`, and a looser rule that accepted any `UiPath*` service
would return a wrong folder or nothing while claiming the service answered.

`Studio` is asserted **not found** here, with no layout roots stubbed, so the case also re-checks
that one product failing leaves the other's answer and its wording intact.
