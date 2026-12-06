# Instruções para continuar no VS Code com o Claude

## Passo a passo para você (Adriano)

1. Abra o **VS Code** → **File → Open Folder…** → `D:\Projetos\PowerShell-Automation`.
2. Abra o painel do **Claude Code**.
3. Copie o bloco abaixo e cole na conversa. Depois diga o que quer fazer
   (por exemplo: "corrija o item 7 da homologação que falhou").

---

## Texto para colar no Claude do VS Code

```text
CONTEXTO
Projeto: PowerShell Automation 1.0 (branch release/v1.0), produto pago com licença proprietária.
Eu não sou programador: fale comigo em português simples, passo a passo.
Leia primeiro: docs/DIAGNOSTICO-COMERCIAL.md, README.md, CHANGELOG.md e docs/HOMOLOGACAO.md.

DECISÕES JÁ TOMADAS (não pergunte de novo)
- Licença proprietária (LICENSE + EULA.md). Interface V2 é o produto. Idiomas: português + inglês.

REGRAS DE SEGURANÇA (obrigatórias)
- NUNCA execute nada contra Active Directory, Entra ID/Microsoft Graph ou GPO reais.
- Nunca faça commit de *.json de configuração local, relatórios, .bak, senhas ou IDs de tenant.
- Não apague arquivos fora do Git sem me perguntar. Não faça push nem merge sem eu pedir.
- Antes de cada commit: git add -A e pwsh -NoProfile -File .\Tests\Run-AllTests.ps1
  (todas as suítes PASS). Um commit por tarefa, mensagem clara.
- Todo texto novo de tela vai também para Core/Localization/Strings.psd1 (pt-BR, en-US);
  Tests/Test-Localization.ps1 falha se faltar.
- Toda operação nova do menu grava auditoria (Write-V2Audit / Invoke-V2ModuleStep).

GERAR O PACOTE
  pwsh -File .\Tools\Build-Release.ps1 [-CertificateThumbprint <impressão digital>]
  Saída: dist\PowerShellAutomation-<versão>.zip e .sha256

PRÓXIMOS PASSOS POSSÍVEIS
- Corrigir o que falhar na homologação (docs/HOMOLOGACAO.md).
- Versão 1.1: operações reais no menu Políticas; interface gráfica.
```
