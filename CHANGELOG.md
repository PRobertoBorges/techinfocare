# Changelog

O que mudou em cada versão do TechInfoCare (antes, WinForge). O detalhe de cada build está no [histórico de builds](docs/historico-de-builds.md).

## 4.0.0 - 2026-12-31

Primeira versão pública do TechInfoCare 4, da 2HBorges. Versão final aplicada (lote 31): a tela mostra 4.0.0 sem "em desenvolvimento", o pacote é `TechInfoCare-4.0.0.zip`, os READMEs apontam para a release v4.0.0 com instalador `.exe`, ZIP e `SHA256SUMS.txt`, e os selos registram a suíte de 273/273 testes. Os lotes abaixo compõem esta versão.

- Assinatura com raiz própria (lote 32): a conferência pós-assinatura aceita `UnknownError`/`UntrustedRoot` só quando o assinante é exatamente o certificado usado e há carimbo de tempo — assinatura criptograficamente válida de certificado autoassinado ainda não confiável na máquina que assina. Qualquer outro status, outro assinante ou falta de carimbo continua barrando. Confiar na raiz segue decisão de quem instala, com o `TechInfoCare.cer` acompanhando a release. O empacotamento também não cai mais fora de repositório git (stderr do git no PowerShell 5.1 virava erro fatal com `ErrorActionPreference Stop`).

