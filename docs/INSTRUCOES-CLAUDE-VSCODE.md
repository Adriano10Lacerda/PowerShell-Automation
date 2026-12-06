# Instruções para continuar no VS Code com o Claude

## Passo a passo para você (Adriano)

1. Abra o **VS Code**.
2. Menu **File → Open Folder…** e escolha `D:\Projetos\PowerShell-Automation`.
3. Abra o painel do **Claude Code** (ícone do Claude na barra lateral).
4. Copie **todo** o texto do bloco abaixo (de `CONTEXTO` até o fim) e cole na conversa do Claude.
5. Quando ele fizer uma pergunta de decisão (licença, interface, idioma), responda.
   Ele vai trabalhar por fases e parar no fim de cada uma para você aprovar.

---

## Texto para colar no Claude do VS Code

```text
CONTEXTO
Você vai continuar o trabalho de deixar este projeto (PowerShell-Automation) pronto para venda.
Eu não sou programador: fale comigo em português simples, passo a passo.
Leia primeiro, por completo:
  - docs/DIAGNOSTICO-COMERCIAL.md  (diagnóstico feito antes, com o que já foi corrigido)
  - docs/V1-Completion-Report.md
  - README.md

REGRAS DE SEGURANÇA (obrigatórias)
- NUNCA execute nada contra Active Directory, Entra ID/Microsoft Graph ou GPO reais.
  Não chame Connect-MgGraph nem use -AllowRealOperation fora de testes com stubs.
- Rode os testes sempre com: pwsh -NoProfile -NonInteractive -File <teste>
- Nunca faça commit de *.json de configuração local, relatórios, .bak, senhas ou IDs de tenant.
- Não apague arquivos fora do Git sem me perguntar.
- Trabalhe numa branch nova: release/v1.0. Faça um commit ao final de cada fase,
  com mensagem clara. Não faça push nem merge sem eu pedir.
- Ao terminar cada fase: rode todos os testes, me mostre a tabela de resultados
  e PARE para eu aprovar antes da próxima.

ANTES DE COMEÇAR, ME PERGUNTE (uma pergunta por vez, com recomendação):
  1. Licença: proprietária com EULA, ou open core?
  2. Qual interface será o produto V1: menu 09 (recomendado), V2 ou GUI?
  3. Idioma: só português, ou português + inglês?

FASE 0 — Salvar o que já foi corrigido
- Crie a branch release/v1.0 a partir da branch atual.
- As alterações não commitadas no working tree são correções já testadas
  (descritas na seção 3 do diagnóstico). Revise o diff e faça um commit:
  "fix(v1): reporting export, inherited WhatIf in AD groups/GPO, inventory test stubs, require PS7".
- Inclua docs/DIAGNOSTICO-COMERCIAL.md e docs/INSTRUCOES-CLAUDE-VSCODE.md.

FASE 1 — Executor único de testes + CI
- Crie Tests/Run-AllTests.ps1 que roda cada suíte Test-*.ps1 em um processo pwsh separado,
  com timeout, e gera um resumo (tabela + JSON em TestResults/, que fica no .gitignore)
  com: suíte, código de saída, passou/falhou, versão do PowerShell, data.
- Pule Test-Configuration.ps1 a menos que seja passado -WorkspaceRoot (ele exige VM).
- Crie .github/workflows/tests.yml (runs-on: windows-latest, pwsh) que roda esse script.
- Meta: 100% das suítes passando.

FASE 2 — Arrumação do repositório
- Remova do Git o rascunho Core/Computer/Test-ComputerCore-Safe-Draft.ps1 (está falhando)
  e decida, comigo, o destino das variantes antigas de teste do Computer Core.
- Renomeie/organize Validation/Missao28 e Missao40 para nomes profissionais
  (ex.: Tests/Integration/...), ajustando caminhos internos e mantendo os testes passando.
- Corrija o README: um único número de testes, gerado pelo Run-AllTests.ps1.
- Padronize os arquivos .ps1/.psm1 com texto em português para UTF-8 com BOM.

FASE 3 — Um produto, um menu, com auditoria
- Use a interface escolhida na minha resposta 2 como única porta de entrada.
- Ligue o Core/Audit ao menu: cada operação (simulada ou real) grava um registro
  (data, usuário do Windows, módulo, operação, alvo, modo simulação/real, resultado)
  em um log JSONL local, sem gravar senhas.
- Unifique o idioma das mensagens conforme minha resposta 3.
- Crie testes para a auditoria.

FASE 4 — Empacotamento
- Crie um manifesto de módulo (PowerShellAutomation.psd1) com versão 1.0.0, autor,
  requisitos (PowerShell 7, ActiveDirectory/GroupPolicy/Microsoft.Graph opcionais).
- Crie Install.ps1 e Uninstall.ps1 (instala em pasta do usuário, cria atalho do menu,
  copia os *.example.json para configs locais se não existirem, nunca sobrescreve).
- Crie Build-Release.ps1 que gera um .zip limpo em dist/ (sem .bak, relatórios,
  configs locais, testes internos) e um arquivo SHA256.
- Prepare o script para assinatura digital (Set-AuthenticodeSignature) com certificado
  informado por parâmetro; não crie nem compre certificado.

FASE 5 — Documentação de cliente (em docs/cliente/)
- GUIA-INSTALACAO.md, GUIA-USO.md (um passo a passo por módulo, com prints do modo Demo),
  PERMISSOES.md (escopos do Microsoft Graph e delegações do AD mínimas por módulo),
  REQUISITOS.md, FAQ.md, CHANGELOG.md.
- LICENSE/EULA conforme minha resposta 1 (texto modelo, marcado para revisão jurídica).

FASE 6 — Roteiro de homologação real (eu executo)
- Escreva docs/HOMOLOGACAO.md: como montar uma VM Windows Server de avaliação com domínio
  de laboratório e um tenant de teste Microsoft 365, e um checklist de testes manuais
  por módulo com o resultado esperado. Inclua como rodar Test-Configuration.ps1 lá.
- NÃO execute nada disso; só prepare o roteiro para eu seguir.

AO FINAL
- Me entregue um resumo: o que foi feito em cada fase, resultado dos testes,
  e o que ainda depende de mim (laboratório real, certificado, revisão jurídica, preço).
```
