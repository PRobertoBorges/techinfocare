<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="brand/logo/assinatura-fundo-escuro.svg">
    <source media="(prefers-color-scheme: light)" srcset="brand/logo/assinatura-fundo-claro.svg">
    <img src="brand/logo/assinatura-fundo-claro.svg" width="420" alt="TechInfoCare, da 2HBorges">
  </picture>
</p>

<p align="center">
  <img src="https://img.shields.io/badge/vers%C3%A3o-4.0.0-0E9C8C" alt="Versão 4.0.0">
  <a href="LICENSE"><img src="https://img.shields.io/badge/licen%C3%A7a-GPL--3.0--only-0B2B4B" alt="Licença GPLv3"></a>
  <a href="#requisitos"><img src="https://img.shields.io/badge/Windows-10%20%7C%2011-0078D4" alt="Windows 10 e 11"></a>
  <a href="#requisitos"><img src="https://img.shields.io/badge/PowerShell-5.1-5391FE" alt="Windows PowerShell 5.1"></a>
  <a href="#para-quem-desenvolve"><img src="https://img.shields.io/badge/testes-273%2F273-0E9C8C" alt="Testes 273 de 273"></a>
  <img src="https://img.shields.io/badge/idioma-pt--BR-0B2B4B" alt="Português do Brasil">
</p>

<p align="center"><strong>Português</strong> · <a href="README.en.md">English</a> · <a href="README.es.md">Español</a></p>

# TechInfoCare

O **TechInfoCare**, da **2HBorges**, cuida do Windows 10 e do 11 num lugar só: limpa, repara, audita e avisa antes do problema. Mostra o plano antes de executar, pergunta antes do que tem peso e guarda como as coisas eram para você poder voltar atrás.