- Inicialização lenta que não cai no fim (lote 30): no teste real do BRGS a tela mostrou média, tendência e as 10 inicializações e então falhou com "Caracteres inválidos no caminho" ao cruzar quem atrasou com os programas de inicialização — comando real vem com aspas, argumentos e `%VAR%`, e a extração do nome lançava nesses casos. A normalização agora é manual e nunca lança: tira caracteres de controle, desembrulha aspas, expande variável, corta no fim do executável descartando argumentos e aceita caminho sem unidade ou relativo. Item sem nome aproveitável é ignorado e registrado por contagem em `logs\inicializacao.log`; se o cruzamento falhar por outro motivo, a tela mantém os tempos já lidos e avisa, em vez de concluir com falha.
- Laudo em PDF que sai de verdade (lote 29): no teste real do BRGS o Edge terminou sem gerar o PDF e só o HTML foi salvo. A chamada headless foi refeita (`--headless=new`, GPU desligada, sem primeira execução nem checagem de navegador padrão, perfil temporário próprio, `--print-to-pdf` com caminho absoluto entre aspas e URL `file:///` escapada), o processo é aguardado e o PDF só é aceito com código de saída 0 e arquivo maior que zero e estável, com espera curta para a gravação fechar. Se um navegador falhar, tenta o próximo na ordem Microsoft Edge, Google Chrome e Brave, só nos caminhos padrão de instalação e sem baixar nada; cada falha fica em `logs\laudo.log` e no detalhe da tela com o código de saída. Sem nenhum navegador compatível, o HTML de impressão continua sendo entregue com a orientação de Imprimir > Salvar como PDF.
- Preparo de lançamento (lote 28), sem publicar: instalador .exe único montado no Windows com o csc.exe do .NET Framework (stub C# embute o ZIP, confere o SHA-256 antes de extrair para pasta temporária própria, chama o Setup e apaga o temporário; nada baixa da internet), assinatura cobrindo o .exe (`Sign-TechInfoCare.ps1 -ExePath`), notas da release v4.0.0 rascunhadas em docs/release-v4.0.0.md e troca de versão 4.0.0 dev para 4.0.0 preparada e não aplicada. Versão segue em desenvolvimento até assinatura e testes fecharem.
- README que renderiza no GitHub (lote 27): selos viram `<img>` HTML dentro do bloco centralizado (markdown dentro de HTML aparecia cru na página), logo com `<picture>` claro/escuro conforme o tema, links de idioma como link de verdade e contagem de testes atualizada para 256/256 nos três READMEs.
- Velocidade com fluxos paralelos (lote 26): download e upload medem com 6 conexões ao mesmo tempo (uma só não saturava o link: no BRGS o download sequencial mediu 13 Mbps com upload de 29–50), blocos de até 25 MB por requisição, cota por fluxo somando o mesmo teto de cerca de 150 MB, primeiro segundo de aquecimento fora da conta, número ao vivo somando os fluxos e medição parcial honesta quando um fluxo falha. Erro de tarefa assíncrona não se perde mais como nulo.
- Página do GitHub em pt-BR (lote 25): README principal passa a ser em português, rico e com a marca 17B, selos de versão dev/licença/Windows/testes 249/249, números reais (123 itens, 53 ajustes, 3 perfis), recursos por área incluindo Office, auditoria pro, laudo, inventário, autoruns e velocidade, privacidade e instalação em 3 passos; inglês vira README.en.md e espanhol é atualizado no mesmo nível, com links de idioma no topo dos três; README.pt-BR.md vira ponteiro curto para o README.md. Sem promessa de release ou assinatura que ainda não existe.
- Ajustes do teste real no BRGS (lote 24): velocidade baixa em blocos de até 25 MB (o endpoint recusa 100 MB num pedido só, 403 conferido), bloco recusado cai pela metade, User-Agent próprio e latência/jitter no resultado mesmo parcial; leituras rodam em paralelo entre si (mutação espera, faixa mostra as ações, resultado da leitura em segundo plano abre pelo Ver); plural preguiçoso "(s)/(ões)" varrido do produto com singular/plural de verdade; Sobre ganha cartão Instalar o TechInfoCare com botão (instalado mostra pasta e onde desinstalar), navegação 122 para 123 itens; auditoria pro lê filtros de firewall numa chamada só cruzada por InstanceID, sem duas chamadas por regra.
- Ajustes do teste real no BRGS (lote 23): instalador corrigido (parâmetro duplicado quebrava a instalação; argumentos montados num lugar só, janela e console), monitor e manutenção nascem desmarcados, pasta de instalação escolhível na primeira instalação (campo editável + Procurar, padrão Arquivos de Programas), texto "itens pedem sua atenção" com singular/plural certos, canal do Office pelo GUID com nome amigável (5440fd1f é Beta), veredito do Office sem "ponto(s)" e ativação honesta: evidência de assinatura Microsoft 365 conta como ativado e, sem confirmar, diz "não foi possível confirmar" em vez de afirmar não ativado. Cartão de resumo do resultado cresce com o conteúdo até limite proporcional à janela antes de rolar.
- Velocidade do disco (lote 22): Diagnóstico > Hardware > Velocidade do disco mede leitura/escrita sequencial e aleatória 4K (IOPS e latência) gravando arquivo temporário de 1 GB em pasta própria, apagado sempre, com confirmação padrão Não e espaço conferido antes; veredito por faixas largas NVMe/SSD/HDD. Mutação: perfil Servidor recusa. Navegação: 121 para 122 itens.
- Autoruns auditáveis (lote 21), somente leitura: Diagnóstico > O que abre sozinho (autoruns) lista Run/RunOnce (usuário, máquina e 32 bits), pasta de inicialização, tarefas não-Microsoft, serviços automáticos de terceiros e Winlogon fora do padrão, com assinatura Authenticode conferida sem executar nada e destaque de risco (sem assinatura em pasta gravável, arquivo sumido, comando codificado). Nada é desativado ali. Achado na auditoria completa com evidência só em contagens. Navegação: 120 para 121 itens.
- Lote 20: atualização do próprio TechInfoCare — item no Sobre que consulta a release oficial no GitHub só ao clicar (nada automático), compara a versão, mostra as notas e só instala com confirmação padrão Não, hash SHA-256 conferido contra o SHA256SUMS da release, manifesto interno íntegro e cópia de segurança da pasta atual. Sem release publicada, diz isso claramente; sem hash publicado, recusa instalar. Servidor recusa.
- Inventário exportável (lote 19): item novo em Diagnóstico exporta a máquina em JSON estruturado (formato TechInfoCare.Inventory v1, com data e perfil) e CSVs por tabela — hardware, discos, rede, programas instalados, Office, certificados só em contagem por faixa de vencimento e auditoria em resumo por faixa — numa pasta com data, prontos para importar no GLPI ou abrir em planilha. Mesma privacidade do lote 9: mascarado por padrão com escolha por categoria, Servidor sempre mascarado e segredo nunca entra (mascaramento valor a valor, sem quebrar o JSON). Navegação: 118 para 119 itens.
- Laudo em PDF (lote 18): item novo em Diagnóstico gera laudo profissional com marca TechInfoCare da 2HBorges (logo 17B, marinho/teal), data, perfil, resumo por faixa de risco, achados do mais grave ao OK com evidência e recomendação, seções de Office e inicialização e crédito GPL no rodapé. Mesma privacidade do lote 9 (mascarado por padrão, Servidor sempre mascarado, segredo nunca entra). PDF pelo Microsoft Edge já presente no Windows, sem baixar nada; sem Edge, entrega o HTML de impressão e diz como salvar em PDF pelo navegador. SHA-256 mostrado na tela e em arquivo .sha256 ao lado. Navegação: 117 para 118 itens.
- Inicialização lenta (lote 17), somente leitura: tempo das últimas inicializações pelo registro de desempenho do Windows (evento 100), média, tendência e veredito por tipo de disco (SSD/NVMe/HDD), quem atrasou (eventos 101–110) agrupado e cruzado com os programas de inicialização, apontando Desempenho > Gerenciar inicialização sem desativar nada aqui. Achado novo na auditoria completa: média acima de 120 s é médio, acima de 240 s é alto. Navegação: 116 para 117 itens.
- OneDrive, Teams e complementos do Outlook (lote 16): estado do OneDrive somente leitura (contas com e-mail mascarado, pasta, arquivos sob demanda, contagem de erros recentes no log sem mostrar conteúdo), limpeza de cache do Teams novo e clássico com plano e confirmação e Teams fechado, complementos do Outlook com estado de carregamento e os desativados pelo Outlook, e reativar complemento com confirmação registrando o estado anterior no log. Navegação: 112 para 116 itens.
- Auditoria pro (lote 15), somente leitura: tela de certificados digitais do usuário e da máquina com alerta de vencimento (vencido crítico, 30 dias alto, 90 dias médio; chave nunca exportada) e tela Auditoria pro com exclusões do Defender (ampla é alto), portas abertas escutando com destaque de risco, regras de entrada do firewall de terceiros (Any/Any é alto), vínculo com Entra ID/domínio e BitLocker do disco do sistema com protetores (sem mostrar a chave). Achados novos na auditoria por faixa de risco e no relatório. Navegação: 110 para 112 itens.
- Módulo Office (lote 14): grupo Office em Diagnóstico com auditoria do pacote (versão, plataforma, canal, ativação sem ler chave), erros recentes de 14 dias agrupados, limpeza de cache com plano e confirmação, reparo rápido/completo pelo OfficeClickToRun oficial, análise de OST/PST com alerta de tamanho e correção (recriar OST renomeando; SCANPST no PST com backup antes). Navegação: 104 para 110 itens.
- Ajustes do teste no BRGS (lote 13): auditoria e Modo Bancada não despejam mais os objetos crus nos detalhes técnicos; teste de velocidade no padrão do speed.cloudflare.com — latência com 10 amostras e jitter, download de até 100 MB e upload de até 50 MB com número ao vivo na barra de progresso (o teste usa até cerca de 150 MB, avisado antes da confirmação).
- Correção do teste no BRGS (31/12/2026): referências a tipos nativos `[WinForge.*]` viraram `[TechInfoCare.*]`, o namespace em que são compilados; sem isso qualquer ação na janela falhava com "Não é possível localizar o tipo [WinForge.GuiText]". Teste de regressão novo.
### Base do fork — TechInfoCare 4

Alterações deste fork em relação ao WinForge 6.0.1 (© 2026 Guilherme Henn), na Fase 2, lotes 1 a 9, na Fase 3, lotes 10 e 11, e no fechamento da Fase 4, lote 12. O programa continua sob a GNU GPL, versão 3 somente, com o crédito ao autor original.

### Fechamento e preparo de release (lote 12, Fase 4)

- **Documentação conferida:** os três READMEs ganharam a auditoria por faixa de risco, o Modo Bancada e o relatório mascarado; o índice da documentação perdeu o aviso velho da renomeação do repositório (já feita) e ganhou o roteiro de teste.
- **Roteiro de teste novo** (`docs/roteiro-de-teste-brgs-vm.md`): passo a passo em português simples para testar no PC real e em VM Windows limpa — baixar a branch, conferir o hash do pacote, abrir nos perfis Casa e Técnico, auditoria, bancada, relatório mascarado, plano do Otimizar sem executar, assinatura com o certificado próprio, `-RequireSigned`, instalar e desinstalar, e a convivência com o WinForge instalado. Servidor só em VM ou laboratório.
- **Nada de funcionalidade nova:** lote de fechamento — versão, changelog, pacote reproduzível conferido e checklist do que falta decidir para lançar.

### Modo Bancada (lote 11, Fase 3)

- **Novo item em Diagnóstico > Modo Bancada:** o diferencial do TechInfoCare v3.1.0 na base nova — uma tela só, somente leitura por padrão, com a auditoria resumida por faixa de risco, os programas desatualizados pelo winget **só listados** (nada é instalado nem atualizado; a consulta pode atualizar o cache do catálogo da fonte e aceita o acordo da fonte, e a tela avisa), a prévia de limpeza **só com totais** (temporários do usuário e do Windows, cache do Windows Update e Lixeira, sem listar arquivo pessoal nem apagar nada), o espaço livre e o que abre com o Windows.
- **Plano de ação aprovável:** dos achados sai um plano item a item. Executar é um segundo passo, com pergunta de **Não** como padrão e aprovação item a item (item de risco Alto ou Crítico nasce desmarcado); cada item aprovado abre o fluxo que já existe — verificação de vírus, limpeza rápida, recursos opcionais, atualizar programas, inicialização — com a confirmação e a trava daquele fluxo. Achado sem fluxo seguro a partir da bancada (firewall, contas, compartilhamentos) vira item manual, só com a recomendação. Sem aprovar, nada roda; o aprovado e o resultado ficam em `logs\plano.log`.
- **Comparação antes/depois:** cada bancada guarda um snapshot local **mascarado** — só contagens, faixas e números, sem nome de usuário, de máquina, de programa ou caminho — e a próxima mostra o que melhorou e o que piorou. Arquivo de snapshot fora do formato é recusado.
- **Por perfil:** **Técnico** é o perfil natural da bancada (auditoria completa, nomes da inicialização na tela, registro de contagens em `logs\bancada.log`); **Casa** vê a auditoria resumida e a inicialização só em contagem; **Servidor** é somente leitura, sem plano executável e sem gravar snapshot. A coleta é classificada como leitura no gate de perfil.

### Auditoria somente leitura por faixa de risco (lote 10, Fase 3)

- **Novo item em Diagnóstico > Auditoria por faixa de risco:** os diferenciais do TechInfoCare v3.x na base nova — auditoria de sistema, discos e saúde SMART, serviços importantes, erros recentes, Defender e firewall, Windows Update, contas administradoras, pastas compartilhadas, itens antigos (SMB 1.0, PowerShell 2.0, Telnet), acesso remoto e Office (versão, canal, ativação e atualizações, sem ler chave nenhuma).
- **Cada achado numa faixa** — Crítico, Alto, Médio, Baixo ou OK — com a evidência curta e a recomendação em português simples, do mais grave ao OK, com o resumo por faixa no topo. **Nada é corrigido pela auditoria:** corrigir continua passando pelos fluxos com plano aprovável e confirmação.
- **Somente leitura de verdade:** o módulo novo não contém comando que altere a máquina, e o item é classificado como leitura no gate de perfil — roda no **Servidor** (auditoria completa), no **Técnico** (completa, com registro de contagens em `logs\auditoria.log`) e no **Casa** (resumida: sistema, discos, proteção, atualizações e Office).
- **No relatório:** a seção "Auditoria por faixa de risco" entra logo depois dos pontos de atenção, no HTML e no texto, com o mascaramento do lote 9 sobre a seção inteira. Nomes de contas e de compartilhamentos não entram na evidência, só contagens.

### Privacidade do relatório e do pacote de suporte (lote 9)

- **Mascarado por padrão, pronto para enviar:** relatório (HTML e texto) e pacote de suporte saem sem nome do usuário e do PC, caminhos de pastas, IP/MAC/nome do Wi-Fi, números de série e e-mails. Incluir qualquer um deles é escolha explícita, categoria a categoria, tudo desmarcado; a escolha fica registrada em `logs\privacidade.log` (só os nomes das categorias, nunca os valores). Cancelar a escolha não gera arquivo nenhum.
- **Senha e chave nunca entram:** senha, token, chave de recuperação do BitLocker e senha de Wi-Fi são mascarados sempre, sem categoria que os libere — nem no relatório local completo.
- **Relatório local completo continua possível:** marcando todas as categorias (com confirmação de **Não** como padrão) ou com `-CompleteReport` no console, o relatório traz os dados da máquina, com o aviso claro no próprio arquivo de que é completo e pede conferência antes de enviar.
- **Pacote de suporte revisável antes de gerar:** a tela lista cada arquivo que entraria, com tamanho e total, antes do zip; log grande entra só pelo fim (últimos 512 KB). Tudo é copiado já mascarado pela escolha — logs, último relatório, históricos e preferências não vão mais crus. Nada sai da máquina sozinho: o zip fica na pasta Downloads, sem upload nem e-mail automático.
- **Por perfil:** no **Servidor**, relatório e pacote saem sempre mascarados, sem escolha de incluir; no **Técnico**, a escolha é registrada; no **Casa**, o padrão ao compartilhar é mascarado.

### Catálogos por perfil (lote 8)

- **Classe única no núcleo:** cada recurso do Windows, ajuste e programa do catálogo é classificado num lugar só — normal, aviso reforçado ou só do perfil Técnico — e a mesma classe vale na tela, no menu de texto, no pedido de outra abertura (IPC) e na chamada direta da função. Esconder o item não é a trava: quem recusa é o núcleo, antes de rodar, com mensagem clara e registro em `logs\perfil.log`.
- **Casa sem item antigo, inseguro ou de servidor:** ligar SMB 1.0, PowerShell 2.0 ou Cliente Telnet não é oferecido nem executa no perfil Casa, mesmo chamado direto; recurso fora do catálogo fechado (um servidor web, por exemplo) também é recusado. Desligar continua permitido em Casa e Técnico, porque é o caminho seguro. No **Técnico**, esses itens aparecem com o aviso do risco e só ligam com confirmação registrada, com **Não** como padrão. No **Servidor**, continua tudo somente leitura.
- **Energia, hibernação, GPU e estabilidade com aviso reforçado:** plano Alto desempenho, economia PCI Express, tela/suspensão em Nunca, hibernação, Inicialização Rápida, agendamento de GPU, Sensor de Armazenamento, Hyper-V/WSL/virtualização e .NET 3.5 dizem o risco em português simples, perguntam com **Não** como padrão e vêm **desmarcados** nas listas e planos, em qualquer perfil. A chave do ajuste não pula mais a pergunta nesses itens.
- **Preset e importação viram plano aprovável:** os perfis prontos (Essencial, Trabalho, Jogos, Privacidade, Notebook) e o arquivo JSON importado mostram o plano item a item — o que faz, o risco e como desfazer — com itens desmarcáveis. Importar nunca aplica direto; sem aprovar o plano, nada roda. Item desconhecido ou fora do plano é recusado com o motivo, nunca aplicado em silêncio, e o resultado de cada item (aplicado, desmarcado, recusado, falho) fica em `logs\plano.log` e no Histórico de mudanças.
- **Arquivo importado é dado, não instrução:** formato e versão exatos, tamanho máximo, lista de ajustes só com textos no formato de ajuste e no máximo 200 itens, campos de exibição curtos e sem caracteres de controle. JSON malformado ou fora do formato é recusado com mensagem clara, e nada é importado.
- **Programas essenciais por perfil:** no Casa, o catálogo não oferece ferramentas de programador, servidor ou administrador (Git, Java, Node.js, PowerShell 7, Python, Visual Studio Code, PowerToys e Everything); a tela diz quantas ficaram de fora. No Técnico, elas aparecem com o aviso reforçado. Instalar pela lista do catálogo confere a classe no núcleo antes do winget; a busca explícita pelo nome continua sendo escolha nomeada da pessoa.

### Confirmações e padrões seguros (lote 7)

- **Pergunta única de alto impacto:** ação destrutiva, irreversível ou de alto impacto confirma antes, com **Não** como padrão (Enter/Esc não confirmam), dizendo o que acontece e se dá para desfazer; a resposta fica em `logs\confirmacoes.log` com perfil e origem. Dentro de plano aprovado item a item não pergunta de novo; fora de plano, modo embutido e IPC não pulam a pergunta.
- **"Acelerar agora" pergunta** antes de apagar temporários. **Desfazer** no histórico ganha segunda confirmação. **Relógio** (`Set-Date`) e **instalação de drivers** deixam de ter Sim como padrão; apagar pasta residual de gravação também.
- **IP público só com confirmação:** a consulta externa não roda sozinha ao abrir as informações de rede.
- **Winget sem lista legível:** "atualizar tudo" sem itemização só com confirmação própria (padrão Não) ou plano aprovado; recusado, nada roda.
- **Ajuste pela chave:** a pergunta de confirmação traz o resumo do efeito e padrão Não; o clique na chave continua sendo a confirmação dos ajustes leves e conhecidos.

### Desligado o autor original

- **Sem atualizador automático:** saiu a checagem de versão nova (tela, monitor de bandeja e menu), o download e a instalação com um clique e os modos `-Update`/`-StageUpdate` do instalador. Atualizar é abrir o `TechInfoCare-Setup.cmd` da pasta da versão nova, que atualiza a instalação guardando os arquivos anteriores.
- **Catálogo só embutido:** a lista de programas e as datas de suporte do Windows vêm dentro do programa. Nada de `catalog.json` baixado, e uma cópia guardada por versão anterior é ignorada.
- **Sem site nem atalhos do autor:** saíram o link para o site, o atalho "Site do autor original" e os links gravados na instalação (`URLInfoAbout`/`HelpLink`/`URLUpdateInfo`, apagados de instalações anteriores). Os READMEs e a política de segurança apontam para este repositório.
- **Troca de arquivos interrompida não roda nada sozinha:** se a marca `TechInfoCare.troca.json` ficar na pasta, o programa avisa (instalação em andamento ou interrompida) e pede para rodar o `TechInfoCare-Setup.cmd` de uma cópia completa, em vez de executar um instalador a partir da marca.

### Senha fora de arquivo em texto puro

- **Backup sem Wi-Fi:** o backup antes de formatar não exporta mais as redes Wi-Fi, que gravavam as senhas em texto puro (`key=clear`). A restauração continua aceitando a pasta `wifi` de um backup antigo, com a opção desmarcada e o aviso de que os arquivos podem ter as senhas.
- **BitLocker só na tela:** a chave de recuperação não é mais salva em arquivo `.txt`. Ela aparece só na tela, para anotar fora do PC, e não vai para o log.
- **Restaurar pede um Sim explícito:** a confirmação final da restauração de backup agora vem com **Não** como padrão.

### Removido

- **Módulo `RegistryCleaner`:** a limpeza de registro já não existia como função; o desfazer das limpezas que versões anteriores fizeram foi preservado dentro do módulo do histórico (`Journal`), com as mesmas conferências de pasta e de chaves.

### Perfis Casa, Técnico e Servidor (lote 2)

- **Trava de perfil no núcleo:** cada ação é classificada como leitura ou mutação numa tabela única. No perfil **Servidor** (forçado num Windows Server), mutação é recusada antes de rodar — no despacho da janela, no menu de texto, no pedido de outra abertura (IPC), nas ações aninhadas e nos mutadores genéricos — com mensagem clara e registro em `logs\perfil.log`. Esconder botão não é a trava: as telas filtram pela mesma classificação, mas quem recusa é o núcleo.
- **Perfil Técnico:** mutação só com confirmação explícita na tela/console (padrão Não), registrada; o modo embutido (`-Embedded`) não pula a confirmação.
- **Escolha do perfil:** `-Profile Casa|Tecnico|Servidor` na janela e no console, guardada nas preferências; sem escolha, Casa, como sempre. Num Windows Server a sessão é Servidor mesmo com outra escolha guardada.
- **Servidor sem persistência nem elevação automática:** monitor na bandeja e tarefa mensal desligados/recusados, sem pedido de Administrador ao abrir; leitura que faltar é reportada como parcial. Senha de Wi-Fi e chave do BitLocker não saem neste perfil; o Histórico de mudanças é só para leitura.

### Plano aprovável do Otimizar (lote 3)

- **Plano item a item antes de executar:** os três níveis do Otimizar mostram o plano na tela (janela e console), com o que cada etapa vai fazer, o risco e se dá para desfazer. Tudo vem marcado; desmarcar tira a etapa da execução. Sem aprovação, nada roda. A **Rápida** também tem plano (resumido) e **ponto de restauração**, como os outros níveis.
- **Sem ponto, nunca em silêncio:** se o ponto de restauração for desmarcado no plano ou a criação falhar, o Otimizar avisa e pergunta antes de seguir, com Cancelar como padrão. O mesmo vale na instalação de **drivers**, que antes seguia sem ponto.
- **Modo embutido só dentro de plano aprovado:** as etapas internas (`-Embedded` — reparo, limpeza, Windows Update, rede, segurança, navegadores, Store, ajustes e afins) só rodam sem a pergunta própria dentro do plano aprovado (ou da seleção/confirmação equivalente de um fluxo pai). Fora de plano, a confirmação própria continua valendo; `-Embedded` sozinho não pula pergunta.
- **Resultado registrado:** o plano aprovado (marcados e desmarcados) e o resultado (executados, pulados e falhos) ficam em `logs\plano.log` e no Histórico de mudanças, com o caminho do desfazer quando a etapa permite. No perfil **Técnico**, a aprovação do plano é a confirmação registrada; no **Servidor**, o plano nem abre.

### Rebrand TechInfoCare, da 2HBorges (lote 4)

- **Marca nova:** o produto passa a se chamar **TechInfoCare**, da **2HBorges**, com a logo **17B Varredura Vital** (radar marinho com pulso teal) na janela, no instalador, nos atalhos, na bandeja e no relatório. O crédito ao WinForge, de Guilherme Henn, continua visível no Sobre, no README e na licença GPL v3.
- **Identidade própria no sistema:** pasta de dados `TechInfoCare`, monitor `TechInfoCare Monitor`, tarefa `\TechInfoCare\Manutencao-Mensal`, entrada de desinstalação e AppId próprios, instalação em `Program Files\TechInfoCare` e lançadores `TechInfoCare.cmd`, `TechInfoCare-Console.cmd` e `TechInfoCare-Setup.cmd`. Nada colide com um WinForge original instalado no mesmo PC.
- **Migração sem apagar nada:** com a pasta nova vazia, os dados do WinForge original são **copiados** para a pasta do TechInfoCare (com marcador da cópia); a pasta antiga fica intacta. Monitor e tarefa antigos não são removidos nem desativados — o Sobre avisa que eles existem e que os dois coexistem.
- **Versão:** TechInfoCare **4.0.0 em desenvolvimento**, sem lançamento fingido. Os nomes internos das funções continuam com o prefixo técnico antigo para sincronizar com o upstream; nada visível ao usuário usa a marca antiga fora de crédito, histórico e migração.

### Lançamento e confiança (lote 5)

- **Assinatura de primeira classe:** com assinatura digital válida, o TechInfoCare abre com `AllSigned`, sem Bypass e sem desbloquear arquivo nenhum — nos lançadores, no atalho, na reabertura como Administrador, no monitor, na tarefa agendada e no instalador, tudo pela mesma decisão num lugar só. Sem assinatura, o Bypass fica só naquele processo e só para o script do próprio programa, porque sem ela a política padrão do Windows barraria o próprio TechInfoCare. Nada mais desbloqueia a pasta inteira ao abrir.
- **`-RequireSigned`:** quem só quer a cópia assinada abre com `-RequireSigned` (ou `TECHINFOCARE_REQUIRE_SIGNED=1`); sem assinatura válida, ele recusa com mensagem clara e registro em `logs\confianca.log`, sem rodar ação nenhuma. A cópia não assinada continua funcionando para uso próprio, com um aviso único por versão (no perfil Servidor, só no console e no log).
- **Integridade do pacote:** o pacote leva `MANIFEST.sha256` com o SHA-256 de cada arquivo. A instalação confere a cópia nova inteira antes de copiar qualquer arquivo — alterado ou faltando, nada é instalado — e só então desbloqueia os arquivos instalados, um a um. Na abertura, os arquivos críticos (lançadores, módulos e janela) são conferidos contra o manifesto. Sem manifesto (clone de desenvolvimento), segue com aviso no log. O hash do manifesto vai no `SHA256SUMS.txt` para conferência externa.
- **Pacote reproduzível e assinatura pronta:** `tools\New-TechInfoCarePackage.ps1` gera o ZIP de distribuição (versão 4.0.0 marcada como em desenvolvimento), o manifesto e os `SHA256SUMS`, sempre com o mesmo hash para os mesmos arquivos. `tools\Sign-TechInfoCare.ps1` assina os scripts do produto no PC do certificado (SHA-256, carimbo de tempo público gratuito, conferência pós-assinatura) e exporta só o certificado público. O que a assinatura resolve e o que não resolve — SmartScreen e reputação em terceiros não somem com certificado próprio — está em `docs/confianca-e-assinatura.md`, sem promessa maior.
- **Atalho sem janela oculta desnecessária:** o atalho da janela já nasce minimizado e não usa mais `-WindowStyle Hidden` nos argumentos; janela oculta fica onde não há console para mostrar (reabertura elevada, monitor e tarefa).

### Persistência só com opt-in (lote 6)

- **Monitor e tarefa nascem desligados:** instalação nova não cria a entrada que abre o monitor com o Windows nem a tarefa mensal. O instalador oferece os dois em caixas **desmarcadas**, dizendo o que roda, quando e como desligar; no console, as perguntas vêm com Não como padrão. Quem já tinha ligado continua como estava numa atualização — e quem desligou não é religado por atualização, reparo ou reinstalação sem escolha nova.
- **Sem caminho silencioso:** saiu o `-Choose On`, que ligava o monitor sem tela a partir do cartão do Início; o cartão abre a tela do monitor, que explica e pergunta. Ligar exige escolha explícita registrada em `logs\persistencia.log` (tela, instalador ou comando da própria pessoa); sem ela, o núcleo recusa. No perfil **Técnico**, ligar pede confirmação registrada; no **Servidor**, continua recusado, e a tarefa mensal não roda manutenção sozinha no Técnico nem no Servidor.
- **Estado visível e reversível:** o Sobre mostra monitor e manutenção agendada ligados ou desligados (com dia e hora, quando ligados). Desligar remove a entrada do Windows e a tarefa de verdade, com registro; desinstalar limpa os dois e pergunta sobre os dados, mantendo-os por padrão.
- **Executor genérico restrito:** as ferramentas de reparo só rodam o catálogo conhecido (DISM, SFC, otimização de disco e busca de dispositivos, com os argumentos exatos do programa) e a execução sem Administrador só roda o winget para instalar, atualizar ou desinstalar por ID — sem manifesto local e sem comando arbitrário vindo de IPC ou arquivo. Fora da lista, recusa registrada antes de rodar.

## 6.0.1 — 26/12/2026

A 6.0.1 faz menos trabalho ao abrir, não deixa a janela parada à espera do Windows, termina cada ação com um resultado mais curto, fecha uma brecha de segurança e deixa o monitor e a atualização mais confiáveis.

- **Menos trabalho ao abrir:** há uma compilação a menos antes de a janela aparecer, e os textos em inglês e em espanhol são lidos mais rápido.
- **Sem paradas depois de abrir:** Ajustes do Windows, a busca, Sobre o WinForge e os atalhos usam o que o Início já leu do Windows; antes, cada um perguntava de novo, com a janela parada até a resposta.
- **A Proteção do Sistema com prazo:** ligá-la para criar um ponto de restauração não espera mais sem fim por um Windows travado.
- **O resultado diz cada coisa uma vez:** o que explicava a pergunta ("leva de 10 a 30 minutos") sai quando a ação termina, o resumo não repete a faixa do resultado, e o estado de antes ("Aberto agora: Não") sai quando a ação o mudou. Os detalhes técnicos continuam com tudo.
- **O relógio espera por você:** o tempo de uma ação não conta enquanto ela espera a sua resposta, e a duração aparece com a unidade ("1min 05s").
- **O texto grande do Windows chega aos ícones:** os ícones, as chaves e as caixas de marcar crescem com ele, na janela e no instalador.
- **Mais itens à vista:** em Desinstalar programas, o nome e a versão ficam numa linha só; e, numa janela baixa, a barra lateral mostra mais páginas.
- **O relatório começa pelo que importa:** os pontos graves e de atenção em cores, a segurança antes dos eventos e a lista dos ajustes no fim, em duas colunas.
- **O menu de texto em colunas:** as descrições alinhadas também no console de 80 colunas, e os valores longos com recuo.
- **Palavras do dia a dia:** "serviço de impressão" no lugar de "Spooler", e as pastas pessoais com o nome que o Explorador mostra (Imagens, e não Pictures).
- **Os avisos do monitor mais curtos,** cada um com o próprio título.
- **Mais seguro como Administrador:** o WinForge só carrega os módulos do Windows das pastas que só um Administrador muda. Antes, um programa comum podia deixar um módulo falso na pasta Documentos, e o WinForge o carregaria. Isso também faz o WinForge abrir direito a partir do PowerShell 7.
- **A atualização termina sozinha depois de uma queda de energia:** se o PC desligar no meio da troca dos arquivos, o WinForge a termina na próxima vez que você o abrir.
- **As chaves num PC de empresa:** quando uma política decide uma opção (o ID de publicidade, as notificações, o Sensor de Armazenamento e outras sete), a chave mostra o que vale de verdade, fica desligada e diz por quê; antes, ela mudava um valor que o Windows ignora.
- **O agendamento de GPU só com um driver que o aceita,** como nas Configurações do Windows.
- **A Proteção de Administrador do Windows 11:** com ela ligada, os avisos dizem o que acontece e como usar a sua conta.
- **Avisos mais exatos:** a auditoria diz quando a troca dos certificados da Inicialização segura parou num erro, e o ponto de restauração criado diz que o Windows 11 mais novo o guarda por até 60 dias.
- **A atualização espera um arquivo em uso:** quando o antivírus, o backup ou o OneDrive segura um arquivo do WinForge, ela tenta de novo por alguns segundos. Se não der, nada muda, e a mensagem diz isso; antes, ela dizia que alguns arquivos não tinham voltado.
- **O monitor não perde um aviso:** ele avisa da primeira tela azul do PC (antes, só da segunda em diante); ao abrir de novo, lê outra vez o que já pedia atenção, em vez de dizer "nada pedindo atenção"; o que acontece durante uma pausa aparece quando ela termina; e um aviso não se repete depois de resolvido.
- **Um Windows travado não segura a verificação:** quando o Windows para de responder, a verificação rápida termina em uns 2 minutos, e o relatório, em uns 3; antes, eram 8 e 10.
- **Gerenciar inicialização e a Auditoria de segurança mais firmes:** um valor estragado por outro programa no registro não derruba mais a tela. Com o endereço da pasta Downloads estragado, vale a pasta padrão. Em Gerenciar inicialização, uma única sobra de programa desinstalado aparece no resumo.
- **A busca mais certeira:** com uma letra a menos ("reprar o windows"), ela acha Reparar o Windows; "a internet não funciona" leva a Reparar a rede, "site não abre", ao teste da conexão, e "limpar o computador", à Limpeza rápida.
- **Certo em qualquer região do Windows:** num Windows em turco, o WinForge reconhece as peças pelo nome (antes, não oferecia a ferramenta de drivers da Intel); num em húngaro ou em tcheco, a busca acha as páginas enquanto você digita.
- **Os dados do Windows em dia:** o aviso de atualizações de segurança atrasadas passa a contar as de novembro de 2026.
- **A pergunta inteira à vista** numa tela pequena com o texto do Windows muito grande.

## 6.0 — 24/12/2026

A 6.0 arruma o desenho do WinForge de ponta a ponta, tira as siglas dos nomes, deixa as mensagens de erro mais claras e duas telas mais rápidas, e perde as duas ações que não deixavam o PC mais rápido.

- **A barra lateral inteira à vista:** todas as páginas cabem na janela no tamanho padrão, sem rolar.
- **Nomes que dizem o que a ação faz:** Procurar erros no disco, Verificar os arquivos do Windows, Testar a conexão, Atualizar o antivírus... A ferramenta (DISM, SFC, CHKDSK, winget) fica na dica, e a busca continua achando pelos nomes antigos. Os resultados do reparo também falam sem as siglas.
- **O texto grande do Windows cabe em toda a janela:** os nomes aparecem inteiros nos três idiomas, até 225%.
- **Um sentido para cada ícone:** onze desenhos novos (a impressora, a memória, a Microsoft Store e outros).
- **O resultado mais direto:** sem o desfecho repetido, sem os avisos que já foram respondidos e com o verbo em cada botão.
- **O menu de texto como a janela:** as páginas nos mesmos grupos e na mesma ordem (os números mudaram), e as descrições alinhadas num console largo.
- **O monitor mostra que algo pede atenção:** um ponto âmbar no ícone da bandeja, até o problema passar.
- **O motivo de um erro no idioma da tela:** quando o Windows recusa uma mudança, a mensagem sai em português, inglês ou espanhol em todas as telas; antes, algumas terminavam em inglês, ou com dois pontos finais.
- **As chaves batem com as Configurações do Windows:** desativar a personalização da digitação, os resultados da web na busca do Iniciar e os pedidos de opinião também aparece desativado nas Configurações; e desativar os recentes do Explorador tira também a seção Recomendado do Windows 11.
- **Sem promessa a mais:** Liberar memória e Limpar o registro saíram, porque não deixavam o PC mais rápido: o Windows já libera a memória quando ela falta, e a Microsoft não dá suporte a limpadores de registro. O Histórico de mudanças continua desfazendo as limpezas do registro já feitas. Acelerar agora apaga os temporários e mostra os programas que mais pesam, com o botão para fechá-los.
- **Cada opção só onde vale:** as dicas da tela de bloqueio avisam quando o Destaque do Windows as mantém; e o agendamento de GPU só aparece no Windows que tem o recurso.
- **As perguntas cabem em qualquer janela:** a lista mostra pelo menos duas linhas ou, quando nem isso cabe, a pergunta rola. As respostas ficam sempre à vista, também num notebook pequeno com o texto do Windows em 225%. E a janela não trava mais refazendo o tamanho da pergunta.
- **Parar não deixa nada pela metade:** o que já mudou entra no Histórico de mudanças, com o desfazer, e os serviços desligados pelo reparo voltam a ligar, seja qual for o instante do Parar ou do fechar. Fechar no meio de uma ação não trava mais a janela: ela fecha sozinha quando a ação termina de parar.
- **Toda chave entra no Histórico:** também a que já estava mudada fora do WinForge; usar a chave de novo, ou desfazer, devolve exatamente o que havia. Uma chave só passa por cima de uma política da empresa depois de perguntar, e os recomendados, os perfis e a importação a deixam como está.
- **O que mudou, à vista:** os detalhes técnicos de um ajuste mostram cada valor do registro que mudou, com o de antes e o de agora.
- **Não espera sem fim:** o BitLocker, o antivírus, os aplicativos da Microsoft Store e o ponto de restauração têm prazo; com o Windows travado, a tela diz o que houve. A página Desempenho e o Parar respondem mesmo com o Windows ocupado.
- **Auditoria de segurança mais fiel:** ela diz se a Inicialização segura já tem os certificados novos (os antigos venceram em 2026), e o Windows Defender desativado, sem outro antivírus, aparece como desligado, e não como sem leitura.
- **O desfazer não deixa rastro:** as chaves de registro vazias, a marca do Gerenciador de Tarefas e o backup de uma troca de DNS que não valeu saem junto.
- **A busca entende o jeito de falar:** "o windows não atualiza", "o wifi não funciona", "programas que abrem sozinhos", "demora para ligar" ou "mudar o idioma" acham a ação certa, nos três idiomas.
- **Mais rápido:** a lista de Desinstalar programas aparece antes, e Encontrar arquivos duplicados compara os arquivos em menos tempo, com os mesmos resultados.

## 5.0.2 — 18/12/2026

A 5.0.2 deixa o WinForge mais firme onde ele já estava: instalar e atualizar, a janela, o menu de texto e o Histórico de mudanças.

- **A atualização que falha no meio volta inteira:** com o disco cheio no meio da troca, os arquivos voltam todos ao que eram, também o que ficou pela metade; antes, um arquivo cortado podia impedir a versão de antes de abrir.
- **Instalar e abrir em mais lugares:** o instalador e o menu de texto funcionam numa unidade de rede mapeada; aberto por um programa de 32 bits, o WinForge roda em 64 bits; a desinstalação não deixa a marca do monitor no Gerenciador de Tarefas; a cópia da versão de antes sai depois de instalar; a atualização pela janela leva uns 2 segundos a menos; e o log do instalador diz o que foi feito.
- **A janela reabre inteira na tela:** num notebook de tela baixa, depois de usar um monitor maior ou com o arranjo dos monitores trocado, ela volta inteira para o monitor que tem a maior parte dela, acima da barra de tarefas.
- **O Histórico de mudanças na ordem certa:** as mudanças ficam na ordem em que foram feitas, também com o relógio do PC errado, e a mudança que não consegue entrar nele é avisada.
- **O menu de texto em consoles estreitos:** cabe de 40 colunas em diante e fica alinhado no console de 80 colunas.
- **Mais firme:** Remover atalhos quebrados não entra em atalhos de pasta do Menu Iniciar; Trocar o servidor DNS e os desfazer desistem em 60 segundos quando o Windows não responde; um `settings.json` estragado volta da cópia anterior; e o Pacote de suporte leva o log de hoje, mesmo depois de um tempo com o relógio adiantado.
- **O desenho:** a mesma ação com o mesmo ícone em todas as telas; o Esvaziar vermelho na pergunta da Lixeira do Otimizar; as mensagens, o instalador e o relatório sem erro técnico cru; os resumos da Rede e da Personalização mais curtos; na barra lateral com o texto grande, o nome que não cabe termina em reticências, com o nome inteiro na dica; o relatório nas cores do WinForge; e o ícone da bandeja nítido.

## 5.0.1 — 10/12/2026

Corrige a janela do instalador, que não abria no Windows na 5.0.

- **A janela do instalador abre:** na 5.0, instalar, atualizar e desinstalar caíam nas perguntas do console, porque o Windows recusava as cores do tema da janela. Agora a janela abre; se um dia não abrir, o motivo fica no log.

## 5.0 — 10/12/2026

A 5.0 cuida do primeiro contato com o WinForge e do uso de todo mês: instalar, atualizar e desinstalar ganham uma janela no desenho dele, no lugar das perguntas de sim ou não no console, e o Otimizar ganha três níveis, do rápido ao completo.

- **Instalar numa janela:** o que vai acontecer, a pasta e o atalho na Área de Trabalho numa caixa; cada passo aparece enquanto acontece, e o fim diz onde o WinForge ficou, com "Abrir o WinForge agora".
- **Desinstalar numa janela:** o que sai do PC, os dados numa caixa desmarcada e, no fim, o que saiu e o que ficou.
- **Atualizar com um clique, com o andamento:** uma janela pequena enquanto os arquivos são trocados.
- **No jeito do Windows:** o tema claro ou escuro, o contraste alto e o tamanho do texto do Windows, com o teclado e o Narrador.
- **Otimizar em três níveis:** a Rápida (alguns minutos, sem perguntas), a Recomendada (a rotina do mês: proteção, atualizações e limpeza, já marcada) e a Completa (também repara o Windows e o disco e revisa com você programas, inicialização e ajustes, como antes).
- **Início mais claro:** depois de uma otimização rápida, a última manutenção diz isso (a rápida não conta como a do mês); com o WinForge aberto sem Administrador, os botões que pedem Administrador mostram o escudo.
- **Manutenção mais clara:** a limpeza que roda sozinha todo mês se chama Manutenção agendada em todo lugar, também no Início e no instalador; o Histórico de manutenções diz quando houve uma otimização rápida depois da última manutenção; e ligar a Proteção do Sistema para criar um ponto de restauração passa a constar no Histórico de mudanças.
- **Limpeza mais segura:** o que a Limpeza apaga como Administrador (a Temp do Windows, os relatórios de erro, o cache da Otimização de Entrega e os despejos de memória) vem das pastas que o próprio Windows informa, e não das variáveis de ambiente da conta, que qualquer programa troca; Limpar o registro e Remover atalhos quebrados param, com o motivo, quando essas variáveis apontam para outro lugar; e o que sai da pasta Downloads passa a constar no Histórico de mudanças.
- **Inicialização mais confiável:** com as variáveis de ambiente da conta trocadas, Gerenciar inicialização não oferece mais para remover, como sobra de programa desinstalado, um item do próprio Windows, e diz por quê; o conselho "do Windows; melhor deixar ligado" vem da pasta que o Windows informa; o número do que abre com o Windows é o mesmo do Verificar o PC e do Gerenciador de Tarefas, com as tarefas agendadas numa linha à parte; e parar no meio deixa no Histórico de mudanças, com o desfazer, o que já tinha mudado.
- **Reparo no disco do Windows:** Verificar o sistema de arquivos (CHKDSK), o reparo do disco agendado e Otimizar a unidade agem sempre no disco que o próprio Windows informa, e não no que uma variável de ambiente da conta aponta (o mesmo na etapa da unidade do Otimizar e em Limpeza > Apagar o espaço livre); e o reparo do disco agendado no fim do Otimizar passa a constar no Histórico de mudanças, como quando o Reparo o agenda.
- **Diagnóstico mais fiel ao PC:** buscar "tela preta" ou "reinício inesperado" leva a Telas azuis e a Eventos críticos (no Windows 11 mais novo, a tela do erro é preta); e Sobre este PC, Discos e espaço livre e o relatório mostram o nome do PC, a conta e o disco do Windows como o próprio Windows os informa, e não como uma variável de ambiente da conta aponta.
- **Rede mais cuidadosa:** com o PC usado pela Área de Trabalho Remota, o reparo de rede do Otimizar não derruba a conexão, também quando a sessão começou no próprio PC; com o Windows sem responder sobre os adaptadores de rede, Trocar o servidor DNS e Desfazer a troca de DNS dizem isso, em vez de mandar ligar o Wi-Fi ou o cabo; e parar no meio o reparo de rede, a troca de DNS ou o acerto do relógio deixa no Histórico de mudanças o que já tinha mudado.
- **Segurança com uma segunda chance:** na Chave de recuperação do BitLocker, a pasta digitada que não existe é perguntada de novo, com o motivo, como já acontecia na Verificar uma pasta; e, quando o caminho não serve nem na terceira vez, a faixa das duas telas diz o motivo e oferece "Tentar de novo".
- **Atualizações com o que mudou à vista:** parar no meio Manter programas na versão atual, Atualizar programas (também na etapa do Otimizar) ou Corrigir o Windows Update deixa no Histórico de mudanças o que já tinha mudado, com o desfazer dos programas marcados; a ferramenta instalada por Ferramentas do fabricante passa a constar nele; e, com o winget sem responder, Atualizar programas e Manter programas na versão atual dizem isso e oferecem "Tentar de novo".
- **Programas com o que mudou à vista:** parar no meio Instalar programas essenciais, Buscar e instalar, Remover aplicativos do Windows ou Restaurar a partir de um backup deixa no Histórico de mudanças o que já tinha mudado; com o winget sem responder, Listar programas instalados e Desinstalar programas dizem isso; Buscar e instalar, os Recursos opcionais sem leitura e a pasta que não serve no Backup e na Restauração oferecem "Tentar de novo"; e o LEIA-ME do backup sai inteiro no idioma do WinForge.
- **Ajustes do Windows com o que mudou à vista:** parar no meio um ajuste (pela chave, num perfil, nos recomendados, numa importação ou na revisão do Otimizar) ou a troca das teclas do idioma deixa no Histórico de mudanças o que já tinha mudado; Exportar ajustes aplicados, Importar ajustes e Desfazer ajustes do WinForge, quando não conseguem gravar ou ler o arquivo, dizem o motivo e oferecem "Tentar de novo"; e, com o WinForge aberto com a senha de outra conta, o relatório marca os ajustes do perfil do usuário como "Outra conta", como a página.
- **Personalização com o caminho de volta:** quando uma chave reinicia o Explorador e o Windows não o abre de novo, a tela e a faixa dizem como trazê-lo de volta (Ctrl + Shift + Esc e, no Gerenciador de Tarefas, Executar nova tarefa com explorer); e, no Windows 11 21H2, Recomendações no Iniciar e Clima e notícias na tela de bloqueio deixam de aparecer, como o botão do Copilot e os segundos no relógio, porque essa versão não os tem.
- **Sobre o WinForge com Tentar de novo:** quando Verificar nova versão não consegue consultar o GitHub, ou o download falha ou chega diferente do publicado, e quando Conferir dados online ou o Pacote de suporte não dão certo, a faixa oferece "Tentar de novo"; o download, a instalação com um clique e as outras falhas da página dizem o motivo legível, com um ponto só; e, no Pacote de suporte, Mostrar o arquivo na pasta diz quando a pasta não abre.
- **Busca e barra lateral:** a busca acha a palavra no singular quando a tela a tem no plural, e o contrário, também quando um não começa pelo outro ("nível" acha os níveis do Otimizar; "conexões", "itens", "imagens" e "monitores" acham o que têm), e a linha sob o título diz a palavra usada; a busca corrigida escreve com acento as palavras que estão só na frase inteira de um item; e, com o texto do Windows grande, o nome de uma página que não cabe na barra lateral passa para a linha de baixo, em vez de ficar cortado.

## 4.5 — 05/12/2026

A 4.5 revisa cada tela da 4.0 pelo desenho, pela integração com o Windows, pela segurança e pelo código. O WinForge fica mais seguro quando roda como Administrador, não para quando o Windows demora a responder e diz com mais clareza o que aconteceu e o que fazer.

- **Mais seguro como Administrador:** as senhas do Wi-Fi, o pacote de suporte e o backup do DNS ficam em pastas e chaves que só os Administradores alteram; o que o WinForge abre ou apaga como Administrador vem das pastas que o próprio Windows informa, e não de variáveis que qualquer programa da conta pode trocar.
- **Não fica parado:** o WMI, os logs do Windows, o Windows Defender, o winget, a rede e o Windows Update têm prazo; sem resposta, a tela diz o que houve, em vez de esperar sem fim.
- **Com a conta de outro Administrador:** as pastas, as Configurações, os atalhos, o backup e os ajustes exportados são os de quem usa o PC.
- **Auditoria de segurança mais completa:** as exclusões arriscadas do antivírus, pela lista da Microsoft.
- **Telas mais claras:** as faixas dizem o motivo e o próximo passo, com o botão certo; o texto grande, o teclado, o Narrador e a busca (com acentos, hífens e a correção de digitação) funcionam melhor.
- **Atualização mais segura:** a versão nova é conferida de novo e preparada numa pasta que só o Administrador altera antes de ser instalada.

## 4.0 — 22/11/2026

A 4.0 é a versão para divulgar: o WinForge passa a se instalar, a se atualizar com um clique e a se desinstalar como um programa do Windows, e **avisa antes do problema**.

- **Instalar com dois cliques:** o **WinForge-Setup.cmd** instala em Arquivos de Programas, cria o atalho e entra em **Configurações > Aplicativos**, de onde se desinstala.
- **Atualizar com um clique:** **Sobre o WinForge > Verificar nova versão** instala a versão nova sozinho; se algo falhar no meio, os arquivos anteriores voltam.
- **Avisa antes do problema:** o monitor avisa quando o disco dá sinais de falha, as telas azuis vêm com a causa provável, e o teste de memória do Windows é agendado e lido pelo WinForge.
- **Guarda o que importa:** a chave de recuperação do BitLocker e a senha do Wi-Fi, sem passar pelo log.
- **Visual novo:** a fonte do Windows 11, o laranja da bigorna do ícone, títulos grandes em negrito, as páginas em listas e a barra lateral em grupos; o Início com a nota em destaque; a janela segue o contraste alto e o tamanho do texto do Windows.
- **Três idiomas:** português, inglês e espanhol, seguindo o idioma do Windows.

## 3.69 — 15/11/2026

- **Verificar o PC:** armazenamento, proteção, atualizações e outros pontos de atenção num lugar só, com a correção dos itens marcados.
- **Otimizar:** a manutenção reorganizada em etapas de segurança, atualização, limpeza e reparo.
- **Desempenho:** os programas que mais usam recursos, a inicialização e a liberação de memória.
- **Segurança:** a auditoria da proteção do Windows.
- **Atualizações:** atualizações do Windows e de drivers pela janela do WinForge.
- **Limpeza:** uso do espaço, arquivos duplicados, atalhos quebrados e restos de programas.
- **Histórico de mudanças:** o que foi alterado, com desfazer onde há suporte.
- **Monitor na bandeja:** avisos de pouco espaço, problemas de proteção e manutenção pendente.
- **Rede:** relatório do Wi-Fi e troca e volta do DNS.
- **Backup antes de formatar:** programas, drivers, ajustes e, se escolhido, redes Wi-Fi.
- **Nova versão e dados online:** consulta de versões novas do WinForge e atualização do catálogo de programas.

## 3.6 — 15/10/2026

- Manutenção recomendada e reparo do Windows melhorados, com nova verificação depois das tentativas de reparo do DISM e do SFC.
- Teste de velocidade da internet sem informações duplicadas.
- Funções internas obsoletas removidas e código reorganizado.

## 2.0 — 19/07/2026

- Manutenção recomendada revisada e novo menu de reparo (CHKDSK, DISM e SFC).
- Atualização seletiva de programas pelo winget, com vários IDs de uma vez.
- Otimização e desfragmentação de unidades.
- Limpeza de arquivos melhorada.
- Novo menu de personalização do Windows.
- Menu do terminal reorganizado e correções de estabilidade.

## 1.0 — 05/07/2026

Primeira versão pública: instalar, atualizar, listar e desinstalar programas pelo winget, limpar arquivos temporários, diagnóstico do Windows, informações do computador e manutenção recomendada.
