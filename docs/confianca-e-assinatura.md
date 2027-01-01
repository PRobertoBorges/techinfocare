# Confiança, assinatura e integridade

Como o TechInfoCare abre, o que a assinatura digital resolve (e o que não resolve), como conferir um pacote baixado e
como assinar uma versão no PC do certificado. Vale para a versão **4.0.0**; nada aqui promete
lançamento nem download no ar.

## Como o TechInfoCare abre

Toda abertura — os três arquivos `.cmd`, o atalho, a reabertura como Administrador, o monitor na bandeja, a tarefa
agendada e o instalador — decide a política de execução do PowerShell do mesmo jeito, num lugar só
(`Get-WinForgeLaunchPolicy`, em `modules/Core.psm1`; os `.cmd` fazem a mesma conta antes de os módulos carregarem):

- **Cópia assinada** (assinatura Authenticode válida no script de entrada): o processo abre com
  `-ExecutionPolicy AllSigned`, **sem Bypass e sem desbloquear arquivo nenhum**. O Windows confere a assinatura de
  cada script — entrada, módulos e partes da janela — antes de rodar.
- **Cópia sem assinatura**: o processo abre com `-ExecutionPolicy Bypass`, mas **só naquele processo e só para o
  script do próprio TechInfoCare**. Sem assinatura isso é inevitável: a política padrão do Windows barraria o
  próprio programa, e não existe política intermediária que rode script local não assinado sem afrouxar a máquina
  inteira. O Bypass de processo não grava nada na máquina e morre com ele. Nada aqui desbloqueia pasta inteira: o
  único desbloqueio que restou é por arquivo instalado, e só depois de o manifesto conferir inteiro (abaixo).
- **Política da empresa (GPO)** vale mais que a do processo: `Restricted`, ou `AllSigned` com cópia sem assinatura
  válida, barra a abertura com mensagem clara nos três idiomas, em vez do erro cru do PowerShell.

Atalho, entrada do monitor, tarefa agendada e a linha de desinstalação gravam a política do momento em que são
criados. Depois de trocar uma cópia não assinada por uma assinada (ou o contrário), recrie o atalho e religue o
monitor e a tarefa para eles gravarem a política nova; a instalação pelo `TechInfoCare-Setup.cmd` já regrava o
atalho e a desinstalação.

A janela e o monitor abrem sem console visível porque são programas de janela/bandeja — um console piscando atrás
deles só confundiria. O atalho da janela **não** usa janela oculta nos argumentos: ele já nasce minimizado no `.lnk`
e o console nem chega a aparecer. O menu de texto (`TechInfoCare-Console.cmd`) roda no console visível, como sempre.

## `-RequireSigned`: só a cópia assinada

Quem só quer rodar a cópia assinada abre com `-RequireSigned` (janela, console, instalador e monitor aceitam), ou
define `TECHINFOCARE_REQUIRE_SIGNED=1` no ambiente — é a configuração para atalho, tarefa e monitor, que herdam o
ambiente:

```
TechInfoCare.cmd -RequireSigned
TechInfoCare-Console.cmd -RequireSigned
TechInfoCare-Setup.cmd -RequireSigned
```

Sem assinatura válida, o TechInfoCare recusa com mensagem clara, registra a recusa em `logs\confianca.log` (na pasta
de dados) e não roda ação nenhuma. Sem o parâmetro, a cópia não assinada continua funcionando para uso próprio, com
**um aviso único por versão** (marcador na pasta de dados, sem repetir a cada abertura). No perfil **Servidor** o
aviso não grava marcador: fica no console e no log, sem janela modal num servidor.

## Integridade do pacote: `MANIFEST.sha256`

O pacote de distribuição leva um `MANIFEST.sha256` com o SHA-256 de cada arquivo do produto, gerado no
empacotamento sobre os arquivos como eles vão no ZIP — depois da assinatura, para cobrir os scripts já assinados.

