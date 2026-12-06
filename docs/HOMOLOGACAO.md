# Roteiro de Homologação — PowerShell Automation 1.0

Documento **interno** (não vai no pacote do cliente). Objetivo: provar, num laboratório isolado,
que cada operação real funciona e que as proteções bloqueiam o que devem bloquear.
Só depois de passar aqui o produto deve ser vendido como "pronto para produção".

> Nunca faça estes testes no domínio ou no tenant de uma empresa real.

---

## 1. Montar o laboratório (uma vez)

### 1.1 Máquina virtual com domínio de teste
1. Ative o **Hyper-V** no Windows 11 Pro: *Painel de Controle → Programas → Ativar recursos do Windows → Hyper-V*.
2. Baixe o **Windows Server 2022 Evaluation** (gratuito por 180 dias) no Microsoft Evaluation Center.
3. Crie a VM **LAB-DC01** (4 GB RAM, 60 GB disco), instale o Windows Server e, no PowerShell como administrador:

   ```powershell
   Install-WindowsFeature AD-Domain-Services, GPMC -IncludeManagementTools
   Install-ADDSForest -DomainName lab.local -DomainNetbiosName LAB -InstallDns
   ```

4. Depois de reiniciar, crie a estrutura de teste:

   ```powershell
   New-ADOrganizationalUnit -Name Homologacao -Path "DC=lab,DC=local"
   New-ADGroup -Name GG-Teste -GroupScope Global -Path "OU=Homologacao,DC=lab,DC=local"
   New-ADUser -Name "Teste Bloqueio" -SamAccountName teste.bloqueio -Path "OU=Homologacao,DC=lab,DC=local" -AccountPassword (Read-Host -AsSecureString) -Enabled $true
   ```

5. Crie uma **segunda VM** (LAB-CLIENT, Windows 11 ou Server), coloque no domínio `lab.local`,
   instale PowerShell 7 e o RSAT. O produto roda nela, com um usuário **delegado** (não Domain Admin)
   para testar as permissões mínimas do guia.
6. Tire um **checkpoint** das duas VMs ("antes da homologação") para poder voltar ao estado limpo.

### 1.2 Tenant de teste do Microsoft 365
1. Inscreva-se no **Microsoft 365 Developer Program** (tenant de desenvolvedor) ou use um tenant de avaliação.
2. Crie um usuário com a função **User Administrator** para os testes.
3. Anote o **Tenant ID** e o domínio `*.onmicrosoft.com`.

---

## 2. Testes automáticos dentro da VM

Copie o repositório para LAB-CLIENT e rode:

```powershell
# pasta vazia e privada, exigida pelo teste de Configuração
New-Item -ItemType Directory D:\PSA-Workspace
icacls D:\PSA-Workspace /inheritance:r /grant:r "${env:USERNAME}:(OI)(CI)F" "SYSTEM:(OI)(CI)F"
pwsh -File .\Tests\Run-AllTests.ps1 -ConfigurationWorkspaceRoot D:\PSA-Workspace
```

Critério: **todas** as suítes PASS (nenhuma SKIPPED). Guarde `TestResults\test-summary.json` como evidência.

---

## 3. Testes manuais (instale pelo pacote: `Tools\Build-Release.ps1` → `Install.ps1`)

Marque cada linha e anote o resultado. "Auditoria" = conferir em *Relatórios → Ver registro de auditoria*.

| # | Menu | Passo | Resultado esperado | OK |
|---|---|---|---|---|
| 1 | Configurações | Definir LAB / LAB-DC01.lab.local / lab.local | Salvo; aparece no topo da tela | ☐ |
| 2 | Configurações | Trocar idioma para English e voltar | Todos os menus mudam de idioma | ☐ |
| 3 | Usuários | Consultar `teste.bloqueio` em Simulação | Dados fictícios, aviso de simulação | ☐ |
| 4 | Usuários | Consultar em Real **sem** digitar `CONSULTAR REAL` | Cancelado; nada consultado | ☐ |
| 5 | Usuários | Consultar em Real autorizado | Dados reais do AD | ☐ |
| 6 | Usuários | Bloquear a conta (5 senhas erradas) e **Desbloquear** pelo produto | Conta desbloqueada; auditoria `Real/Success` | ☐ |
| 7 | Usuários | Desativar, Ativar, Forçar troca de senha | Estado muda no AD; auditoria registra cada um | ☐ |
| 8 | Usuários | Responder **N** na confirmação | Nada muda; auditoria `Cancelled` | ☐ |
| 9 | Grupos | Adicionar e remover `teste.bloqueio` de `GG-Teste` (Real) | Membro entra e sai; auditoria | ☐ |
| 10 | Grupos | Repetir com usuário sem permissão *Write Members* | Erro claro; nada muda; auditoria `Failure` | ☐ |
| 11 | Contas | Gerar senha | Senha exibida; **não** aparece no arquivo de auditoria | ☐ |
| 12 | Contas | Criar usuário AD em simulação | Mostra o que seria criado; nada no AD | ☐ |
| 13 | Contas | Criar usuário AD real (config com RealOperations ligado, OU Homologacao) | Usuário criado na OU certa, UPN certo | ☐ |
| 14 | Contas | Criar o mesmo usuário de novo | Duplicidade detectada; nome alternativo ou bloqueio | ☐ |
| 15 | Contas | Criar usuário Entra ID real (após `Connect-MgGraph`) | Usuário criado no tenant de teste | ☐ |
| 16 | Contas | Entra ID com Tenant ID errado na configuração | Bloqueado por validação do tenant | ☐ |
| 17 | Computadores | Consultar LAB-CLIENT em Real autorizado | Dados do AD + inventário | ☐ |
| 18 | Relatórios | Inventário deste computador com exportação | JSON e CSV gerados; não sobrescreve arquivos | ☐ |
| 19 | Relatórios | Relatório consolidado com pasta de saída | Arquivos gerados na pasta informada | ☐ |
| 20 | Políticas | Listar / simular criação | Somente simulação; nenhuma GPO criada | ☐ |
| 21 | Geral | Usar o produto como usuário comum, sem RSAT | Mensagens claras; nada quebra | ☐ |
| 22 | Instalação | Atualizar (rodar Install.ps1 de novo) | Configurações preservadas | ☐ |
| 23 | Instalação | Desinstalar | Pasta e atalho removidos; auditoria mantida | ☐ |
| 24 | Assinatura | Instalar o pacote **assinado** numa máquina com política `AllSigned` | Executa sem aviso de assinatura | ☐ |

Critério de aprovação: 24/24. Qualquer falha → corrigir, rodar `Tests\Run-AllTests.ps1`, refazer o item.

---

## 4. Evidências para guardar
- `TestResults\test-summary.json` da VM.
- Arquivo de auditoria `audit-AAAA-MM.jsonl` da sessão de homologação.
- Este checklist preenchido, com data e versão.
