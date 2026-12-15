# Orchestrator assets and the CyberArk PHI vault

> **Provenance: Legacy samples.** The `UC39`, `UC81` and `TKB-UC11` projects cited below are
> `targetFramework: Legacy` (`modernBehavior: false`, Studio 20.10–21.10). They are **evidence of
> what the estate does**, not conformance targets. The `Settings`/`Constants`/`Assets` model and the
> asset-naming rules carry over unchanged. Modern equivalent for the workbooks themselves: the
> `Data/Config_TST.xlsx` a REFramework template ships (maintainer provenance -- `templates/` is
> in the rpa-ai-skills repo, not in your project).

Everything here is taken from the three reference projects. Where a secret type has no
evidenced pattern, that is called out rather than filled in.

## How assets reach the workflow

`Framework/InitAllSettings.xaml` (stock REFramework, unmodified in all three projects)
builds one `Config` dictionary:

```
1  ReadRange "Settings" sheet   → Config(row("Name")) = row("Value")
2  ReadRange "Constants" sheet  → Config(row("Name")) = row("Value")
3  ReadRange "Assets" sheet     → for each row:
     TryCatch
       Get Orchestrator asset   AssetName     = row("Asset")
                                FolderPath    = row("OrchestratorAssetFolder")
                                CacheStrategy = None
       Config(row("Name")) = AssetValue
     Catch → Log Warn "Loading asset <Asset> failed: <message>"
```

Three consequences:

- **Assets overwrite settings and constants** of the same `Name`. The sheet header says so:
  *"Assets will always overwrite other config"*.
- **A missing asset is a warning, not a failure.** The workflow continues with the local
  value — or with nothing. If an asset is mandatory, assert on it after `InitAllSettings`;
  nothing does this today.
- `CacheStrategy=None` — values are read fresh each job.

Workflows read `in_Config("<Name>")` and **never** call `Get Asset` themselves. Pass
`in_Config` down; do not re-read the config file.

## Asset types in use

| Type | Activity | Evidenced use |
|---|---|---|
| **Credential** | `Get Credential` (`GetRobotCredential`) | `AVQ_Credential_1004` (Avaloq + CardOne + SMTP), `<ROBOT_ACCOUNT>@Finnova*` (Finnova), `AI_System_Authorization` (API token) |
| **Text** | `Get Asset` (`GetRobotAsset`) | launch commands, report keywords, endpoints, model ids, recipient lists |
| **Integer** | `Get Asset` | `Tracelog_RotateInDays`, `Entsperren_QueueItem_Postpone_InHours` |
| **Bool** | — | **not evidenced.** No Bool asset appears in any of the three projects. |

`Get Credential` returns `Username` (String) + `Password` (**SecureString**). Keep the
password a `SecureString` — see `prohibited-practices.md`.

## Folder scoping

The `Assets` sheet has an `OrchestratorAssetFolder` column, passed to `Get Asset` as
`FolderPath`:

```
Get Orchestrator asset  AssetName  = row("Asset").ToString
                        FolderPath = row("OrchestratorAssetFolder").ToString
```

**The column is empty in every row of all three projects** — assets resolve in the robot's
default folder. The mechanism exists and is wired; it is simply unused. Populate it when a
process needs assets from a shared or tenant-level folder.

`OrchestratorQueueFolder` is a separate setting, also empty in all three.

## Naming conventions

### Config key → asset name

The `Name` column is the config key; the `Asset` column is the Orchestrator asset. They are
usually identical, but not always — the indirection lets one code base bind to
differently-named assets per tenant:

| Config `Name` | Orchestrator `Asset` |
|---|---|
| `Finnova_System_Launch_Cmd_ENT` | `Finnova_System_Launch_Cmd_ENT` |
| `Avaloq_System_Client_Path` | `Avaloq_SmartClient_Path` |
| `Avaloq_System_Client_Arguments` | `Avaloq_SmartClient_Arguments` |
| `Report_Search_Keyword` | `Report_Hauptprozess_Keyword` |
| `Mail_System_Exception_To` | `Email_Recipients_Error` |
| `Mail_System_Exception_Cc` | `HITL_Mail_System_Exception_Cc` |

