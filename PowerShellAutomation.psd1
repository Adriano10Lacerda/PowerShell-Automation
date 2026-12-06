@{
    # Product manifest: single place for name, version and requirements.
    # Keep ModuleVersion equal to Core/Settings/Settings.psm1 ($script:ProductVersion);
    # Tests/Test-ProductPackaging.ps1 checks that they match.
    ModuleVersion        = '1.0.0'
    GUID                 = '6d3f2a8e-6b1c-4f7e-9a51-2c9e0b7d4a13'
    Author               = 'Adriano Felix Lacerda'
    CompanyName          = 'Adriano Felix Lacerda'
    Copyright            = '(c) 2026 Adriano Felix Lacerda. All rights reserved. Proprietary - see EULA.md.'
    Description          = 'PowerShell Automation - IT infrastructure toolkit for Active Directory, Microsoft Entra ID, Group Policy, computer inventory and reporting, with simulation mode, per-operation authorization and audit log.'
    PowerShellVersion    = '7.0'
    CompatiblePSEditions = @('Core')
    FunctionsToExport    = @()
    CmdletsToExport      = @()
    VariablesToExport    = @()
    AliasesToExport      = @()
    PrivateData          = @{
        PSData = @{
            Tags         = @('ActiveDirectory', 'EntraID', 'GPO', 'Inventory', 'Automation', 'Windows')
            LicenseUri   = 'EULA.md'
            ReleaseNotes = 'See CHANGELOG.md'
            # Optional components, checked at runtime by each module:
            #   ActiveDirectory (RSAT)            - Users, Groups, AD provisioning
            #   GroupPolicy (RSAT)                - Policies
            #   Microsoft.Graph.Authentication,
            #   Microsoft.Graph.Users (>= 2.0)    - Entra ID provisioning
        }
    }
}
