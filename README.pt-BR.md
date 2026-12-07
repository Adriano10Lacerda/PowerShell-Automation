# PowerShell Automation Toolkit
## Automação de TI Corporativa

Português · [English](README.md)

![PowerShell](https://img.shields.io/badge/PowerShell-7+-5391FE?style=flat&logo=powershell&logoColor=white)
![Active Directory](https://img.shields.io/badge/Active_Directory-0078D6?style=flat&logo=windows&logoColor=white)
![Entra ID](https://img.shields.io/badge/Microsoft_Entra_ID-0078D4?style=flat&logo=microsoft&logoColor=white)
![Tests](https://img.shields.io/badge/Testes-696_aprovados-brightgreen?style=flat)
![License](https://img.shields.io/badge/Licen%C3%A7a-MIT-green?style=flat)

![Interface do PowerShell Automation Toolkit](docs/interface.png)

Toolkit modular em PowerShell que automatiza tarefas comuns de infraestrutura e administração de TI: Active Directory local, Microsoft Entra ID, inventário de computadores, Group Policy e relatórios.

O projeto foi estruturado para ser reutilizado em diferentes ambientes, com arquivos de configuração externos, **Modo Simulação**, validações, tratamento de erros e testes automatizados.

> Este é um resumo em português. A documentação completa (configuração, dependências e testes) está no [README em inglês](README.md).

---

## Módulos

| Módulo | Função |
|---|---|
| 01 - Password Generator | Geração de senhas |
| 02 - Configuration | Validação de configuração |
| 03 - AD User Provisioning | Criação de usuários no Active Directory |
| 04 - Entra ID User Provisioning | Criação de usuários no Entra ID via Microsoft Graph |
| 05 - Computer Inventory | Inventário de computadores (CIM/WMI, BitLocker) |
| 06 - AD Group Management | Gestão de grupos do AD |
| 07 - GPO Management | Gestão de GPOs |
| 08 - Reporting | Relatórios em JSON/CSV |
| 09 - Interface | Menu central e launcher |
| 10 - Interface V2 | Interface alternativa de linha de comando |
| 11 - Interface GUI | Interface gráfica em WPF |
| Core | Componentes reutilizáveis (AD, auditoria, BitLocker, computador, grupos, logs, segurança, usuários) |

Os módulos podem ser usados de forma independente ou pela interface central.

## Segurança e validação

- Modo Simulação nos módulos que alteram o ambiente
- Validação de configuração e de entradas
- Detecção de duplicidade
- Nenhuma credencial de produção ou de tenant no código
- Configurações locais fora do repositório (`.gitignore`), apenas arquivos `.example.json` são publicados
- Entrada de senha segura no provisionamento do Entra ID

## Testes automatizados

| Área | Scripts | Testes aprovados |
|---|---:|---:|
| Módulos 01–09 | 9 | 190 |
| Interfaces 10–11 | 2 | 102 |
| Componentes Core | 8 | 404 |
| **Total** | **19** | **696** |

Os testes validam o comportamento em ambiente de desenvolvimento e **não substituem** testes de integração, segurança e aceitação em um ambiente real.

## Como usar

```powershell
git clone https://github.com/Adriano10Lacerda/PowerShell-Automation.git
cd PowerShell-Automation
.\09-Interface\Interface.ps1
```

Antes de executar um módulo, crie a configuração local a partir do arquivo `.example.json` correspondente e mantenha o `SimulationMode` ativo durante a validação. Os passos detalhados estão na seção [Configuration](README.md#configuration).

**Requisitos:** Windows, PowerShell 7+, e conforme o módulo: RSAT (`ActiveDirectory`, `GroupPolicy`) e Microsoft Graph PowerShell SDK.

## Tecnologias

PowerShell 7+ · Active Directory · Microsoft Graph PowerShell SDK · GroupPolicy · CIM/WMI · WPF · JSON/CSV · Git

## Autor

**Adriano Felix Lacerda**: Infraestrutura / Cloud / Automação · [GitHub](https://github.com/Adriano10Lacerda)

## Licença

Distribuído sob a licença MIT. Veja [LICENSE](LICENSE).