### Key naming

```
<Application>_System_<Purpose>[_<Variant>]
```

Variant is the tower or system, so one code base serves several installations:

```vb
in_Config("Finnova_System_Launch_Cmd_"       + in_TOWER)
in_Config("Finnova_System_PHI_Account_Name_" + in_TOWER)
in_Config(String.Format("Mail_System_MailFolder_{0}", System))
```

Two live typos are load-bearing because the sheets contain them —
`Avaloq_System_Credendials` and `Finnova_System_PHI_Valut_Name`. Match the sheet; fix the
sheet and the code together or not at all.

### Per-machine assets

UC81 selects the SIX iD account per robot machine:

```vb
String.Format("{0}_UC81_SIX_System_AccountName", Environment.UserName)
"UC81_SIX_System_AccountName_Override"
```

A new runner needs its own asset created before it can log in. Use this pattern only when
accounts genuinely must differ per machine — it is easy to forget when provisioning.

## The CyberArk PHI vault

Used by the Swisscom projects (UC81 throughout; UC39 for mail).

Package: `Swisscom.PHI [1.0.7]`, activity `Get PHI Vault`.

```
' Logic/Logic-PHI_Vault_Get.xaml — the whole workflow
Get PHI Vault   ObjectName   = AccountName        ' e.g. "<ROBOT_ACCOUNT>@<FinnovaInstance>"
                PHIEndpoint  = Obsolete           ' literal value in the sample
                UserName     = User
                Password     = Password           ' SecureString
```

Object names live in config, one per system:

| Config key | Object name |
|---|---|
| `Finnova_System_PHI_Valut_Name` *(sic)* | `<ROBOT_ACCOUNT>@<FinnovaInstance>` |
| `Finnova_System_PHI_Account_Name_<TOWER>` | `<ROBOT_ACCOUNT>@<FinnovaTower>`, `<ROBOT_ACCOUNT_2>@<FinnovaTower2>`, … |
| `Mail_System_PHI_Vault_Name` | `<MAIL_ROBOT_ACCOUNT>` |
| `UBS_KeyTrader_PHI_Vault_Name` | `<KEYTRADER_ACCOUNT>@<UC>` |
| `SIX_ID_System_PHI_Vault_Name_FIN` / `_AVQ` | `<SIX_ACCOUNT_FIN>@SIXID` / `<SIX_ACCOUNT_AVQ>@SIXID` |

**The object name is an identifier, not a secret** — that is why it sits in a committed
config sheet.

### The Avaloq library's own CyberArk path

`Swisscom.UiPath.UIAutomation.Avaloq` ships a UI-driven CyberArk flow (`CyberArk/OpenPHI`,
`GetCyberArkAccount`, `ClosePHI`) that drives the SMCA portal in a browser. `GetCyberArkAccount`
returns `Username` (String), `Password` (SecureString) and `AccountDict`.

If you use it, **always call `ClosePHI` afterwards** — it leaves a browser session holding a
retrieved secret otherwise. The TKB-UC11 sample does not use this path; it uses an
Orchestrator credential instead.

## The two mechanisms are interchangeable by name

`UC39/Finnova_System/Finnova-Login.xaml` has the `Get PHI Vault` call **commented out**
(inside a `CommentOut` "Ignored Activities" block) and uses `Get Credential` instead — with
the asset name set to the *PHI account name* (`<ROBOT_ACCOUNT>@<FinnovaTower>`).

So: the Orchestrator credential asset is named after the CyberArk object. That makes
switching mechanisms a config change rather than a code change. Preserve the convention —
name a new credential asset after the vault object it mirrors.

## Choosing where a value goes

| The value is… | Put it in |
|---|---|
| A password, token or key | Orchestrator **Credential** asset (or CyberArk PHI vault) |
| An account/object *name* | `Settings` sheet |
| Environment-specific and changes without redeploy (endpoints, launch paths, report keywords, recipient lists) | `Assets` sheet → Orchestrator **Text** asset |
| Environment-specific but stable (window titles, mail folders) | `Settings` sheet, per `Config_<ENV>.xlsx` |
| Framework tuning (`MaxRetryNumber`, log messages) | `Constants` sheet |
| A business rule a user should change | Camunda DMN table — see the `standards` skill, `references/systems/camunda-system.md` |

