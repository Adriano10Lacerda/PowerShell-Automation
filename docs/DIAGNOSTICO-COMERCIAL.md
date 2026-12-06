# Diagnóstico Comercial — PowerShell-Automation

Data: 06/12/2026 · Branch analisada: `missao-28-computer-core` (commit `cfd542d`)
Ambiente da análise: Windows 11, PowerShell 7.7, PC **fora de domínio** (nenhum AD, Entra ou GPO real foi tocado).
Os testes rodaram numa **cópia isolada** do projeto.

---

## 1. O que o projeto é

Uma caixa de ferramentas em PowerShell para técnicos de TI (suporte N2/N3, SysAdmin, MSPs).
Ela centraliza, num menu, tarefas do dia a dia em ambientes Microsoft:

| # | Módulo | O que faz |
|---|---|---|
| 01 | Password Generator | Gera senhas seguras (prefixo + data + parte aleatória criptográfica) |
| 02 | Configuration | Lê e valida as configurações da empresa (JSON) |
| 03 | AD User Provisioning | Cria usuários no Active Directory local com padrão de nomes |
| 04 | Entra ID Provisioning | Cria usuários na nuvem Microsoft (Microsoft Graph) |
| 05 | Computer Inventory | Coleta hardware, sistema, discos, rede e BitLocker; exporta JSON/CSV |
| 06 | AD Group Management | Cria grupos, adiciona/remove membros |
| 07 | GPO Management | Lista, cria e inspeciona políticas de grupo |
| 08 | Reporting | Junta os resultados e gera relatórios |
| 09 | Interface (menu) | **Menu principal da V1** |
| 10 | Interface V2 | Menu alternativo, o único que usa a pasta `Core` |
| 11 | Interface GUI | Tela gráfica (WPF) — hoje **só simulação** |

Ponto forte: segurança bem pensada — modo simulação, `-WhatIf`, autorização explícita
(`AllowRealOperation`), bloqueio por padrão ("fail closed"), validação de caminhos.

---

## 2. Testes — antes e depois

| | Antes | Depois das correções |
|---|---|---|
| Suítes que passam | 22 de 28 | **26 de 27** executáveis |
| Falhas | Configuração, Inventário, Grupos AD, GPO, Reporting, Safe-Draft | Só `Core/Computer/Test-ComputerCore-Safe-Draft.ps1` (rascunho antigo) |

`02-Configuration/Test-Configuration.ps1` **não roda neste PC de propósito**: o teste exige uma pasta
de trabalho cujas pastas-pai (até `C:\`) não possam ser alteradas por outros usuários. Isso só existe
numa VM preparada. Rode-o na VM de homologação, com `-WorkspaceRoot <pasta vazia e privada>`.

---

## 3. Correções feitas nesta análise (ainda NÃO commitadas)

| # | Arquivo | Problema | Gravidade |
|---|---|---|---|
| 1 | `08-Reporting/Reporting-Functions.psm1` | **A exportação real de relatórios falhava sempre**: o parâmetro `CreatedFiles` não aceitava a lista vazia do primeiro arquivo. Adicionado `[AllowEmptyCollection()]`. | **Alta** — função principal quebrada |
| 2 | `06-AD-Group-Management/Group-Functions.psm1` | Se quem chamava ativasse o `WhatIf` por variável (`$WhatIfPreference`), o módulo **ignorava e seguia para a operação real**. Agora respeita. | **Alta** — segurança |
| 3 | `07-GPO-Management/GPO-Functions.psm1` | Mesmo problema do item 2, na criação de GPO. | **Alta** — segurança |
| 4 | `05-Computer-Inventory/Test-ComputerInventory.ps1` | Stubs de teste com parâmetro duplicado, limpeza que não funcionava e stub que não era instalado → 7 falhas falsas. O código do produto estava certo. | Média (teste) |
| 5 | 11 scripts de entrada (`01`…`11`) | Adicionado `#Requires -Version 7.0`. Sem isso, o cliente que rodar no PowerShell 5.1 (o padrão do Windows) vê erros confusos em vez de "instale o PowerShell 7". | Média — experiência do cliente |

---

## 4. O que impede vender hoje (por ordem de prioridade)

### 🔴 Bloqueadores
1. **Licença MIT.** Ela permite que qualquer pessoa copie, revenda e use de graça. Para vender,
   é preciso trocar por licença proprietária/EULA (ou modelo "open core"). **Decisão sua.**
2. **Nunca testado em ambiente real.** Nenhuma operação em AD, Entra ID ou GPO real foi validada.
   Precisa de um laboratório: VM com Windows Server (avaliação gratuita, 180 dias) + domínio de teste,
   e um tenant de teste Microsoft 365 (Programa de Desenvolvedor). **Só você pode montar isso.**
3. **Três interfaces diferentes e código duplicado.** O menu principal (09) usa os módulos 01–08;
   a pasta `Core` (com auditoria) só é usada pela Interface V2. Para o cliente, deve existir **um**
   produto, com **um** menu.
4. **Sem registro de auditoria no menu principal.** O `Core/Audit` existe, mas os módulos 01–09
   não registram quem fez o quê. Empresas compram ferramentas de administração exigindo isso.

### 🟠 Importantes
5. **Sem empacotamento:** não há manifesto de módulo (`.psd1`), instalador, versão nem
   assinatura digital de código. Empresas com `ExecutionPolicy AllSigned` não conseguem rodar.
6. **Sem execução única de testes / CI:** cada suíte roda separada; não há `Run-AllTests.ps1`
   nem GitHub Actions. O próprio relatório V1 diz que os totais históricos não batem.
7. **Mistura de português e inglês** no menu e nas mensagens; vários arquivos sem BOM UTF-8.
8. **Documentação de cliente inexistente:** guia de instalação, permissões necessárias
   (escopos do Graph, delegação no AD), requisitos, FAQ, política de suporte.

### 🟡 Arrumação
9. Rascunhos e nomes de "missão" no repositório (`Test-ComputerCore-Safe-Draft.ps1`,
   `Test-ComputerCore-Isolated-20261021-120424.ps1`, `Validation/Missao28`, `Missao40`).
10. README com totais de testes conflitantes (696 / 695 / 656 / 667).
11. Na sua pasta local há ~30 arquivos `.bak` e relatórios de inventário **do seu próprio PC**
    (ignorados pelo Git — não vazam, mas convém apagar antes de gerar um pacote de venda).

### ✅ O que já está bom
- Nenhuma senha, token ou ID real de tenant está no Git (verificado no histórico também).
- Gerador de senha usa gerador criptográfico correto.
- Controles de segurança (simulação, autorização, WhatIf, validação de caminhos) bem desenhados.

---

## 5. Decisões que só você pode tomar

1. **Licença:** proprietária (EULA) ou open core (base grátis + edição paga)?
2. **Qual interface é o produto da V1:** menu de terminal (09), Interface V2, ou GUI?
   (Recomendação: terminal 09 na V1; GUI vira a V1.1.)
3. **Idioma do produto:** só português (mercado BR) ou PT + EN?
4. **Laboratório de testes reais:** você consegue montar a VM + tenant de teste?
