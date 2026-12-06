# PowerShell Automation

**IT infrastructure toolkit for Microsoft environments** — Active Directory users and groups,
Microsoft Entra ID accounts, Group Policy, computer inventory and reports, in one bilingual
(Portuguese / English) menu with simulation mode, per-operation authorization and an audit log.

> **Proprietary software.** Version 1.0.0 and later are licensed under [EULA.md](EULA.md).
> Versions published before 1.0.0 remain under the MIT License.

| | |
|---|---|
| Version | 1.0.0 (release candidate) — see [CHANGELOG.md](CHANGELOG.md) |
| Runtime | PowerShell 7+ on Windows |
| Customer guide | [Português](docs/cliente/pt-BR/GUIA.md) · [English](docs/cliente/en-US/GUIDE.md) |
| Homologation plan | [docs/HOMOLOGACAO.md](docs/HOMOLOGACAO.md) |

---

## Run (development)

```powershell
pwsh -File .\10-Interface-V2\Interface-V2.ps1              # language from settings
pwsh -File .\10-Interface-V2\Interface-V2.ps1 -Language en-US
```

## Test

```powershell
pwsh -File .\Tests\Run-AllTests.ps1
```

Every `Test-*.ps1` suite runs in its own process; results go to `TestResults/test-summary.json`.
All suites are offline: Active Directory, Microsoft Graph and Group Policy are replaced by
fail-closed stubs. `02-Configuration/Test-Configuration.ps1` needs a private workspace and runs
only on the homologation VM (`-ConfigurationWorkspaceRoot`). CI runs the same script on every push
(`.github/workflows/tests.yml`).

## Build the customer package

```powershell
pwsh -File .\Tools\Build-Release.ps1                                  # unsigned
pwsh -File .\Tools\Build-Release.ps1 -CertificateThumbprint <thumbprint>   # Authenticode-signed
```

Output: `dist/PowerShellAutomation-<version>.zip` and `.sha256`. Only Git-tracked files are packaged;
tests, harnesses, CI, tools, internal docs, local configuration and backups are excluded.

---

## Architecture

```text
10-Interface-V2/Interface-V2.ps1          entry point: settings + language + audit, then the menu
├─ Interface-V2-Functions.psm1            Users, Groups, Computers, Policies menus
├─ Interface-V2-Menus.psm1                Accounts, Reports, Settings menus
│   └─ 09-Interface/Interface-Functions.psm1   launches modules 01-08
├─ Core/
│   ├─ User, Group, Computer, Security    domain logic used by the V2 menus
│   ├─ Audit/Audit-Log.psm1               append-only JSONL audit trail
│   ├─ Localization/                      pt-BR <-> en-US catalog applied at display time
│   └─ Settings/Settings.psm1             per-user language and AD defaults
└─ 01..08                                 standalone modules (password, configuration,
                                          AD/Entra provisioning, inventory, groups, GPO, reporting)
```

| Folder | Purpose |
|---|---|
| `01-Password-Generator` | Cryptographically random initial passwords |
| `02-Configuration` | Loads and validates `config.json` |
| `03-AD-User-Provisioning` | Creates AD users with naming rules, duplicate handling, UPN |
| `04-Entra-ID-User-Provisioning` | Creates Entra ID users via Microsoft Graph, with tenant validation |
| `05-Computer-Inventory` | Hardware/OS/disk/network/BitLocker inventory, JSON/CSV export confined to an allowed root |
| `06-AD-Group-Management` | Group create / add / remove / list |
| `07-GPO-Management` | GPO list / check / create / links |
| `08-Reporting` | Consolidates module outputs into JSON/CSV reports |
| `09-Interface` | Module launchers (the old terminal menu is kept for development only) |
| `10-Interface-V2` | **The product** |
| `11-Interface-GUI` | Experimental WPF prototype (not shipped) |
| `Core` | Shared logic, audit, localization, settings |
| `Tests`, `Validation` | Test runner, product tests, isolation harnesses |
| `Tools` | Release build |

### Safety model
- `SimulationMode` is `true` in every example configuration.
- Real operations need an explicit switch at the function boundary (`-AllowRealRead`, `-AllowRealWrite`,
  `-AllowRealOperation`) **and** a typed, single-use authorization phrase in the menu.
- Mutating functions support `-WhatIf`/`-Confirm`, including an inherited `$WhatIfPreference`.
- Missing configuration, authorization or prerequisites fail closed.
- Every menu operation is written to `%LOCALAPPDATA%\PowerShellAutomation\Logs\audit-YYYY-MM.jsonl`;
  secret-looking text is refused.

### Adding UI text
Write the text in `Write-Host`/`Read-Host` as usual and add a `(pt-BR, en-US)` pair to
`Core/Localization/Strings.psd1`. `Tests/Test-Localization.ps1` fails if any UI text is missing.

---

Copyright (c) 2026 Adriano Felix Lacerda. All rights reserved.