## The one standing consent: package restores for this project

**This is a defined, narrow exception to the ask-first rule, written down here rather than left as
an agent's interpretation.**

The ask-first rule is *"does this authenticate to, or change, Orchestrator?"*, and
`uip rpa restore` on this estate **does** authenticate: the package feed is Orchestrator-hosted,
so the restore signs in under whoever's identity the local token holds. It changes nothing. It is
on the list because a read that signs in still signs in.

But the question has to be asked before **every** restore, and a capturing project needs one at
scaffold time and again before the first capture. For a non-developer the result was the worst of
both worlds: *"may I perform an authenticated read against the Orchestrator-hosted feed?"* is not a
question they can judge, and declining it leaves a capture pin that is written and **not in
effect** — which looks applied and does nothing.

So the question is asked **once per project**, in words that can be answered:

> Some steps need to download UiPath packages from the company's package server, which signs in
> with your UiPath account. May I do that automatically for this project whenever a package is
> missing? (yes / ask me each time)

| | |
|---|---|
| **Recorded** | `Documentation/Progress.md`, in the before-we-start table (`\| Package downloads \| yes … \|`). A committed file, and nothing secret goes in it |
| **Scope — and this is the whole exception** | **package restores for this project only** |
| **Explicitly NOT covered** | `uip login` · publishing · `uip or packages upload` · starting a job · creating or changing a process, asset, queue, trigger or folder · **any** other `uip or …` · a restore in a different project |
| **Answered "ask me each time"** | today's behaviour, unchanged: the question before every restore |

**Restate the scope every time the consent is used.** A standing permission whose limits are not
said out loud is how a narrow exception quietly widens.

### Three cases need no consent at all, and that is the bigger half

Before the question is reached, the restore is checked for whether it authenticates **anything**:

| | |
|---|---|
| **Every dependency already in the local NuGet cache** | the restore resolves from disk and contacts no feed. Run it. Note that a cache hit on the two UI Automation packages is **not** enough — a restore resolves the *whole* dependency set, so a Performer carrying `Swisscom.PHI` still reaches the feed for that |
| **No Orchestrator / Automation Suite feed among the configured sources** | the restore authenticates to nothing. Run it |
| **Not signed in** (`uip login status` Expired) | **stop, and do not attempt it.** A restore against a feed you are not signed in to fails as *"the package is not on the feed"* — the wrong diagnosis, and the one that sends someone to change a pin. The sign-in is the person's to run; point at `/connect` |

Sources that cannot be read at all are treated as the Orchestrator case, because guessing wrong in
the other direction means authenticating without consent.

Applied by the `project-scaffolding` skill, `scripts/set-capture-pin.ps1 -AutoRestore`; the six
cases are fixtured in `tests/capture-pin/decision-*`.

**And a failed restore is still never a licence to relax a pin.** If the package is not on the
feed, say exactly that, name the package and version, and stop — do not lower the version, do not
try another, do not touch `mustRestoreAllDependencies`.

## Gaps

- **No Bool asset is evidenced.** If you need one, `Get Asset` supports it, but there is no
  in-house example to copy.
- **No database connection string is evidenced** anywhere in the three projects. Avaloq's
  integration-server coordinates are the closest analogue and live in the Text asset
  `Avaloq_SmartClient_Arguments`. Follow that pattern — a whole connection string in one
  Text asset, or a Credential asset if it embeds a password — but note it is an extrapolation.
- **No asset is asserted as mandatory.** A missing asset logs a `Warn` and the job continues
  with an empty value, usually failing later with an unrelated error. Consider validating
  required keys immediately after `InitAllSettings`.
- **`PHIEndpoint = Obsolete`** is a literal string in `Logic-PHI_Vault_Get.xaml`. It appears
  to be a deprecated argument; confirm with the `Swisscom.PHI` package owner before copying
  it into new code.
