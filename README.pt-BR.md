<p align="center">
  <img src="brand/logo/assinatura-fundo-claro.svg" width="360" alt="TechInfoCare, da 2HBorges">
</p>

# TechInfoCare

**Da 2HBorges** · Ícone do programa: [`assets/TechInfoCare.svg`](assets/TechInfoCare.svg)

[![Licença GPLv3](https://img.shields.io/badge/licen%C3%A7a-GPL--3.0--only-blue)](LICENSE)
[![Windows 10 e 11](https://img.shields.io/badge/Windows-10%20%7C%2011-0078D4)](#requisitos)
[![Windows PowerShell 5.1](https://img.shields.io/badge/PowerShell-5.1-5391FE)](#requisitos)

[English](README.md) · **Português** · [Español](README.es.md)

O **TechInfoCare** é um programa gratuito e de código aberto da **2HBorges** para cuidar do Windows 10 e do 11 num lugar só. Ele limpa, repara, atualiza e avisa antes do problema, numa janela simples ou, para quem prefere, num menu no terminal. Pergunta antes do que tem peso, mostra o plano antes de executar e guarda como as coisas eram, para você poder voltar atrás.

> [!NOTE]
> **TechInfoCare 4 em desenvolvimento — ainda não lançado.** Não há download nem página do produto no ar por enquanto. O endereço do projeto é [github.com/PRobertoBorges/techinfocare](https://github.com/PRobertoBorges/techinfocare) (renomeação do repositório prevista no fechamento desta versão) e a marca 2HBorges fica em [2hborges.uk](https://2hborges.uk). O programa não se atualiza sozinho, não baixa catálogo e não aponta para o site do autor original.

A identidade visual é a logo **17B — Varredura Vital**, em marinho `#0B2B4B` e teal `#0E9C8C`.

## Por que o TechInfoCare

- **Tudo num lugar só:** limpeza, reparo do Windows, atualizações, rede, segurança, programas e ajustes, em quatro grupos: Cuidar, Consertar, Proteger e Configurar.
- **Plano aprovável:** o **Otimizar** mostra o plano item a item — o que cada etapa faz, o risco e se dá para desfazer — antes de executar. Você marca e desmarca; sem a sua aprovação, nada roda. Vale para os três níveis, inclusive a Rápida, que também cria ponto de restauração.
- **Auditoria e Modo Bancada, somente leitura:** em **Consertar > Diagnóstico**, a auditoria por faixa de risco (Crítico a OK) e a bancada — programas desatualizados só listados, prévia de limpeza só com totais — mostram o estado do PC sem alterar nada. Corrigir é um segundo passo, com plano aprovável item a item.
- **Relatório pronto para enviar:** o relatório e o pacote de suporte saem mascarados por padrão, sem nome do usuário e do PC, caminhos, IP/MAC, seriais e e-mails; senha e chave nunca entram.
- **Sem sustos:** o que apaga ou mexe fundo no sistema pergunta antes. Cada ajuste guarda o valor original.
- **Avisa antes do problema:** um ícone perto do relógio, opcional, avisa quando o disco enche ou dá sinais de falha, a proteção desliga ou falta manutenção.
- **Usa o próprio Windows:** Windows Update, Microsoft Defender, DISM, SFC, CHKDSK e winget, sem "aceleradores" de outra empresa.
- **Senha fora de texto puro:** o backup antes de formatar não grava senhas de Wi-Fi, e a chave de recuperação do BitLocker aparece só na tela, nunca em arquivo nem no log.
- **Seus dados ficam no PC:** sem conta e sem telemetria.

## Perfis: Casa, Técnico e Servidor

O mesmo programa se comporta conforme quem usa:

| Perfil | Para quem | Como se comporta |
|---|---|---|
| **Casa** | Uso doméstico | O fluxo guiado de sempre, com as perguntas em palavras simples. É o padrão. |
| **Técnico** | Quem cuida de PCs de outras pessoas | Toda mudança pede confirmação explícita na tela ou no console (o padrão é **Não**) e fica registrada. A aprovação do plano do Otimizar é essa confirmação. |
| **Servidor** | Windows Server | **Somente leitura.** Qualquer mudança é recusada pelo núcleo do programa antes de rodar — não é só botão escondido. Num Windows Server este perfil é forçado, sem monitor na bandeja, sem tarefa mensal, sem elevação automática e sem mostrar senha de Wi-Fi nem chave do BitLocker. |

A escolha fica nas preferências e pode ser indicada ao abrir: `-Profile Casa`, `-Profile Tecnico` ou `-Profile Servidor` (na janela e no console). Num Windows Server, a sessão é Servidor mesmo com outra escolha guardada.

## Abrir e instalar

Enquanto a versão 4 está em desenvolvimento, o caminho é uma cópia deste repositório (ou, quando houver pacote publicado, a pasta extraída dele):

1. Abra o **TechInfoCare.cmd** da pasta para usar sem instalar, ou o **TechInfoCare-Console.cmd** para o menu no terminal.
2. Para instalar, abra o **TechInfoCare-Setup.cmd** e aceite o pedido de Administrador do Windows. O TechInfoCare vai para `Program Files\TechInfoCare`, com o atalho **TechInfoCare.lnk** no Menu Iniciar e a entrada **TechInfoCare** em **Configurações > Aplicativos**.
3. No **Início**, a nota de saúde diz como o PC está, e dois botões cuidam do resto:
   - **Verificar o PC** confere o PC em 10 etapas e corrige num clique o que é seguro;
   - **Otimizar** tem três níveis — a rápida, em minutos; a recomendada, para todo mês; e a completa, que também repara o Windows e o disco (pode passar de uma hora). Nos três, você aprova o plano antes de qualquer etapa rodar.

**Vindo do WinForge original?** O TechInfoCare convive com ele: instalação, atalho, monitor, tarefa mensal e dados são separados. Os dados ficam em `%LOCALAPPDATA%\TechInfoCare`; na primeira abertura, o que houver em `%LOCALAPPDATA%\WinForge` é **copiado** para a pasta nova, sem apagar a antiga.

## O que ele faz

| Grupo | Páginas | Por exemplo |
|---|---|---|
| **Cuidar** | Manutenção, Limpeza, Desempenho | Limpeza rápida, análise do espaço, arquivos duplicados, o que abre com o Windows, manutenção agendada |
| **Consertar** | Reparo, Diagnóstico, Rede | Reparar o Windows (DISM e SFC), procurar erros no disco (CHKDSK), telas azuis com a causa provável, teste de memória, saúde dos discos, reparo da rede, a impressão travada |
| **Proteger** | Segurança, Atualizações | Estado da proteção, auditoria de segurança, chave de recuperação do BitLocker (só na tela), atualizações do Windows, drivers e programas |
| **Configurar** | Programas, Ajustes do Windows, Personalização | Instalar e desinstalar programas, backup antes de formatar (sem senhas), 53 ajustes do Windows com perfis prontos |

E também:

- **Monitor na bandeja** (opcional, perfis Casa e Técnico): avisa antes do problema, e o clique no aviso abre a ação certa. Ele abre com o Windows pela entrada `TechInfoCare Monitor`.
- **Manutenção agendada** (opcional): uma limpeza leve e um relatório todo mês, pela tarefa `\TechInfoCare\Manutencao-Mensal`.
- **Histórico de mudanças** (em Manutenção): o que o TechInfoCare mudou no PC, com o desfazer do que tem volta.
- **Três idiomas:** português, inglês e espanhol, seguindo o idioma do Windows (a escolha fica em **Sobre o TechInfoCare > Idioma**).

## Requisitos

- Windows 10 ou 11, com o Windows PowerShell 5.1 que já vem nele. Num Windows Server, o perfil Servidor é somente leitura.
- A permissão de Administrador para boa parte das ações de mudança. O TechInfoCare abre pedindo (exceto no perfil Servidor); sem ela, abre assim mesmo e pede de novo quando uma ação precisa.
- O Instalador de Aplicativo (winget) para instalar, atualizar e desinstalar programas. Ele vem com o Windows; se faltar, o TechInfoCare oferece repará-lo.
- Internet só para o que depende dela: as atualizações do Windows e dos programas, os testes de rede e o que você pedir.

## Segurança e privacidade

> [!IMPORTANT]
> Os scripts não são assinados digitalmente, e o Windows pode avisar ao abrir. Use só uma cópia obtida de fonte em que você confia e, quando houver um pacote publicado com SHA-256, confira o zip no PowerShell: o resultado deve ser igual ao publicado.
>
> ```powershell
> Get-FileHash .\TechInfoCare.zip -Algorithm SHA256
> ```

- **Nada do seu PC é enviado.** Não há atualizador automático nem download de catálogo: a lista de programas e as datas de suporte do Windows vêm embutidas. Ele só vai à internet nos testes de rede que você pede (velocidade, conectividade e IP público). O resto passa pelas ferramentas do Windows e dos programas: Windows Update, Microsoft Defender, winget, Microsoft Store e os atualizadores dos navegadores.
- **Nem tudo tem volta:** o que a limpeza apaga e os programas desinstalados não voltam pelo TechInfoCare. Por isso ele pergunta — e, no Otimizar, mostra o plano — antes.
- **Os dados do TechInfoCare** (logs, relatórios e históricos) ficam em `%LOCALAPPDATA%\TechInfoCare`. O backup antes de formatar não copia seus arquivos pessoais nem as redes Wi-Fi (as senhas não são gravadas). Um backup antigo, de outro programa, com a pasta `wifi` pode ter senhas em texto puro: proteja-o. A chave de recuperação do BitLocker aparece só na tela, nunca é salva em arquivo.

## Atualizar e desinstalar

- **Atualizar:** não há atualização automática. Com uma cópia da versão nova em mãos, extraia a pasta completa e abra o **TechInfoCare-Setup.cmd** dela: ele atualiza a instalação em `Program Files\TechInfoCare` guardando os arquivos anteriores para voltar ao que era se algo falhar. Se uma troca de arquivos parar no meio, o programa avisa e pede para rodar esse instalador de uma cópia completa — nada roda sozinho a partir da marca da troca.
- **Desinstalar:** por **Configurações > Aplicativos** (entrada **TechInfoCare**), ou abrindo o **TechInfoCare-Setup.cmd** da pasta instalada. Ele pergunta se apaga também os dados em `%LOCALAPPDATA%\TechInfoCare`. A instalação e os dados do WinForge original, se existirem, não são tocados. Os ajustes do Windows continuam como estão: para voltar ao que era, use antes **Ajustes do Windows > Desfazer ajustes do TechInfoCare**.

## Linha de comando

```powershell
.\TechInfoCare-Console.cmd                      # menu no terminal
.\TechInfoCare-Console.cmd -Action Check -Json  # verificação rápida, em JSON
.\TechInfoCare-Console.cmd -Action Report       # relatório HTML e texto
.\TechInfoCare-Console.cmd -Profile Tecnico     # Casa, Tecnico ou Servidor
.\TechInfoCare-Console.cmd -Language en         # pt, en ou es
```

A verificação rápida não pede Administrador e diz o resultado no código de saída: 0 tudo em dia, 1 pontos de atenção, 2 algo crítico, 3 não foi possível avaliar.

## Perguntas frequentes

<details>
<summary><strong>O TechInfoCare já foi lançado? Onde baixo?</strong></summary>

Ainda não. A versão 4 está em desenvolvimento, sem download publicado e sem página do produto no ar. O endereço do projeto é github.com/PRobertoBorges/techinfocare; quando houver lançamento, é lá que ele aparece.
</details>

<details>
<summary><strong>O TechInfoCare deixa o PC mais rápido?</strong></summary>

Ele tira o que pesa sem necessidade (temporários, o que abre com o Windows, programas pesando agora), repara o Windows e mantém tudo em dia. Não promete um número de velocidade: o ganho depende de como o PC estava.
</details>

<details>
<summary><strong>Ele substitui o antivírus?</strong></summary>

Não. A segurança do TechInfoCare usa o Microsoft Defender do próprio Windows: confere a proteção, atualiza as assinaturas e roda a verificação. Com outro antivírus instalado, as ações do Defender ficam de fora.
</details>

<details>
<summary><strong>Posso usar num servidor?</strong></summary>

Pode olhar, não mexer: num Windows Server o perfil Servidor é forçado e somente leitura. Diagnóstico, relatório e verificação rápida funcionam; qualquer mudança é recusada antes de rodar.
</details>

<details>
<summary><strong>Mudou algo que eu não queria. Como volto?</strong></summary>

Em **Manutenção > Histórico de mudanças**, cada mudança que tem volta tem o desfazer. Para os ajustes do Windows de uma vez, **Ajustes do Windows > Desfazer ajustes do TechInfoCare**. E o ponto de restauração do Otimizar volta o sistema pela Restauração do Sistema do Windows.
</details>

<details>
<summary><strong>Funciona sem internet?</strong></summary>

A limpeza, o diagnóstico, os ajustes e boa parte dos reparos, sim. As atualizações do Windows e dos programas e os testes de rede precisam de internet.
</details>

<details>
<summary><strong>Por que ele pede Administrador?</strong></summary>

Reparar o Windows, instalar atualizações e mudar ajustes do sistema exigem essa permissão. Se você recusar, o TechInfoCare abre assim mesmo, e as ações que precisam dela mostram o escudo e pedem de novo. No perfil Servidor ele não pede: é somente leitura.
</details>

## Ajuda

Tem uma dúvida ou achou um problema? Use as Discussions e as issues **deste repositório**. Para ajudar na análise de um problema, informe:

- A versão do TechInfoCare, o perfil usado (Casa, Técnico ou Servidor) e a versão e build do Windows.
- A interface usada: janela ou terminal.
- A função executada e os passos para reproduzir o problema.
- O resultado esperado e o que aconteceu.
- A mensagem de erro completa ou uma captura de tela.

**Sobre o TechInfoCare > Pacote de suporte** reúne os logs, a verificação rápida e o último relatório em um zip. Antes de compartilhar logs, relatórios ou o pacote, confira o conteúdo e remova informações pessoais.

**Achou uma falha de segurança?** Não abra uma issue pública: siga a [política de segurança](.github/SECURITY.md) deste repositório e use **Report a vulnerability**, que chega só ao mantenedor deste projeto.

## Para quem desenvolve

- [Documentação técnica](docs/documentacao-tecnica.md): como o programa é feito, onde fica cada coisa e como mudar o código. Quem chega agora começa por "Comece por aqui".
- [Índice da documentação](docs/README.md) e o [mapa de funcionalidades](docs/funcionalidades.md).
- Pontos de entrada: `TechInfoCare.cmd`, `TechInfoCare-Console.cmd` e `TechInfoCare-Setup.cmd` abrem `TechInfoCare.Gui.ps1`, `TechInfoCare.Console.ps1` e `TechInfoCare.Setup.ps1`; o monitor é o `TechInfoCare.Agent.ps1`.
- `modules/`: as funções; `gui/`: a janela; `lang/`: as traduções (gettext); `tools/`: assinatura, o zip da versão e traduções; `brand/`: a marca; `assets/TechInfoCare.svg`: o ícone.
- [O que mudou em cada versão](CHANGELOG.md), incluindo as alterações deste fork.

## Origem e licença

O TechInfoCare, da 2HBorges, é um fork do **WinForge** 6.0.1, de **Guilherme Henn** (© 2026), modificado conforme o [CHANGELOG](CHANGELOG.md). Não é a versão oficial do autor original, e o crédito a ele fica aqui, separado da marca do produto.

Licença: [GNU GPL, versão 3 somente (GPL-3.0-only)](LICENSE), a mesma do projeto original, com o arquivo [LICENSE](LICENSE) intacto.
