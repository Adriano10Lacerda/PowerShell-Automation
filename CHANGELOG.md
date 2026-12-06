# Changelog / Histórico de versões

## 1.0.0 — 2026-12 (candidata a lançamento / release candidate)

### Novo / New
- Produto único baseado na Interface V2, com os menus **Contas**, **Relatórios** e **Configurações**
  ligados aos módulos de senha, criação de usuário (AD e Entra ID), relatórios e inventário.
  / Single product built on Interface V2, with **Accounts**, **Reports** and **Settings** menus.
- Interface bilíngue (português e inglês), escolhida em Configurações ou com `-Language`.
  / Bilingual UI (Portuguese and English).
- Registro de auditoria permanente (JSON Lines) para cada operação, sem senhas.
  / Persistent audit log (JSON Lines) for every operation, without passwords.
- Configurações por usuário (idioma e padrões do Active Directory); nenhum domínio fixo no código.
  / Per-user settings (language and Active Directory defaults); no hard-coded domain.
- Instalador, desinstalador, atalho no menu Iniciar e pacote de lançamento com SHA256 e assinatura opcional.
  / Installer, uninstaller, Start Menu shortcut and release package with SHA256 and optional signing.
- Licença proprietária (EULA). / Proprietary license (EULA).

### Corrigido / Fixed
- A exportação real de relatórios (Reporting) falhava sempre. / Real Reporting export always failed.
- Grupos AD e GPO ignoravam o `WhatIf` herdado do chamador. / AD Groups and GPO ignored an inherited `WhatIf`.
- Testes de inventário com simulações quebradas. / Broken stubs in the inventory tests.
- Scripts exigem PowerShell 7 explicitamente. / Scripts explicitly require PowerShell 7.

### Limitações conhecidas / Known limitations
- Menu Políticas: somente simulação. / Policies menu: simulation only.
- A interface gráfica (11-Interface-GUI) é experimental e não faz parte do pacote.
  / The GUI (11-Interface-GUI) is experimental and not part of the package.
- Ainda não homologado em ambiente real de AD/Entra ID/GPO (ver docs/HOMOLOGACAO.md).
  / Not yet validated against real AD/Entra ID/GPO (see docs/HOMOLOGACAO.md).

Versões anteriores à 1.0.0 foram publicadas sob licença MIT. / Versions before 1.0.0 were published under the MIT License.
