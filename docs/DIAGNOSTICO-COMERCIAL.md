# Diagnóstico Comercial — PowerShell Automation

Atualizado em 06/12/2026 · Branch `release/v1.0` · Versão 1.0.0 (candidata a lançamento)
Ambiente: Windows 11, PowerShell 7.7, PC **fora de domínio** — nenhum AD, Entra ID ou GPO real foi tocado.

---

## 1. Situação atual

| Item | Antes | Agora |
|---|---|---|
| Testes automáticos | 22 de 28 suítes passando | **29 de 29** (+1 que só roda no laboratório) |
| Execução dos testes | Uma suíte por vez | `Tests/Run-AllTests.ps1` + GitHub Actions |
| Licença | MIT (cópia livre) | **Proprietária** + EULA (modelo, falta revisão jurídica) |
| Produto | 3 interfaces | **Uma**: Interface V2, com 7 menus |
| Idioma | Misturado | **Português e inglês** (troca em Configurações) |
| Auditoria | Não gravava nada | Registro permanente de cada operação, sem senhas |
| Domínio fixo no código | `BRSPO` | Nenhum — vem das Configurações |
| Instalação | Não existia | `Install.ps1`, `Uninstall.ps1`, atalho no menu Iniciar |
| Pacote de venda | Não existia | `Tools/Build-Release.ps1` → `.zip` + SHA256, assinatura opcional |
| Documentação de cliente | Não existia | Guia PT e EN, CHANGELOG, roteiro de homologação |

### Histórico de commits (`release/v1.0`)
1. `fix(v1)` — exportação de relatórios quebrada; `WhatIf` herdado ignorado em Grupos AD e GPO;
   testes de inventário; exigência de PowerShell 7.
2. `chore(v1)` — executor único de testes, CI, nomes de pastas profissionais.
3. `feat(v1)` — Interface V2 como produto, bilíngue, auditoria e configurações.
4. `fix(v1)` — reparo de um arquivo da V2 corrompido no passo 3.
5. `feat(v1)` — licença, instalador, pacote e documentação.

---

## 2. O que ainda falta (depende do Adriano)

| # | Tarefa | Por quê |
|---|---|---|
| 1 | **Homologação real** seguindo `docs/HOMOLOGACAO.md` (VM + tenant de teste) | Nenhuma operação real foi testada ainda |
| 2 | **Revisão jurídica do EULA** e preencher os campos `[ ]` (CPF/CNPJ, endereço, e-mail, garantia, foro) | Contrato precisa ter validade |
| 3 | **Repositório GitHub privado** antes de vender | O código é público hoje |
| 4 | **Certificado de assinatura de código** (≈ US$ 200–500/ano) | Empresas com política `AllSigned` |
| 5 | Definir **preço, plano de suporte** e preencher a seção Suporte dos guias | Comercial |
| 6 | Apagar `.bak` e relatórios do seu PC na pasta do projeto (fora do Git) | Limpeza; não vão no pacote |

## 3. Limitações conhecidas da 1.0
- Menu **Políticas** funciona só em simulação.
- A interface gráfica (11) é experimental e não vai no pacote.
- Mensagens vindas do Windows/AD aparecem no idioma do sistema.
