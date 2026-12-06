# PowerShell Automation 1.0 — Guia do Usuário

Ferramenta para equipes de TI administrarem ambientes Microsoft em um único menu:
usuários e grupos do Active Directory, contas no Microsoft Entra ID, políticas de grupo (GPO),
inventário de computadores e relatórios — com **modo simulação**, **autorização a cada operação**
e **registro de auditoria**.

---

## 1. Requisitos

| Item | Necessário para |
|---|---|
| Windows 10/11 ou Windows Server 2016+ | Tudo |
| **PowerShell 7.0 ou superior** (`pwsh`) — [download](https://aka.ms/powershell) | Tudo |
| RSAT: Active Directory (módulo `ActiveDirectory`) | Usuários, Grupos, criação de usuário AD |
| RSAT: Group Policy Management (módulo `GroupPolicy`) | Políticas |
| `Microsoft.Graph.Authentication` e `Microsoft.Graph.Users` (2.x) | Criação de usuário no Entra ID |
| Computador no domínio (ou com acesso a um controlador de domínio) | Operações reais de AD/GPO |

Sem os módulos opcionais, o produto funciona em **modo simulação** (dados de demonstração).

Instalar os módulos opcionais (PowerShell como administrador):

```powershell
Add-WindowsCapability -Online -Name Rsat.ActiveDirectory.DS-LDS.Tools~~~~0.0.1.0
Add-WindowsCapability -Online -Name Rsat.GroupPolicy.Management.Tools~~~~0.0.1.0
Install-Module Microsoft.Graph.Authentication, Microsoft.Graph.Users -Scope CurrentUser
```

---

## 2. Instalação

1. Confira a integridade do pacote: o valor de `Get-FileHash .\PowerShellAutomation-1.0.0.zip`
   deve ser igual ao do arquivo `.sha256` que acompanha o pacote.
2. Extraia o `.zip` em uma pasta temporária.
3. Na pasta extraída, abra o PowerShell 7 e execute:

   ```powershell
   pwsh -ExecutionPolicy Bypass -File .\Install.ps1
   ```

4. Leia o contrato (`EULA.md`) e digite **ACEITO** para continuar.

O instalador:
- copia o produto para `%LOCALAPPDATA%\Programs\PowerShellAutomation` (não precisa ser administrador);
- cria os arquivos de configuração a partir dos modelos `*.example.json`;
- cria o atalho **PowerShell Automation** no menu Iniciar.

**Atualizar:** rode o `Install.ps1` da versão nova. Suas configurações (`*.json`) **não são substituídas**.

Instalação silenciosa: `pwsh -File .\Install.ps1 -AcceptEula -InstallPath D:\Ferramentas\PSA`

---

## 3. Primeiro uso

1. Abra **PowerShell Automation** pelo menu Iniciar.
2. Vá em **7. Configurações**:
   - **1. Idioma / Language** — Português ou English;
   - **2. Padrões do Active Directory** — domínio NetBIOS (ex.: `EMPRESA`), controlador de domínio
     padrão (ex.: `dc01.empresa.local`) e domínio do UPN (ex.: `empresa.com.br`);
   - **3. Validar arquivo de configuração** — confere o gerador de senhas.
3. Ajuste os arquivos de configuração de cada módulo (seção 5) antes de qualquer operação real.

---

## 4. Como a segurança funciona

| Proteção | O que faz |
|---|---|
| **Modo simulação** | Ligado por padrão em todos os arquivos de configuração. Mostra o que *seria* feito, sem alterar nada. |
| **Autorização por operação** | Toda leitura ou alteração real exige digitar uma frase (ex.: `AUTORIZAR ALTERAÇÃO`). A autorização vale para **uma** operação. |
| **Confirmação** | Antes de alterar, o produto mostra o estado atual e o estado final e pede `S/N`. |
| **Bloqueio por padrão** | Se a configuração, a autorização ou um pré-requisito faltar, a operação é recusada. |
| **Auditoria** | Cada operação é registrada com data/hora, usuário do Windows, computador, módulo, alvo, modo e resultado. Senhas nunca são registradas. |

As frases de autorização (`AUTORIZAR LEITURA`, `AUTORIZAR ALTERAÇÃO`, `CONSULTAR REAL`, `COLETAR REAL`)
são iguais nos dois idiomas, para que o operador sempre digite exatamente o que está na tela.

**Recomendação:** use uma conta com o mínimo de permissões (seção 6) e teste em um ambiente de
homologação antes da produção.

---

## 5. Menus

| Menu | Funções | Configuração |
|---|---|---|
| **1. Usuários** | Consultar usuário do AD; desbloquear, ativar, desativar; forçar troca de senha no próximo logon | Padrões em *Configurações* |
| **2. Contas** | Gerar senha inicial segura; criar usuário no AD; criar usuário no Entra ID | `02-Configuration\config.json`, `03-AD-User-Provisioning\AD-Configuration.json`, `04-Entra-ID-User-Provisioning\Entra-Configuration.json` |
| **3. Grupos** | Consultar grupo e membros; adicionar e remover membros | Padrões em *Configurações* |
| **4. Computadores** | Resumo e detalhes de um computador (AD + inventário) | — |
| **5. Políticas** | Listar e consultar GPOs e vínculos; simular criação de GPO (somente simulação na versão 1.0) | — |
| **6. Relatórios** | Relatório consolidado; inventário deste computador (JSON/CSV); ver auditoria | `08-Reporting\Reporting-Configuration.json`, `05-Computer-Inventory\Inventory-Configuration.json` |
| **7. Configurações** | Idioma; padrões do AD; validar configuração; mostrar pastas | — |

### Ligar operações reais (com cuidado)
Nos arquivos `*.json` de cada módulo (na pasta de instalação):
- `"SimulationMode": false` — deixa de simular;
- no AD: `"RealOperations": { "Enabled": true, "Operations": { "CreateUser": true } }` e preencha
  `Domain`, `DomainController`, `TargetOU` e `UserPrincipalName.Domain`;
- no Entra ID: preencha `TenantId` e `Domain` e conecte antes: `Connect-MgGraph -TenantId <ID> -Scopes "User.ReadWrite.All"`.

Mesmo com a configuração ligada, cada operação real ainda pede autorização e confirmação.

> Na versão 1.0, o menu **Políticas** funciona **somente em modo simulação** (dados de demonstração): ele não consulta nem altera GPOs reais. As operações reais de GPO chegam em uma próxima versão.

---

## 6. Permissões mínimas recomendadas

| Função | Permissão |
|---|---|
| Consultar usuários, grupos e computadores | Usuário do domínio (leitura) |
| Desbloquear / ativar / desativar / forçar troca de senha | Delegação na OU: *Read/Write lockoutTime*, *userAccountControl* e *pwdLastSet* |
| Adicionar/remover membros de grupo | Delegação no grupo: *Write Members* |
| Criar usuário no AD | Delegação na OU de destino: *Create/Delete User objects* |
| Criar usuário no Entra ID | Função **User Administrator**; escopo Graph `User.ReadWrite.All` |
| Inventário deste computador (BitLocker) | Executar como administrador local para ver o BitLocker |

---

## 7. Auditoria, dados e privacidade

- Registros: `%LOCALAPPDATA%\PowerShellAutomation\Logs\audit-AAAA-MM.jsonl` (uma linha JSON por operação).
- Ver pelo produto: **6. Relatórios → 3. Ver registro de auditoria**.
- Configurações pessoais: `%LOCALAPPDATA%\PowerShellAutomation\settings.json`.
- O produto **não envia dados para a internet** nem para o fornecedor.
- Os registros não contêm senhas; textos que pareçam conter segredos são recusados.

---

## 8. Desinstalação

```powershell
pwsh -File "$env:LOCALAPPDATA\Programs\PowerShellAutomation\Uninstall.ps1"
```

Os registros de auditoria e as configurações pessoais são **mantidos** (podem servir de evidência).
Para apagar também: acrescente `-RemoveData`.

---

## 9. Perguntas frequentes

**"O PowerShell 7 não foi encontrado" / "requires version 7".** Instale o PowerShell 7 e abra pelo atalho
(ele usa o `pwsh`). O Windows PowerShell 5.1 não é suportado.

**"não está assinado digitalmente" / execução bloqueada.** Rode o instalador com
`-ExecutionPolicy Bypass` como na seção 2; ele remove a marca de "baixado da internet" dos arquivos instalados.
Em empresas com política `AllSigned`, use o pacote assinado digitalmente fornecido pelo fornecedor.

**O módulo ActiveDirectory/GroupPolicy não está disponível.** Instale o RSAT (seção 1).
Sem ele, use o modo simulação.

**Mudei o idioma e uma mensagem continuou no outro idioma.** Alguns detalhes técnicos vindos do Windows
ou do Active Directory aparecem no idioma do sistema. Informe ao suporte se for um texto do produto.

**Onde ficam os relatórios?** Na pasta informada na hora de exportar (Reporting) ou na pasta `Reports`
indicada em `Inventory-Configuration.json`.

---

## 10. Suporte

[Preencher: canal de atendimento, e-mail, horário e prazo de resposta conforme o plano contratado.]
Informe sempre a versão (aparece no topo do menu) e, se possível, o trecho do registro de auditoria da operação.
