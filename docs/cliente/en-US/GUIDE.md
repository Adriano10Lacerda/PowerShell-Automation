# PowerShell Automation 1.0 — User Guide

A toolkit for IT teams to administer Microsoft environments from one menu: Active Directory users and
groups, Microsoft Entra ID accounts, Group Policy (GPO), computer inventory and reports — with
**simulation mode**, **per-operation authorization** and an **audit log**.

---

## 1. Requirements

| Item | Needed for |
|---|---|
| Windows 10/11 or Windows Server 2016+ | Everything |
| **PowerShell 7.0 or later** (`pwsh`) — [download](https://aka.ms/powershell) | Everything |
| RSAT: Active Directory (`ActiveDirectory` module) | Users, Groups, AD user creation |
| RSAT: Group Policy Management (`GroupPolicy` module) | Policies |
| `Microsoft.Graph.Authentication` and `Microsoft.Graph.Users` (2.x) | Entra ID user creation |
| Domain-joined computer (or access to a domain controller) | Real AD/GPO operations |

Without the optional modules the product runs in **simulation mode** (demo data).

Install the optional modules (PowerShell as administrator):

```powershell
Add-WindowsCapability -Online -Name Rsat.ActiveDirectory.DS-LDS.Tools~~~~0.0.1.0
Add-WindowsCapability -Online -Name Rsat.GroupPolicy.Management.Tools~~~~0.0.1.0
Install-Module Microsoft.Graph.Authentication, Microsoft.Graph.Users -Scope CurrentUser
```

---

## 2. Installation

1. Check the package: `Get-FileHash .\PowerShellAutomation-1.0.0.zip` must match the `.sha256` file.
2. Extract the `.zip` to a temporary folder.
3. In the extracted folder, open PowerShell 7 and run:

   ```powershell
   pwsh -ExecutionPolicy Bypass -File .\Install.ps1
   ```

4. Read the agreement (`EULA.md`) and type **ACCEPT**.

The installer:
- copies the product to `%LOCALAPPDATA%\Programs\PowerShellAutomation` (no administrator rights needed);
- creates the configuration files from the `*.example.json` models;
- creates the **PowerShell Automation** Start Menu shortcut.

**Update:** run `Install.ps1` from the new version. Your configuration files (`*.json`) are **not replaced**.

Silent install: `pwsh -File .\Install.ps1 -AcceptEula -InstallPath D:\Tools\PSA`

---

## 3. First use

1. Open **PowerShell Automation** from the Start Menu.
2. Go to **7. Settings**:
   - **1. Language / Idioma** — English or Português;
   - **2. Active Directory defaults** — NetBIOS domain (e.g. `COMPANY`), default domain controller
     (e.g. `dc01.company.local`) and UPN domain (e.g. `company.com`);
   - **3. Validate configuration file** — checks the password generator settings.
3. Review each module's configuration file (section 5) before any real operation.

---

## 4. How safety works

| Protection | What it does |
|---|---|
| **Simulation mode** | On by default in every configuration file. Shows what *would* happen without changing anything. |
| **Per-operation authorization** | Every real read or change requires typing a phrase (e.g. `AUTORIZAR ALTERAÇÃO`). It is valid for **one** operation. |
| **Confirmation** | Before a change the product shows the current and target state and asks `Y/N`. |
| **Fail closed** | If configuration, authorization or a prerequisite is missing, the operation is refused. |
| **Audit** | Every operation is recorded with date/time, Windows user, computer, module, target, mode and result. Passwords are never recorded. |

Authorization phrases (`AUTORIZAR LEITURA`, `AUTORIZAR ALTERAÇÃO`, `CONSULTAR REAL`, `COLETAR REAL`) are the
same in both languages, so operators always type exactly what is on screen.

**Recommendation:** use a least-privilege account (section 6) and test in a staging environment first.

---

## 5. Menus

| Menu | Functions | Configuration |
|---|---|---|
| **1. Users** | Look up an AD user; unlock, enable, disable; force password change at next logon | Defaults in *Settings* |
| **2. Accounts** | Generate a secure initial password; create AD user; create Entra ID user | `02-Configuration\config.json`, `03-AD-User-Provisioning\AD-Configuration.json`, `04-Entra-ID-User-Provisioning\Entra-Configuration.json` |
| **3. Groups** | Look up group and members; add and remove members | Defaults in *Settings* |
| **4. Computers** | Computer summary and details (AD + inventory) | — |
| **5. Policies** | List and query GPOs and links; simulate GPO creation (simulation only in version 1.0) | — |
| **6. Reports** | Consolidated report; inventory of this computer (JSON/CSV); view audit log | `08-Reporting\Reporting-Configuration.json`, `05-Computer-Inventory\Inventory-Configuration.json` |
| **7. Settings** | Language; AD defaults; validate configuration; show folders | — |

### Turning on real operations (carefully)
In each module's `*.json` file (in the install folder):
- `"SimulationMode": false` — stops simulating;
- AD: `"RealOperations": { "Enabled": true, "Operations": { "CreateUser": true } }` and fill in
  `Domain`, `DomainController`, `TargetOU` and `UserPrincipalName.Domain`;
- Entra ID: fill in `TenantId` and `Domain`, and connect first: `Connect-MgGraph -TenantId <ID> -Scopes "User.ReadWrite.All"`.

Even with real operations enabled, every real operation still asks for authorization and confirmation.

> In version 1.0 the **Policies** menu works **in simulation mode only** (demo data): it neither reads nor changes real GPOs. Real GPO operations are planned for a later version.

---

## 6. Recommended minimum permissions

| Function | Permission |
|---|---|
| Look up users, groups and computers | Domain user (read) |
| Unlock / enable / disable / force password change | Delegation on the OU: *Read/Write lockoutTime*, *userAccountControl* and *pwdLastSet* |
| Add/remove group members | Delegation on the group: *Write Members* |
| Create AD user | Delegation on the target OU: *Create/Delete User objects* |
| Create Entra ID user | **User Administrator** role; Graph scope `User.ReadWrite.All` |
| Inventory of this computer (BitLocker) | Run as local administrator to see BitLocker |

---

## 7. Audit, data and privacy

- Records: `%LOCALAPPDATA%\PowerShellAutomation\Logs\audit-YYYY-MM.jsonl` (one JSON line per operation).
- View in the product: **6. Reports → 3. View audit log**.
- Personal settings: `%LOCALAPPDATA%\PowerShellAutomation\settings.json`.
- The product **sends no data to the Internet** or to the vendor.
- Records never contain passwords; text that looks like a secret is refused.

---

## 8. Uninstall

```powershell
pwsh -File "$env:LOCALAPPDATA\Programs\PowerShellAutomation\Uninstall.ps1"
```

The audit log and personal settings are **kept** (they may be needed as evidence). Add `-RemoveData` to delete them too.

---

## 9. FAQ

**"PowerShell 7 not found" / "requires version 7".** Install PowerShell 7 and use the shortcut (it runs `pwsh`).
Windows PowerShell 5.1 is not supported.

**"is not digitally signed" / execution blocked.** Run the installer with `-ExecutionPolicy Bypass` as in
section 2; it removes the "downloaded from the Internet" mark from the installed files. Organizations with an
`AllSigned` policy should use the digitally signed package provided by the vendor.

**The ActiveDirectory/GroupPolicy module is not available.** Install RSAT (section 1), or use simulation mode.

**I changed the language and a message stayed in the other language.** Some technical details from Windows or
Active Directory appear in the system language. Tell support if it is product text.

**Where are the reports?** In the folder entered when exporting (Reporting) or in the `Reports` folder set in
`Inventory-Configuration.json`.

---

## 10. Support

[To fill in: support channel, e-mail, hours and response time according to the purchased plan.]
Always include the version (shown at the top of the menu) and, if possible, the audit record of the operation.
