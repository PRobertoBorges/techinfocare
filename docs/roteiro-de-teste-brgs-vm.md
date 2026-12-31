# Roteiro de teste — PC real (BRGS) e VM Windows limpa

Passo a passo para provar o TechInfoCare 4 em Windows de verdade antes de qualquer cliente. Em português simples, um passo de cada vez. Nada aqui apaga, otimiza ou instala programa sem você aprovar na tela.

**Regras do teste**

- **VM Windows limpa antes de cliente.** O PC real (BRGS) prova o uso de casa; a VM limpa prova a instalação do zero. Servidor, só em VM ou laboratório — nunca em servidor de verdade neste teste.
- Anote o que falhar com a mensagem exata da tela. Falha anotada vale mais que teste "passado" de memória.
- O WinForge que já está instalado **não** é mexido: o TechInfoCare convive com ele (pasta, dados e atalhos separados).

## 1. Baixar a cópia de teste

No PC de teste, abra o PowerShell e rode, um comando de cada vez:

```powershell
cd $env:USERPROFILE\Downloads
git clone --branch techinfocare-4 https://github.com/PRobertoBorges/techinfocare.git techinfocare-teste
cd techinfocare-teste
git log --oneline -1
```

Esperado: o clone termina sem erro e o último comando mostra o commit mais recente da branch `techinfocare-4`. Sem Git no PC? Baixe o ZIP da branch pela página do repositório no GitHub (botão **Code > Download ZIP** na branch `techinfocare-4`) e extraia a pasta inteira — nunca rode de dentro do ZIP.

## 2. Conferir o pacote e o hash

Na pasta do clone:

```powershell
.\tools\New-TechInfoCarePackage.ps1
Get-FileHash .\dist\TechInfoCare-4.0.0-dev.zip -Algorithm SHA256
Get-Content .\dist\SHA256SUMS.txt
```

Esperado: o hash calculado é igual ao que está no `SHA256SUMS.txt` ao lado do ZIP. Se não bater, pare: baixe de novo e não abra o pacote. O pacote é reproduzível — mesmos arquivos, mesmo hash, em qualquer PC.

## 3. Abrir a janela (perfil Casa)

```powershell
.\TechInfoCare.cmd
```

Confira, sem clicar em nada que altere o PC:

- A janela abre com a marca **TechInfoCare, da 2HBorges** e a logo do radar com pulso; nada de bigorna nem nome WinForge visível fora do Sobre (crédito ao autor original).
- O Início mostra a nota de saúde e os cartões do estado do PC.
- Monitor na bandeja e manutenção mensal **não** ligam sozinhos: no Sobre, os dois aparecem desligados numa cópia nova.

## 4. Auditoria somente leitura

Na janela: **Consertar > Diagnóstico > Auditoria por faixa de risco**.

Esperado: achados de Crítico a OK, com evidência curta e recomendação em português simples, resumo por faixa no topo. Nada é corrigido e nenhuma pergunta de alteração aparece.

## 5. Modo Bancada

Na janela: **Consertar > Diagnóstico > Modo Bancada**.

Esperado: auditoria resumida, programas desatualizados **só listados**, prévia de limpeza **só com totais** (sem listar arquivo pessoal), espaço livre e o que abre com o Windows. Abra o plano de ação, **desmarque tudo** e feche sem aprovar: nada pode ter rodado. Rode a bancada de novo e confira a comparação antes/depois.

## 6. Relatório mascarado

Gere o relatório pela janela (ou pelo console) e abra o arquivo gerado.

Esperado: sem nome do usuário e do PC, sem caminhos de pastas, sem IP/MAC/nome do Wi-Fi, sem seriais e sem e-mails. A seção "Auditoria por faixa de risco" está no relatório. Senha e chave não aparecem em hipótese nenhuma.

## 7. Plano do Otimizar, sem executar

Na janela, abra o **Otimizar** no nível Rápida e depois no Completa.

Esperado: o plano item a item aparece **antes** de qualquer execução, com o que cada etapa faz, o risco e se dá para desfazer; ponto de restauração entra no plano. Feche/cancele sem aprovar: nada roda. (Executar de verdade é decisão separada, fora deste roteiro.)

## 8. Perfil Técnico

Feche a janela e abra pelo console:

```powershell
.\TechInfoCare.cmd -Profile Tecnico
```

Esperado: a auditoria e a bancada vêm completas; qualquer ação de mudança pede confirmação explícita com **Não** como padrão e fica registrada. Aperte Enter numa confirmação: Enter **não** confirma.

## 9. Assinatura com o certificado próprio (só no PC do certificado)

Primeiro a simulação, que não altera nada:

```powershell
Get-ChildItem Cert:\CurrentUser\My -CodeSigningCert
.\tools\Sign-TechInfoCare.ps1 -WhatIf
```

Esperado: o certificado aparece na lista e a simulação lista os scripts que seriam assinados. Depois, a assinatura de verdade e o pacote assinado:

```powershell
.\tools\Sign-TechInfoCare.ps1
.\tools\New-TechInfoCarePackage.ps1
.\TechInfoCare.cmd -RequireSigned
```

Esperado: a assinatura confere arquivo a arquivo, só o certificado público (`.cer`) é exportado, e a janela abre com `-RequireSigned`. Numa cópia **sem** assinatura, `-RequireSigned` tem de recusar com mensagem clara, sem abrir nada. Detalhe e limites (SmartScreen não some com certificado próprio) em [Confiança, assinatura e integridade](confianca-e-assinatura.md).

## 10. Instalar, conviver e desinstalar

```powershell
.\TechInfoCare-Setup.cmd
```

- Na primeira instalação, monitor e manutenção mensal vêm **desmarcados**: deixe desmarcados.
- Confira o atalho, a entrada **TechInfoCare** em Configurações > Aplicativos e a pasta `Program Files\TechInfoCare`.
- O WinForge instalado continua abrindo normalmente, com os dados dele intactos.
- Desinstale por Configurações > Aplicativos: ele pergunta dos dados em `%LOCALAPPDATA%\TechInfoCare` e mantém por padrão. O WinForge não é tocado.

## 11. VM Windows limpa (antes de cliente)

Numa VM Windows 10/11 recém-instalada, sem nada do TechInfoCare nem do WinForge:

1. Repita os passos 1 a 8 e o 10.
2. Confira o que o SmartScreen mostra ao abrir o pacote baixado e anote a tela exata.
3. Se for testar servidor, use uma VM Windows Server: o perfil Servidor é forçado, somente leitura, sem monitor, sem tarefa mensal e sem elevação automática. Qualquer tentativa de mudança tem de ser recusada pelo núcleo, com mensagem clara.

## O que anotar no fim

- Versão e commit testados (`git log --oneline -1`), Windows e build, perfil usado.
- Cada passo: passou, falhou (mensagem exata) ou não testado — sem chutar.
- Hash do ZIP conferido no passo 2 e, se assinou, o resultado do `-RequireSigned` nos dois sentidos (assinado abre, não assinado recusa).