> [!NOTE]
> **Versão 4.0.0.** Download na [release v4.0.0](https://github.com/PRobertoBorges/techinfocare/releases/tag/v4.0.0): `TechInfoCare-4.0.0-Setup.exe`, `TechInfoCare-4.0.0.zip` e `SHA256SUMS.txt` para conferir o hash antes de abrir. O projeto vive em [github.com/PRobertoBorges/techinfocare](https://github.com/PRobertoBorges/techinfocare) e a marca 2HBorges em [2hborges.uk](https://2hborges.uk). Nada se atualiza sozinho e nenhum catálogo é baixado: a atualização do próprio TechInfoCare só consulta o GitHub quando você clica, com hash conferido antes de trocar qualquer arquivo.

## Em números

| | |
|---|---|
| **123 itens** em 12 páginas | 104 funções próprias e 19 atalhos para ferramentas do Windows |
| **53 ajustes** do Windows | Em 10 grupos, cada um guardando o valor original para desfazer |
| **3 perfis** | Casa, Técnico e Servidor (somente leitura, forçado no Windows Server) |
| **3 idiomas** | Português, inglês e espanhol, seguindo o idioma do Windows |
| **273 testes** automatizados | Suíte Pester completa verde a cada lote |
| **Custo zero** | Sem conta, sem telemetria, sem serviço pago |

## O que ele faz

| Área | O que tem |
|---|---|
| **Cuidar** — Manutenção, Limpeza, Desempenho | Verificar o PC em 10 etapas, Otimizar com plano aprovável item a item nos três níveis, limpeza com prévia, espaço e duplicados, o que abre com o Windows, manutenção agendada opcional |
| **Consertar** — Reparo, Diagnóstico, Rede | DISM e SFC, CHKDSK, telas azuis com causa provável, memória, saúde e velocidade dos discos, reparo de rede, velocidade da internet com latência e jitter |
| **Diagnóstico de verdade** | Auditoria por faixa de risco (Crítico a OK) e auditoria pro: exclusões do Defender, portas abertas, regras de entrada do firewall, Entra ID/domínio, BitLocker, certificados com alerta de vencimento, autoruns com assinatura conferida, inicialização lenta com quem atrasou |
| **Office e nuvem** | Auditoria do Office (versão, canal com nome, ativação sem ler chave), erros recentes, cache, reparo oficial rápido/completo, análise e correção de OST/PST, complementos do Outlook, estado do OneDrive e cache do Teams |
| **Modo Bancada** | Uma tela somente leitura com auditoria resumida, programas desatualizados só listados, prévia de limpeza só com totais e plano aprovável; snapshot mascarado para comparar antes e depois |
| **Relatório e laudo** | Relatório e laudo em PDF com a marca, mascarados por padrão e prontos para enviar; inventário exportável em JSON e CSV para GLPI ou planilha |
| **Proteger** — Segurança, Atualizações | Estado da proteção, chave do BitLocker só na tela, atualizações do Windows, drivers e programas com escolha item a item |
| **Configurar** — Programas, Ajustes, Personalização | Instalar e desinstalar pelo winget, backup antes de formatar sem senhas, 53 ajustes com desfazer |

## Perfis: Casa, Técnico e Servidor

| Perfil | Para quem | Como se comporta |
|---|---|---|
| **Casa** | Uso doméstico | Fluxo guiado, perguntas em palavras simples. É o padrão. |
| **Técnico** | Quem cuida de PCs de outras pessoas | Toda mudança pede confirmação explícita (padrão **Não**) e fica registrada. |
| **Servidor** | Windows Server | **Somente leitura, forçado.** Qualquer mudança é recusada pelo núcleo antes de rodar, sem monitor, sem tarefa mensal e sem elevação automática. |

A escolha fica nas preferências ou na abertura: `-Profile Casa`, `-Profile Tecnico` ou `-Profile Servidor`, na janela e no console.

## Privacidade

- **Relatório mascarado por padrão:** sem nome de usuário e do PC, caminhos, IP/MAC, seriais e e-mails. Incluir algo é escolha por categoria, registrada sem os valores. No perfil Servidor, sempre mascarado.
- **Segredo nunca entra:** senha de Wi-Fi não vai para backup nem relatório, e a chave de recuperação do BitLocker aparece só na tela, nunca em arquivo ou log.
- **Nada é enviado:** sem conta e sem telemetria. Internet só no que você pede: atualizações, testes de rede e a consulta de versão ao clicar.

## Abrir e instalar em 3 passos

Baixe o instalador ou o ZIP da [release v4.0.0](https://github.com/PRobertoBorges/techinfocare/releases/tag/v4.0.0), confira o SHA-256 e siga os passos. A partir de uma cópia deste repositório também funciona:

1. **Abrir sem instalar:** `TechInfoCare.cmd` para a janela ou `TechInfoCare-Console.cmd` para o menu no terminal.
2. **Instalar:** `TechInfoCare-Setup.cmd`, aceite o pedido de Administrador, escolha a pasta (padrão `Program Files\TechInfoCare`) e o que nasce ligado: atalho sim, monitor e manutenção mensal desmarcados, você decide.
3. **Usar:** no **Início**, a nota de saúde mostra como o PC está; **Verificar o PC** confere e corrige o seguro, **Otimizar** mostra o plano antes de qualquer etapa rodar. Atualizar depois é rodar o instalador da cópia nova, ou **Sobre > Atualizar o TechInfoCare**. Desinstalar é por **Configurações > Aplicativos**.

Vindo do WinForge original? Os dois convivem: instalação, atalho, monitor, tarefa e dados separados, com os dados antigos copiados sem apagar a pasta original.

## Requisitos

- Windows 10 ou 11 com o Windows PowerShell 5.1 que já vem nele. No Windows Server, perfil Servidor somente leitura.
- Administrador para boa parte das mudanças. Sem ele o programa abre assim mesmo e pede de novo quando uma ação precisa; no Servidor, nunca pede.
- winget (Instalador de Aplicativo) para programas; se faltar, o TechInfoCare oferece repará-lo.
- Internet só para o que depende dela.

> [!IMPORTANT]
> Confira o SHA-256 do download antes de abrir e compare com o `SHA256SUMS.txt` da release: `Get-FileHash .\TechInfoCare-4.0.0.zip -Algorithm SHA256`. Assinatura com certificado próprio não elimina o aviso do SmartScreen em máquinas de terceiros até haver reputação; use só cópia de fonte em que você confia.

## Linha de comando

```powershell
.\TechInfoCare-Console.cmd                      # menu no terminal
.\TechInfoCare-Console.cmd -Action Check -Json  # verificação rápida em JSON
.\TechInfoCare-Console.cmd -Action Report       # relatório HTML e texto
.\TechInfoCare-Console.cmd -Profile Tecnico     # Casa, Tecnico ou Servidor
.\TechInfoCare-Console.cmd -Language en         # pt, en ou es
```

A verificação rápida não pede Administrador e responde no código de saída: 0 em dia, 1 atenção, 2 crítico, 3 não foi possível avaliar.

## Estrutura do projeto

```
TechInfoCare.cmd / -Console.cmd / -Setup.cmd   pontos de entrada
TechInfoCare.Gui.ps1                           a janela (WPF)
TechInfoCare.Console.ps1                       o menu no terminal
TechInfoCare.Setup.ps1                         instalador e desinstalador
TechInfoCare.Agent.ps1                         monitor na bandeja (opcional)
modules/                                       as funções, por área
gui/                                           a janela, por partes
lang/                                          traduções (gettext): pt, en, es
brand/                                         marca 17B, cores e usos
assets/                                        ícone do programa
tools/                                         pacote reproduzível, assinatura, traduções
tests/                                         suíte Pester
docs/                                          documentação técnica e funcionalidades
```

## Para quem desenvolve

- Comece pela [documentação técnica](docs/documentacao-tecnica.md) e pelo [mapa de funcionalidades](docs/funcionalidades.md); o índice está em [docs/README.md](docs/README.md).
- Testes: `Invoke-Pester -Path .\tests` no Windows PowerShell 5.1 ou PowerShell 7. A suíte atual tem **273 testes** e roda sem tocar na máquina real.
- Mudança nova entra com teste, tradução em inglês e espanhol sem texto vazio e linha no [CHANGELOG](CHANGELOG.md).
- Achou um problema? Issues e Discussions deste repositório, com versão, perfil, build do Windows e passos para reproduzir. Falha de segurança não vai para issue pública: siga a [política de segurança](.github/SECURITY.md).

## Origem e licença

O TechInfoCare, da 2HBorges, é um fork do **WinForge** 6.0.1, de **Guilherme Henn** (© 2026), modificado conforme o [CHANGELOG](CHANGELOG.md). Não é a versão oficial do autor original; o crédito a ele fica aqui, separado da marca do produto.

Licença: [GNU GPL, versão 3 somente (GPL-3.0-only)](LICENSE), a mesma do projeto original, com o arquivo [LICENSE](LICENSE) intacto. A identidade visual é a logo **17B, Varredura Vital**, em marinho `#0B2B4B` e teal `#0E9C8C`.
