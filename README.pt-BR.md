<p align="center">
  <img src="assets/WinForge.svg" width="96" height="96" alt="Ícone do WinForge: uma bigorna branca com a face laranja">
</p>

# WinForge

[![Licença GPLv3](https://img.shields.io/badge/licen%C3%A7a-GPLv3-blue)](LICENSE)
[![Windows 10 e 11](https://img.shields.io/badge/Windows-10%20%7C%2011-0078D4)](#requisitos)
[![Windows PowerShell 5.1](https://img.shields.io/badge/PowerShell-5.1-5391FE)](#requisitos)

[English](README.md) · **Português** · [Español](README.es.md)

O WinForge é um programa gratuito e de código aberto para cuidar do Windows 10 e do 11 num lugar só. Ele limpa, repara, atualiza e avisa antes do problema, numa janela simples ou, para quem prefere, num menu no terminal. Pergunta antes do que tem peso e guarda como as coisas eram, para você poder voltar atrás.

> **TechInfoCare 4 em construção:** este repositório é um fork do WinForge 6.0.1 (© 2026 Guilherme Henn, GNU GPL v3), modificado conforme o [CHANGELOG](CHANGELOG.md). Não é a versão oficial do autor e ainda não tem download próprio: o programa não se atualiza sozinho, não baixa catálogo e não aponta para o site do autor. Para atualizar uma cópia instalada, abra o **WinForge-Setup.cmd** da pasta da versão nova.

<p align="center">
  <img src="docs/images/inicio.png" width="820" alt="A tela Início do WinForge, com a nota de saúde do PC e os botões Verificar o PC e Otimizar">
</p>

## Por que o WinForge

- **Tudo num lugar só:** limpeza, reparo do Windows, atualizações, rede, segurança, programas e ajustes, em quatro grupos: Cuidar, Consertar, Proteger e Configurar.
- **Sem sustos:** o que apaga ou mexe fundo no sistema pergunta antes. Cada ajuste guarda o valor original, e o **Otimizar** cria um ponto de restauração antes de atualizar ou reparar o Windows.
- **Avisa antes do problema:** um ícone perto do relógio, opcional, avisa quando o disco enche ou dá sinais de falha, a proteção desliga ou falta manutenção.
- **Usa o próprio Windows:** Windows Update, Microsoft Defender, DISM, SFC, CHKDSK e winget, sem "aceleradores" de outra empresa.
- **Seus dados ficam no PC:** sem conta e sem telemetria.

## Começar

1. Baixe o **WinForge.zip** e extraia a pasta inteira (botão direito > **Extrair tudo**).
2. Abra o **WinForge-Setup.cmd** e aceite o pedido de Administrador do Windows. O WinForge fica no Menu Iniciar e em **Configurações > Aplicativos**.
3. Abra o WinForge. No **Início**, a nota de saúde diz como o PC está, e dois botões cuidam do resto:
   - **Verificar o PC** confere o PC em 10 etapas e corrige num clique o que é seguro;
   - **Otimizar** tem três níveis: a otimização rápida, em minutos e sem perguntas; a recomendada, para todo mês; e a completa, que também repara o Windows e o disco (pode passar de uma hora). As perguntas vêm no começo, e depois ele segue sozinho.

Prefere sem instalar? Abra o **WinForge.cmd** direto da pasta extraída.

## O que ele faz

| Grupo | Páginas | Por exemplo |
|---|---|---|
| **Cuidar** | Manutenção, Limpeza, Desempenho | Limpeza rápida, análise do espaço, arquivos duplicados, o que abre com o Windows, manutenção agendada |
| **Consertar** | Reparo, Diagnóstico, Rede | Reparar o Windows (DISM e SFC), procurar erros no disco (CHKDSK), telas azuis com a causa provável, teste de memória, saúde dos discos, reparo da rede, a impressão travada |
| **Proteger** | Segurança, Atualizações | Estado da proteção, auditoria de segurança, chave de recuperação do BitLocker, atualizações do Windows, drivers e programas |
| **Configurar** | Programas, Ajustes do Windows, Personalização | Instalar e desinstalar programas, backup antes de formatar, 53 ajustes do Windows com perfis prontos |

E também:

- **Monitor na bandeja** (opcional): avisa antes do problema, e o clique no aviso abre a ação certa.
- **Histórico de mudanças** (em Manutenção): o que o WinForge mudou no PC, com o desfazer do que tem volta.
- **Três idiomas:** português, inglês e espanhol, seguindo o idioma do Windows (a escolha fica em **Sobre o WinForge > Idioma**).

## Requisitos

- Windows 10 ou 11, com o Windows PowerShell 5.1 que já vem nele.
- A permissão de Administrador para boa parte das ações. O WinForge abre pedindo; sem ela, abre assim mesmo e pede de novo quando uma ação precisa.
- O Instalador de Aplicativo (winget) para instalar, atualizar e desinstalar programas. Ele vem com o Windows; se faltar, o WinForge oferece repará-lo.
- Internet só para o que depende dela: as atualizações do Windows e dos programas, os testes de rede e o que você pedir.

## Segurança e privacidade

> [!IMPORTANT]
> Os scripts não são assinados digitalmente, e o Windows pode avisar ao abrir. Use só uma cópia obtida de fonte em que você confia e, se houver um SHA-256 publicado para ela, confira o zip no PowerShell: o resultado deve ser igual ao publicado.
>
> ```powershell
> Get-FileHash .\WinForge.zip -Algorithm SHA256
> ```

- **Nada do seu PC é enviado.** O programa não procura versão nova nem baixa catálogo: a lista de programas e as datas de suporte do Windows vêm embutidas. Ele só vai à internet nos testes de rede que você pede (velocidade, conectividade e IP público). O resto passa pelas ferramentas do Windows e dos programas: Windows Update, Microsoft Defender, winget, Microsoft Store e os atualizadores dos navegadores.
- **Nem tudo tem volta:** o que a limpeza apaga e os programas desinstalados não voltam pelo WinForge. Por isso ele pergunta antes.
- **Os dados do WinForge** (logs, relatórios e históricos) ficam em `%LOCALAPPDATA%\WinForge`. O backup antes de formatar não copia seus arquivos pessoais nem as redes Wi-Fi (as senhas não são gravadas). Backup antigo com a pasta `wifi` pode ter senhas em texto puro: proteja-o. A chave de recuperação do BitLocker aparece só na tela, nunca é salva em arquivo.

## Atualizar e desinstalar

- **Atualizar:** não há atualização automática. Baixe ou copie a versão nova, extraia a pasta completa e abra o **WinForge-Setup.cmd** dela: ele atualiza a instalação guardando os arquivos anteriores para voltar ao que era se algo falhar. Se uma troca de arquivos parar no meio, o programa avisa e pede para rodar esse instalador de uma cópia completa — nada roda sozinho a partir da marca da troca.
- **Desinstalar:** por **Configurações > Aplicativos**, ou abrindo o **WinForge-Setup.cmd** da pasta instalada. Ele pergunta se apaga também os dados em `%LOCALAPPDATA%\WinForge`. Os ajustes do Windows continuam como estão: para voltar ao que era, use antes **Ajustes do Windows > Desfazer ajustes do WinForge**.

## Linha de comando

```powershell
.\WinForge-Console.cmd                      # menu no terminal
.\WinForge-Console.cmd -Action Check -Json  # verificação rápida, em JSON
.\WinForge-Console.cmd -Action Report       # relatório HTML e texto
.\WinForge-Console.cmd -Language en         # pt, en ou es
```

A verificação rápida não pede Administrador e diz o resultado no código de saída: 0 tudo em dia, 1 pontos de atenção, 2 algo crítico, 3 não foi possível avaliar.

## Perguntas frequentes

<details>
<summary><strong>O WinForge deixa o PC mais rápido?</strong></summary>

Ele tira o que pesa sem necessidade (temporários, o que abre com o Windows, programas pesando agora), repara o Windows e mantém tudo em dia. Não promete um número de velocidade: o ganho depende de como o PC estava.
</details>

<details>
<summary><strong>Ele substitui o antivírus?</strong></summary>

Não. A segurança do WinForge usa o Microsoft Defender do próprio Windows: confere a proteção, atualiza as assinaturas e roda a verificação. Com outro antivírus instalado, as ações do Defender ficam de fora.
</details>

<details>
<summary><strong>Mudou algo que eu não queria. Como volto?</strong></summary>

Em **Manutenção > Histórico de mudanças**, cada mudança que tem volta tem o desfazer. Para os ajustes do Windows de uma vez, **Ajustes do Windows > Desfazer ajustes do WinForge**. E o ponto de restauração que o Otimizar cria (nos níveis recomendado e completo) volta o sistema pela Restauração do Sistema do Windows.
</details>

<details>
<summary><strong>Funciona sem internet?</strong></summary>

A limpeza, o diagnóstico, os ajustes e boa parte dos reparos, sim. As atualizações do Windows e dos programas e os testes de rede precisam de internet.
</details>

<details>
<summary><strong>Por que ele pede Administrador?</strong></summary>

Reparar o Windows, instalar atualizações e mudar ajustes do sistema exigem essa permissão. Se você recusar, o WinForge abre assim mesmo, e as ações que precisam dela mostram o escudo e pedem de novo.
</details>

## Ajuda

Tem uma dúvida ou achou um problema? Use as Discussions e as issues **deste repositório**. Para ajudar na análise de um problema, informe:

- A versão do WinForge e a versão e build do Windows.
- A interface usada: janela ou terminal.
- A função executada e os passos para reproduzir o problema.
- O resultado esperado e o que aconteceu.
- A mensagem de erro completa ou uma captura de tela.

**Sobre o WinForge > Pacote de suporte** reúne os logs, a verificação rápida e o último relatório em um zip. Antes de compartilhar logs, relatórios ou o pacote, confira o conteúdo e remova informações pessoais.

**Achou uma falha de segurança?** Não abra uma issue pública: siga a [política de segurança](.github/SECURITY.md) deste repositório e use **Report a vulnerability**, que chega só ao mantenedor deste fork.

## Para quem desenvolve

- [Documentação técnica](docs/documentacao-tecnica.md): como o programa é feito, onde fica cada coisa e como mudar o código. Quem chega agora começa por "Comece por aqui".
- [Índice da documentação](docs/README.md): o mapa de funcionalidades e a documentação técnica.
- `modules/`: as funções; `gui/`: a janela; `lang/`: as traduções (gettext); `tools/`: assinatura, o zip da versão, traduções e o Brand Kit; `brand/`: a marca.
- [O que mudou em cada versão](CHANGELOG.md), incluindo as alterações deste fork em relação ao WinForge 6.0.1.

## Licença

[GNU GPL, versão 3 somente](LICENSE) · © 2026 Guilherme Henn, autor do WinForge original. Este fork mantém a mesma licença; as alterações estão marcadas no [CHANGELOG](CHANGELOG.md).
