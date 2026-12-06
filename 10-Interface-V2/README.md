# Interface V2 — o produto

Ponto de entrada do PowerShell Automation 1.0.

## Requisitos
- Windows com **PowerShell 7.0 ou superior** (`pwsh`).
- Opcionais: RSAT (ActiveDirectory, GroupPolicy) e Microsoft.Graph 2.x para operações reais.

## Executar

```powershell
pwsh -File .\10-Interface-V2\Interface-V2.ps1
pwsh -File .\10-Interface-V2\Interface-V2.ps1 -Language en-US
```

## Arquivos
| Arquivo | Conteúdo |
|---|---|
| `Interface-V2.ps1` | Inicialização: configurações, idioma, auditoria de sessão |
| `Interface-V2-Functions.psm1` | Menus Usuários, Grupos, Computadores, Políticas |
| `Interface-V2-Menus.psm1` | Menus Contas, Relatórios, Configurações (chamam os módulos 01–08) |
| `Test-Interface-V2.ps1` | Testes offline da interface |

## Menus
1. Usuários · 2. Contas · 3. Grupos · 4. Computadores · 5. Políticas (somente simulação na 1.0) ·
6. Relatórios · 7. Configurações

Segurança, auditoria e idiomas: ver o [README principal](../README.md) e o
[guia do cliente](../docs/cliente/pt-BR/GUIA.md).