- **Na instalação**, a cópia nova é conferida inteira **antes de copiar qualquer arquivo**. Arquivo alterado ou
  faltando: nada é instalado, com a mensagem dizendo qual arquivo. Só com o manifesto conferido é que os arquivos
  instalados são desbloqueados um a um (a marca de "baixado da internet" sai só do que foi conferido).
- **Na abertura**, são conferidos os arquivos críticos — lançadores, entradas, módulos e a janela (poucos MB; o hash
  leva fração de segundo). Alterado ou faltando: não roda, com mensagem clara e registro em `logs\confianca.log`.
- **Sem manifesto** (clone de desenvolvimento, ou cópia antiga): a abertura e a instalação seguem, com aviso no log.
  Travar o desenvolvimento não protegeria ninguém — e o `-RequireSigned` continua valendo sem manifesto.
- Quem está mexendo nos arquivos de uma cópia instalada pode pular só a conferência do manifesto com
  `TECHINFOCARE_SKIP_INTEGRITY=1`. Fica registrado no log e **não** pula o `-RequireSigned`.

Honestidade sobre o manifesto: ele **não é uma assinatura**. Quem altera um arquivo pode refazer o manifesto junto.
Ele pega download cortado, extração pela metade, cópia misturada e alteração distraída. A prova de origem é a
assinatura; por isso o hash do próprio manifesto vai no `SHA256SUMS.txt` de dentro do ZIP e no `SHA256SUMS.txt`
externo, ao lado do ZIP, para conferência sem abrir o produto:

```powershell
Get-FileHash .\TechInfoCare-4.0.0.zip -Algorithm SHA256
Get-FileHash .\MANIFEST.sha256 -Algorithm SHA256
```

Os dois valores têm de bater com os do `SHA256SUMS.txt` publicado junto do download. Se não baterem, não abra o
pacote: baixe de novo da fonte oficial.

## O que a assinatura própria resolve — e o que não resolve

O TechInfoCare é assinado com certificado de assinatura de código próprio, sem custo de autoridade comercial. Isso
tem alcance exato, sem promessa maior:

**Resolve, nas máquinas onde o certificado público está instalado como confiável:**

- Rodar com `AllSigned` sem Bypass, inclusive onde a política da máquina é `AllSigned` — é o modo em que a versão
  antiga já rodava nas máquinas do dono.
- Integridade e origem dos scripts: arquivo alterado depois de assinado perde a assinatura válida, e o
  `-RequireSigned` recusa a cópia.
- GPO de execução de scripts que exige assinatura: a cópia assinada passa; a não assinada continua barrada, como
  deve ser.

**Não resolve, e ninguém deve prometer que resolve:**

- **SmartScreen e reputação em terceiros.** O aviso do SmartScreen em download novo depende da reputação do
  certificado e do arquivo junto à Microsoft. Um certificado próprio, sem histórico de downloads, **não** faz o
  aviso sumir na máquina de outra pessoa. Quem baixa pode ver "O Windows protegeu o seu PC" e precisa decidir por
  conta própria — por isso o hash publicado importa: ele é a conferência que não depende de reputação.
- **Confiança automática em máquina alheia.** Sem o certificado instalado como confiável, a assinatura aparece como
  de editor desconhecido/não confiável. Instalar o `.cer` como confiável é decisão de quem administra aquela
  máquina, nunca um passo escondido do instalador — o TechInfoCare não instala certificado nenhum sozinho.
- **Antivírus.** Assinatura ajuda alguns produtos a reconhecer o editor, mas não garante ausência de alerta, ainda
  mais num programa de manutenção que mexe em registro e serviços.

## Assinar uma versão (no PC do certificado)

A chave privada fica só no PC do certificado e nunca entra no repositório, no pacote ou em script. O passo a passo
abaixo roda nesse PC, no clone do repositório, em PowerShell comum (sem Administrador). Cada comando pode ser colado
como está, de dentro da pasta do clone.

1. Confira que o certificado está na conta:

   ```powershell
   Get-ChildItem Cert:\CurrentUser\My -CodeSigningCert | Select-Object Subject, Thumbprint, NotAfter
   ```

   Tem de aparecer o certificado de assinatura de código, com data de vencimento no futuro. Se não aparecer, pare:
   este PC (ou esta conta) não é o do certificado.

2. (Opcional) Veja o que seria assinado, sem assinar nada:

   ```powershell
   .\tools\Sign-TechInfoCare.ps1 -WhatIf
   ```

3. Assine. O script lista os certificados, pede a escolha pelo número (se houver mais de um) e a confirmação com
   `S`, assina os scripts do produto (raiz, `modules` e `gui`) com SHA-256 e carimbo de tempo do servidor público
   gratuito `timestamp.digicert.com`, confere cada um de volta (`Get-AuthenticodeSignature`: passa `Valid` com carimbo, ou
   `UnknownError`/`UntrustedRoot` quando o assinante é exatamente o certificado usado e há carimbo — raiz
   própria ainda não confiável nesta máquina; confiar nela é decisão de quem instala, com o `.cer` da release) e exporta **só o certificado público** para `TechInfoCare.cer` na raiz:

   ```powershell
   .\tools\Sign-TechInfoCare.ps1
   ```

   Se o certificado pedir PIN ou senha, quem pede é o Windows, na tela dele — nenhuma senha entra no script nem no
   terminal. Se qualquer arquivo falhar, o script lista as falhas e encerra com erro: não monte o pacote dessa
   pasta até todos conferirem.

4. Monte o pacote. O empacotamento gera o `MANIFEST.sha256` sobre os scripts já assinados, o `SHA256SUMS.txt` de
   dentro do ZIP (com o hash do manifesto) e, ao lado do ZIP em `dist\`, o manifesto e o `SHA256SUMS.txt` externo
   com o hash do ZIP:

   ```powershell
   .\tools\New-TechInfoCarePackage.ps1
   ```

   O pacote é reproduzível: mesmos arquivos de entrada, mesmo ZIP, mesmo SHA-256. O ZIP leva só o produto (sem
   `.git`, `tools`, `tests` e `docs`); o fonte completo sob GPL vai nos próprios scripts, com a `LICENSE`, e o
   repositório inteiro fica no endereço dos READMEs.

5. Confira um script assinado e o hash do ZIP antes de publicar qualquer coisa:

   ```powershell
   Get-AuthenticodeSignature .\TechInfoCare.Gui.ps1 | Select-Object Status, SignerCertificate, TimeStamperCertificate
   Get-FileHash .\dist\TechInfoCare-4.0.0.zip -Algorithm SHA256
   ```

   `Status` `Valid` é o sinal de confiança nesta máquina; com raiz própria ainda não instalada como confiável,
   `UnknownError`/`UntrustedRoot` com o assinante esperado e carimbo indica assinatura válida sem confiança local. O hash do ZIP tem de bater
   com o do `dist\SHA256SUMS.txt`.

## Instalar o certificado público numa máquina sua

Para uma máquina sua rodar a cópia assinada com `AllSigned` sem perguntas, o certificado público
(`TechInfoCare.cer`, que vai no pacote) precisa estar confiável nela. Isto é manual, decisão de quem administra a
máquina — o TechInfoCare não faz isso sozinho. Num PowerShell como Administrador, na pasta extraída do pacote:

```powershell
Import-Certificate -FilePath .\TechInfoCare.cer -CertStoreLocation Cert:\LocalMachine\TrustedPublisher
Import-Certificate -FilePath .\TechInfoCare.cer -CertStoreLocation Cert:\LocalMachine\Root
```

A segunda linha (autoridade raiz) só é necessária quando o certificado é autoassinado; com certificado de uma
autoridade já confiável no Windows, basta a primeira. Depois disso, confira com
`Get-AuthenticodeSignature .\TechInfoCare.Gui.ps1`: `Status` `Valid` é o sinal de que a máquina confia. Para exigir
esse modo sempre, abra com `-RequireSigned` ou defina `TECHINFOCARE_REQUIRE_SIGNED=1`.
