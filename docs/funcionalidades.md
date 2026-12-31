# TechInfoCare — mapa de funcionalidades

O mapa do que o **TechInfoCare**, da 2HBorges, faz na versão 4 (**em desenvolvimento, ainda não lançada**), conferido contra a tabela de navegação do código: cada função, o que ela faz, onde aparece e com quem conversa. No fim, o que fica de fora de propósito, e por quê. O TechInfoCare é um fork do WinForge 6.0.1 (© 2026 Guilherme Henn, GNU GPL, versão 3 somente); o crédito completo fica no [README](../README.pt-BR.md#origem-e-licença).

## Visão geral

- **12 páginas e 122 itens.** São 11 páginas no menu e Sobre o TechInfoCare no rodapé. Dos itens, 103 são funções do próprio TechInfoCare e 19 abrem uma ferramenta do Windows (↗). Quatro ficam fora da lista e são achados pela busca. (Saíram os itens do autor original: verificar nova versão, conferir dados online e o site.)
- **53 ajustes do Windows** em 10 grupos, nas páginas Ajustes do Windows e Personalização. Cada ajuste guarda o valor original, para desfazer.
- **Duas formas de usar, com as mesmas páginas:** a janela e o menu de texto.
- **Linha de comando:** `-Action Menu`, `Report`, `Shortcut`, `ScheduledMaintenance` e `Check` (com `-Json`), mais `-Language pt|en|es` e `-Profile Casa|Tecnico|Servidor`.
- **Perfis Casa, Técnico e Servidor:** Casa é o fluxo guiado padrão; no Técnico, toda mudança pede confirmação explícita (padrão Não) e fica registrada; no Servidor — forçado num Windows Server — o programa é **somente leitura**: a mutação é recusada pelo núcleo antes de rodar, sem monitor, sem tarefa mensal e sem elevação automática.
- **Três idiomas:** português, inglês e espanhol, seguindo o Windows (mais de 5.800 textos traduzidos).
- **A janela:** a barra lateral em quatro grupos (Cuidar, Consertar, Proteger e Configurar), as páginas em listas com o caminho recomendado em destaque, a fonte e os tamanhos do Windows 11, títulos em negrito e o marinho `#0B2B4B` e o teal `#0E9C8C` da logo 17B Varredura Vital nos botões e destaques. Ela segue o contraste alto e o tamanho do texto do Windows. Cada linha mostra uma frase curta; a inteira fica na dica, no leitor de tela e na busca.
- **Programa do Windows:** instala pelo TechInfoCare-Setup.cmd em `Program Files\TechInfoCare`, numa janela que mostra cada passo, e desinstala por Configurações > Aplicativos (entrada TechInfoCare), também numa janela. Não há atualizador automático: atualizar é abrir o TechInfoCare-Setup.cmd da pasta da versão nova. Também abre direto da pasta, sem instalar, e convive com o WinForge original (instalação, atalho `TechInfoCare.lnk`, monitor, tarefa e dados separados; os dados antigos são migrados por cópia, sem apagar a pasta antiga).

## Os sistemas que ligam tudo

| Sistema | O que faz | Leva a |
|---|---|---|
| **Início** | A nota de saúde (a frase, a nota de 0 a 100 com dez traços e os pontos de atenção); "Seu PC", com os cartões Disco do sistema (com a barra de uso), Proteção e Sistema e a linha da última manutenção (a recomendada ou a completa; a rápida, que não conta como a do mês, entra na frase), do reinício pendente e da bateria; "Histórico neste PC" (o espaço liberado nas manutenções, as manutenções feitas e as mudanças anotadas, só o que já aconteceu); e a faixa "Configuração inicial" (atalho, monitor e manutenção agendada) | A tela de cada assunto. Otimizar e Verificar o PC pelos botões da nota; os números de "Histórico neste PC", ao Histórico de manutenções e ao Histórico de mudanças |
| **Busca (Ctrl+K)** | Acha os 122 itens, as páginas, os ajustes, a Aparência e a Saúde do PC do Início nos três idiomas, por nome, sinônimo, singular ou plural, ou o nome em inglês das ferramentas do Windows, e corrige o erro de digitação. Quem busca pelo nome de uma página vê a página e, logo depois, o caminho recomendado dela; cada resultado diz de onde vem ("Ajustes do Windows > Explorador") | O item |
| **Verificar o PC** | 10 etapas: espaço e saúde dos discos, temporários, atalhos, memória, o que abre com o Windows, programas desatualizados (o winget corre junto com as outras etapas, com prazo), suporte e atualizações do Windows (com a pausa do Windows Update), proteção, reinício pendente e telas azuis. Corrige num clique o que é seguro | A tela de cada ponto de atenção; sem o winget, o reparo do Instalador de Aplicativo; com as atualizações pausadas e atrasadas, o Windows Update |
| **Otimizar** | A manutenção do PC em três níveis, escolhidos no começo: a Rápida (4 etapas, alguns minutos), a Recomendada (9 etapas, a rotina do mês: proteção, atualizações e limpeza) e a Completa (20 etapas, com o reparo do Windows e do disco e as revisões com você). **Nos três, um plano aprovável vem antes de executar:** item a item, com o que cada etapa faz, o risco e se dá para desfazer; tudo vem marcado, desmarcar tira a etapa, e sem aprovação nada roda. A Rápida também tem plano (resumido) e ponto de restauração. No fim, a faixa diz o que aconteceu e qual etapa pede atenção | A tela que roda sozinha a etapa com problema, pelo botão da faixa |
| **Monitor na bandeja** | 9 conferências em segundo plano: espaço, reinício, manutenção, proteção, suporte do Windows, programas, saúde do disco, teste de memória e telas azuis. (Sem conferência de versão nova nem de dados online: não há atualizador nem catálogo baixado.) Só nos perfis Casa e Técnico. Ao abrir, lê de novo o que pedia atenção; um aviso que chega na pausa espera ela terminar. Cada aviso tem uma ação | A tela do aviso |
| **Manutenção agendada** | Uma limpeza leve e um relatório todo mês, sem abrir o TechInfoCare | — |
| **Histórico de mudanças** | O que o TechInfoCare mudou no PC, com o desfazer onde há volta | O desfazer |
| **Relatório (HTML e texto)** | Pontos de atenção em cores, sistema, hardware, bateria, discos, segurança, eventos críticos, telas azuis e memória, a última manutenção e, no fim, os ajustes | — |
| **Verificação rápida** (`-Action Check -Json`) | A nota de saúde, a auditoria de segurança e as telas azuis, com um código de saída para scripts | — |
| **Pacote de suporte** | Um zip com versões, logs, tempo de abertura, o log da janela, a verificação rápida, o último relatório, os históricos e as preferências | — |
| **Próximo passo** | O botão da faixa de resultado que leva à tela seguinte (dos componentes aos arquivos do Windows, de uma tela azul de memória ao teste de memória...) | A tela seguinte |
| **Referências "Página > Item"** | Os textos que mandam para outro lugar viram link na janela | O item |
| **Idioma** | Português, inglês ou espanhol, em Sobre o TechInfoCare > Idioma | — |

## As páginas e os itens

↗ abre uma ferramenta do Windows. "Só pela busca": fora da lista, mas achado pela busca. As descrições abaixo são as frases inteiras; na janela, cada linha mostra uma versão curta, de até 60 letras.

Na barra lateral, as páginas ficam em grupos: **Cuidar** (Manutenção, Limpeza, Desempenho), **Consertar** (Reparo, Diagnóstico, Rede), **Proteger** (Segurança, Atualizações) e **Configurar** (Programas, Ajustes do Windows, Personalização). O menu de texto mostra os mesmos grupos, na mesma ordem; a busca segue a ordem desta lista.

### Manutenção

_Cuide do PC e volte atrás se algo der errado._

| Item | O que faz | Grupo | Administrador |
|---|---|---|---|
| Otimizar | A manutenção do PC em três níveis: rápida, recomendada (a do mês) ou completa (pode passar de uma hora), sempre com o plano aprovável antes de executar | Cuidar do PC | Sim |
| Verificar o PC | Confere o PC em uma passada e corrige, num clique, o que é seguro | Cuidar do PC | Sim |
| Manutenção agendada | Uma limpeza leve e um relatório todo mês, sem você abrir o TechInfoCare | Cuidar do PC | Sim |
| Histórico de manutenções (pelo cartão Última manutenção e pela busca) | A última manutenção, o que pediu atenção nela (e, se houve, a otimização rápida feita depois dela) e a variação de espaço das anteriores | Cuidar do PC | — |
| Agendador de Tarefas ↗ (só pela busca) | Abre o Agendador de Tarefas do Windows, onde a tarefa do TechInfoCare aparece | Cuidar do PC | — |
| Criar ponto de restauração | Guarda o estado do Windows de agora, para voltar a ele depois; ligar a Proteção do Sistema para isso entra no Histórico de mudanças | Se algo der errado | Sim |
| Histórico de mudanças | O que o TechInfoCare mudou no PC; desfaça o que tiver volta | Se algo der errado | — |
| Restauração do Sistema ↗ | Abre a janela do Windows que volta o PC a um ponto de restauração | Se algo der errado | — |

### Diagnóstico

_Veja como o PC está antes de mexer em qualquer coisa._

| Item | O que faz | Grupo | Administrador |
|---|---|---|---|
| Sobre este PC | Windows, processador, memória, placa de vídeo, discos e Secure Boot | Visão geral | — |
| Suporte do Windows | Até quando este Windows recebe atualizações de segurança e se o PC pode ir para o Windows 11 | Visão geral | — |
| Exportar relatório | Salva o estado do PC em HTML e em texto, para guardar ou mandar a quem vai ajudar | Visão geral | — |
| Laudo em PDF | Laudo com marca 2HBorges, resumo por faixa de risco, achados, Office e inicialização, mascarado por padrão, PDF pelo Edge do Windows e SHA-256 ao lado | Visão geral | — |
| Exportar inventário | JSON estruturado (TechInfoCare.Inventory v1) e CSVs por tabela — hardware, discos, rede, programas, Office, certificados e auditoria em resumo — mascarado por padrão, para importar no GLPI ou abrir em planilha | Visão geral | — |
| Auditoria por faixa de risco | Somente leitura: sistema, discos, proteção, atualizações, contas, compartilhamentos, itens antigos e Office, cada achado de Crítico a OK com recomendação | Visão geral | — |
| Modo Bancada | Somente leitura: auditoria resumida, programas desatualizados só listados, prévia de limpeza só com totais, espaço livre, inicialização, comparação antes/depois e plano de ação aprovável item a item | Visão geral | — |
| Certificados digitais | Certificados do usuário e da máquina com emissor, vencimento e alerta de 30 e 90 dias, somente leitura e sem exportar chave | Auditoria pro | — |
| Auditoria pro | Exclusões do Defender, portas abertas, regras de entrada do firewall, vínculo com Entra ID ou domínio e BitLocker, somente leitura e sem mostrar chave | Auditoria pro | — |
| Auditoria do Office | Versão, plataforma, canal, ativação e aplicativos do Microsoft Office, somente leitura e sem ler chave | Office | — |
| Erros recentes do Office | Erros e avisos do Office/Outlook/Click-to-Run dos últimos 14 dias, agrupados | Office | — |
| Limpeza de cache do Office | Caches conhecidos com tamanho; apaga só o conteúdo, com confirmação e apps fechados | Office | — |
| Reparo do Office | Reparo rápido ou completo pelo OfficeClickToRun oficial; MSI orientado pelas Configurações | Office | Admin |
| Analisar OST e PST do Outlook | Tamanho, data e alerta perto de 50 GB, sem ler e-mail | Office | — |
| Corrigir OST/PST do Outlook | Recria o OST renomeando; repara o PST com SCANPST e backup antes | Office | — |
| Estado do OneDrive | Contas com e-mail mascarado, pasta local, arquivos sob demanda e erros recentes, somente leitura | Nuvem e colaboração | — |
| Limpeza de cache do Teams | Caches conhecidos do Teams novo e clássico com tamanho; apaga só o conteúdo, com confirmação e Teams fechado | Nuvem e colaboração | — |
| Complementos do Outlook | Complementos ativos, desativados e os que o Outlook desativou, somente leitura | Office | — |
| Reativar complemento do Outlook | Reativa um complemento desativado com o Outlook fechado, registrando o estado anterior | Office | — |
| Discos e espaço livre | SSD ou HDD, espaço livre e uso de cada unidade | Hardware | — |
| Saúde dos discos | Estado, temperatura, desgaste e erros de cada disco | Hardware | Sim |
| Velocidade do disco | Leitura, escrita e aleatório 4K com arquivo temporário de 1 GB | Hardware | — |
| Dispositivos com problema | Drivers e hardware com erro; quando o problema é só esperar o reinício, oferece reiniciar | Hardware | — |
| Saúde da bateria | Capacidade de hoje comparada à de fábrica, ciclos de carga e carga atual | Hardware | — |
| Teste de memória | Testa a memória (RAM) no próximo reinício; o resultado aparece depois | Hardware | Sim |
| Eventos críticos (7 dias) | Quedas de energia, tela azul, erros de disco e de hardware | Funcionamento do Windows | — |
| Telas azuis | As telas azuis (ou pretas) dos últimos 90 dias, com a causa provável e o que fazer | Funcionamento do Windows | — |
| Reinício pendente | O que está esperando um reinício, se ele é mesmo necessário, e reiniciar quando quiser | Funcionamento do Windows | — |
| Inicialização lenta | Tempo médio das últimas inicializações, tendência e quem atrasou (aplicativo, serviço, driver), somente leitura | Funcionamento do Windows | — |
| Tempo ligado e energia | Quanto tempo o PC está ligado, Inicialização Rápida e hibernação; ligado há uma semana ou mais, oferece reiniciar | Funcionamento do Windows | — |
| Monitor de Confiabilidade ↗ | Abre o histórico de falhas do Windows | Ferramentas do Windows | — |
| Gerenciador de Dispositivos ↗ | Abre o Gerenciador de Dispositivos do Windows | Ferramentas do Windows | — |

### Segurança

_Veja se o PC está protegido e rode a verificação do Windows._

| Item | O que faz | Grupo | Administrador |
|---|---|---|---|
| Estado da proteção | Antivírus, assinaturas, firewall, atualizações pendentes e ameaças ativas | Proteção | — |
| Auditoria de segurança | Além do antivírus e do firewall, confere senhas, acesso remoto e criptografia, e dá uma nota | Proteção | — |
| Chave de recuperação do BitLocker | Mostra se o disco está criptografado e a chave só na tela, para anotar fora do PC — nunca salva em arquivo; no perfil Servidor, não é mostrada | Proteção | Sim |
| Atualizar o antivírus | Baixa do Windows Defender a lista mais nova de vírus conhecidos (as assinaturas) | Proteção | Sim |
| Verificar vírus | Atualiza o antivírus e faz a verificação rápida do Windows Defender, em alguns minutos | Procurar ameaças | Sim |
| Verificação completa de vírus | Atualiza o antivírus e o Windows Defender examina todos os arquivos; pode levar horas | Procurar ameaças | Sim |
| Verificar uma pasta | Atualiza o antivírus e o Windows Defender examina só a pasta, o arquivo ou o pendrive que você indicar | Procurar ameaças | Sim |
| Segurança do Windows ↗ | Abre o aplicativo do Windows, com a verificação offline e o histórico de proteção | Procurar ameaças | — |

### Limpeza

_Libere espaço, do mais seguro ao mais profundo._

| Item | O que faz | Grupo | Administrador |
|---|---|---|---|
| Limpeza rápida | Temporários do usuário e do Windows e, se você quiser, a Lixeira | Liberar espaço | Sim |
| Analisar uso de espaço | Mostra o que a limpeza libera, as maiores pastas do perfil e os arquivos grandes do sistema | Liberar espaço | — |
| Limpeza personalizada | Você marca numa lista, com o tamanho de cada item: temporários, caches, despejos de falhas, Lixeira | Liberar espaço | Sim |
| Esvaziar a Lixeira | Remove em definitivo o que está na Lixeira, de todas as unidades | Liberar espaço | — |
| Limpar a pasta Downloads | Você vê uma prévia, filtra por idade e escolhe entre a Lixeira e a exclusão; o que sai fica no Histórico de mudanças | Liberar espaço | — |
| Configurações de armazenamento ↗ | Abre Armazenamento, nas Configurações do Windows, onde ficam os arquivos temporários e o Sensor de Armazenamento | Liberar espaço | — |
| Remover atalhos quebrados | Atalhos que apontam para o que não existe mais; eles vão para a Lixeira | Arrumar o que sobrou | — |
| Encontrar arquivos duplicados | Arquivos iguais (mesmo conteúdo) numa pasta; você escolhe o que vai para a Lixeira | Arrumar o que sobrou | — |
| Restos de programas desinstalados | Pastas que sobraram de programas desinstalados pelo TechInfoCare; você escolhe o que vai para a Lixeira | Arrumar o que sobrou | — |
| Limpar componentes do Windows | Remove da pasta WinSxS, com o DISM, as versões antigas de componentes que as atualizações substituíram | Avançado | Sim |
| Apagar o espaço livre | Sobrescreve o espaço livre do disco: o que já foi apagado não pode mais ser trazido de volta | Avançado | Sim |

### Desempenho

_Deixe o PC mais leve agora e veja o que está pesando._

| Item | O que faz | Grupo | Administrador |
|---|---|---|---|
| Acelerar agora | Apaga os seus temporários e mostra os programas que mais pesam agora, num clique | Deixar o PC mais leve | — |
| Programas pesando agora | O que mais usa o processador e a memória neste momento; você pode fechar o que quiser | Deixar o PC mais leve | — |
| Gerenciar inicialização | O que abre junto com o Windows; desligar o que não precisa deixa o PC leve desde o início. O número do que abre é o do Gerenciador de Tarefas e do Verificar o PC; as tarefas agendadas vêm à parte | Para o PC continuar leve | — |
| Gerenciador de Tarefas ↗ | Abre o Gerenciador de Tarefas do Windows; os gráficos de uso ficam na aba Desempenho | Para o PC continuar leve | — |

### Reparo

_Conserte o Windows, o disco, os dispositivos e a impressão._

| Item | O que faz | Grupo | Administrador |
|---|---|---|---|
| Reparar o Windows | Conserta arquivos danificados do Windows (com o DISM e o SFC); costuma levar de 20 a 60 minutos e não apaga nada seu | Arquivos do Windows | Sim |
| Reparar os componentes do Windows | Restaura os arquivos-base do Windows pela internet (o DISM, com o Windows Update); leva de 10 a 30 minutos | Arquivos do Windows | Sim |
| Verificar os arquivos do Windows | Confere os arquivos protegidos do Windows e conserta os danificados (o SFC); leva de 5 a 20 minutos | Arquivos do Windows | Sim |
| Procurar erros no disco | Confere a organização dos arquivos, sem reiniciar o PC; se precisar de reparo na reinicialização, pergunta antes | Disco e dispositivos | Sim |
| Otimizar o disco do sistema | O que o Windows já faz sozinho toda semana (o TRIM num SSD, desfragmentar num HD), feito agora | Disco e dispositivos | Sim |
| Detectar dispositivos e drivers | Procura hardware novo e instala os drivers que já estejam disponíveis | Disco e dispositivos | Sim |
| Destravar a impressão | Para a impressora que não imprime: reinicia (ou liga) o serviço de impressão do Windows e, se você escolher, esvazia a fila | Disco e dispositivos | Sim |
| Restauração do Sistema ↗ | Abre a janela do Windows que volta o PC a um ponto de restauração | Ferramentas do Windows | — |
| Recuperação ↗ | Abre a Recuperação do Windows: restaurar o PC e a inicialização avançada | Ferramentas do Windows | — |

### Atualizações

_Windows, drivers, Microsoft Store e programas._

| Item | O que faz | Grupo | Administrador |
|---|---|---|---|
| Instalar atualizações do Windows | Procura, baixa e instala aqui mesmo as atualizações pendentes, com o progresso na tela | Windows e drivers | Sim |
| Atualizar drivers | Procura drivers no Windows Update e instala os que você marcar; os opcionais vêm desmarcados | Windows e drivers | Sim |
| Ferramentas do fabricante | Indica o programa oficial do fabricante do PC e da placa de vídeo, que acha drivers e BIOS | Windows e drivers | — |
| Corrigir o Windows Update | Quando as atualizações falham ou travam: refaz o cache do Windows Update e religa os serviços | Windows e drivers | Sim |
| Atualizar programas | Mostra os programas com versão nova no winget e atualiza os que você escolher | Programas e aplicativos | — |
| Manter programas na versão atual | Marque os programas que devem ficar na versão de agora: eles saem das atualizações do TechInfoCare | Programas e aplicativos | — |
| Atualizar aplicativos da Microsoft Store | Pede à Microsoft Store as atualizações dos aplicativos e abre a lista para acompanhar | Programas e aplicativos | — |
| Windows Update ↗ | Abre o Windows Update nas Configurações do Windows | Ferramentas do Windows | — |
| Atualizações opcionais ↗ | Abre nas Configurações do Windows as opcionais: drivers e prévias da próxima atualização | Ferramentas do Windows | — |

### Programas

_Instale, remova e organize o que roda no PC. Na janela, quando falta o Instalador de Aplicativo (winget), o alto da página diz isso e leva ao reparo._

| Item | O que faz | Grupo | Administrador |
|---|---|---|---|
| Instalar programas essenciais | Escolha numa lista de programas comuns, como navegadores, leitor de PDF, 7-Zip e VLC | Instalar e remover | — |
| Buscar e instalar programas | Procura um programa pelo nome e instala o que você marcar | Instalar e remover | — |
| Listar programas instalados | Conta os programas instalados e quantos têm versão nova, com a lista completa do winget | Instalar e remover | — |
| Desinstalar programas | Lista os programas e remove os que você marcar | Instalar e remover | — |
| Remover aplicativos do Windows | Mostra os aplicativos que vêm com o PC e remove só os que você marcar | Instalar e remover | — |
| Reparar o Instalador de Aplicativo (pela faixa do alto da página e pelo botão da faixa "Falta o Instalador de Aplicativo", quando ele falta, e pela busca) | Registra de novo o winget para esta conta, como a Microsoft indica; se não resolver, abre a Microsoft Store | Instalar e remover | — |
| Gerenciar inicialização | O que abre junto com o Windows; desligar o que não precisa deixa o PC leve desde o início (a mesma ação de Desempenho) | Inicialização e recursos | — |
| Recursos opcionais do Windows | Liga ou desliga recursos como WSL, Hyper-V, Windows Sandbox e .NET 3.5 | Inicialização e recursos | Sim |
| Backup antes de formatar | Guarda a lista de programas, os drivers e os ajustes, sem senhas de Wi-Fi; fotos e documentos você copia à parte | Backup e formatação | Sim |
| Restaurar a partir de um backup | Reinstala os programas e os drivers e reaplica os ajustes de um backup do TechInfoCare, achado em Documentos ou na raiz dos pendrives e HDs conectados | Backup e formatação | Sim |
| Aplicativos instalados ↗ | Abre nas Configurações do Windows, em Aplicativos, a lista completa, com a opção de desinstalar | Ferramentas do Windows | — |
| Programas e Recursos ↗ | Abre o painel de controle clássico, para programas antigos | Ferramentas do Windows | — |
| Aplicativos de inicialização ↗ | Abre nas Configurações do Windows, em Aplicativos, Inicialização, o que abre junto com o Windows | Ferramentas do Windows | — |

### Rede

_Veja, teste, meça e conserte a conexão, do mais simples ao que mexe mais. Na janela, o alto da página diz a conexão, como o Windows a vê (com internet, sem internet, acesso limitado ou nenhuma rede), e leva ao Testar conectividade quando há problema; logo abaixo, o Testar conectividade, em destaque._

| Item | O que faz | Grupo | Administrador |
|---|---|---|---|
| Informações de rede | Adaptadores, rede Wi-Fi, IP, DNS, gateway, proxy e IP público | Ver e testar | — |
| Testar a conexão | Diz se a internet responde (o ping) e se a conexão está estável ou perdendo dados | Ver e testar | — |
| Testar velocidade da internet | Latência, jitter, download e upload (usa cerca de 150 MB) | Ver e testar | — |
| Relatório de Wi-Fi | Gera o relatório do Windows com as sessões e as quedas do Wi-Fi dos últimos dias | Ver e testar | Sim |
| Senha do Wi-Fi | Mostra a senha de uma rede Wi-Fi salva neste PC, só na tela e nunca em arquivo ou log; no perfil Servidor, não é mostrada | Ver e testar | Sim |
| Acertar a data e a hora | Pede ao Windows para sincronizar o relógio agora e confere a hora num servidor da Microsoft | Consertar e configurar | Sim |
| Reparar a rede | Para quando a internet não funciona: refaz as configurações de rede; IP e DNS fixos são mantidos | Consertar e configurar | Sim |
| Trocar o servidor DNS | Mede o tempo de resposta e troca para Cloudflare, Google, Quad9 ou o filtro para famílias | Consertar e configurar | Sim |
| Desfazer a troca de DNS | Devolve o DNS que o PC usava antes da troca feita pelo TechInfoCare | Consertar e configurar | Sim |

### Ajustes do Windows

_Mudanças reversíveis, com backup do valor original. Na janela, o alto da página tem Aplicar ajustes recomendados, Mais opções (as outras ações) e Atualizar estado; abaixo, o resumo diz quantos recomendados estão em uso (e leva a aplicá-los) e quantos ajustes da página o TechInfoCare mudou (e leva ao Histórico de mudanças). Cada chave muda o ajuste na própria linha; quando uma política do PC (da empresa ou de outro programa) define a opção, ela pergunta antes; e, quando a política decide no lugar da chave, ela fica desligada e a linha diz por quê. As teclas do idioma e as notificações ficam como linhas no grupo Notificações e teclado. Com o TechInfoCare aberto com a conta de outro Administrador, os ajustes do perfil do usuário ficam de fora, e o resumo e o relatório dizem isso._

| Item | O que faz | Grupo | Administrador |
|---|---|---|---|
| Aplicar ajustes recomendados | Mostra as extensões de arquivos e tira dicas, sugestões e o ID de publicidade; você escolhe quais. Só muda a sua conta; com Administrador, oferece o ponto de restauração antes | — | — |
| Perfis de ajustes | Conjuntos prontos: Essencial, Trabalho, Jogos, Privacidade e Notebook; você escolhe o que aplicar | — | Sim |
| Teclas que trocam o idioma do teclado | Escolhe as teclas que trocam o idioma e o teclado: Alt + Shift, Ctrl + Shift, as duas ou nenhuma; o Histórico de mudanças as desfaz | — | — |
| Notificações e Não incomodar ↗ | Abre nas Configurações do Windows as notificações e o Não incomodar (assistente de foco) | — | — |
| Criar ponto de restauração | Um ponto para voltar atrás se algo der errado | — | Sim |
| Exportar ajustes aplicados | Salva em um arquivo os ajustes aplicados neste PC, para repetir em outro | — | — |
| Importar ajustes | Aplica ajustes de um arquivo exportado antes, depois de você escolher quais | — | Sim |
| Desfazer ajustes do TechInfoCare | Desfaz tudo o que o TechInfoCare aplicou aqui e na Personalização, usando o backup | — | Sim |

### Personalização

_Barra de tarefas, área de trabalho, cores, tela de bloqueio: o visual do Windows. Na janela, o resumo do alto diz quantos ajustes da página o TechInfoCare mudou, cada chave muda o ajuste na própria linha, e a cor de destaque e a tela de bloqueio ficam como linhas nos grupos Cores e transparência e Tela de bloqueio. Quando uma chave reinicia o Explorador e o Windows não o abre de novo, a tela diz como trazê-lo de volta._

| Item | O que faz | Grupo | Administrador |
|---|---|---|---|
| Cor de destaque ↗ | Abre nas Configurações do Windows as Cores, onde se escolhe a cor de destaque | — | — |
| Tela de bloqueio do Windows ↗ | Abre nas Configurações do Windows a tela de bloqueio: a imagem e o que aparece nela | — | — |
| Personalização do Windows ↗ | Abre nas Configurações do Windows a tela de fundo, os temas, as cores e as fontes | — | — |

### Sobre o TechInfoCare

_A versão, o suporte e as preferências do TechInfoCare. No alto, o resumo diz a versão, o perfil, o atalho e a instalação. Não há verificação de versão nova, dados online nem site do produto: o programa não se atualiza sozinho e o catálogo vem embutido._

| Item | O que faz | Grupo | Administrador |
|---|---|---|---|
| Versão e pastas | Qual versão está aberta, de que pasta, se está instalada e onde ficam os logs e relatórios | Versão e dados | — |
| Pasta de logs e relatórios ↗ | Abre a pasta com os logs e os relatórios gerados | Versão e dados | — |
| Pacote de suporte | Junta logs, verificação e versões num zip para mandar a quem vai ajudar | Versão e dados | — |
| Criar atalho do TechInfoCare | Coloca o TechInfoCare (`TechInfoCare.lnk`), com o ícone dele, na Área de Trabalho ou no Menu Iniciar | Integração com o Windows | — |
| Monitor na bandeja | Avisa, perto do relógio, quando o disco enche ou falha, a proteção desliga ou falta manutenção (perfis Casa e Técnico) | Integração com o Windows | — |
| Idioma (só pela busca) | Português, inglês ou espanhol; no automático, o mesmo idioma do Windows | Integração com o Windows | — |

## Como os sinais de saúde circulam

Onde cada sinal aparece além da própria tela (✓ = aparece).

| Sinal | Tela própria | Início | Verificar o PC | Monitor | Relatório | Verificação rápida |
|---|---|---|---|---|---|---|
| Espaço no disco | Discos e espaço livre | ✓ cartão | ✓ com limpeza | ✓ | ✓ | ✓ |
| Saúde do disco | Saúde dos discos | — | ✓ | ✓ (previsão do disco e estado do Windows) | ✓ | — |
| Proteção (antivírus, ameaças, assinaturas) | Estado da proteção | ✓ cartão | ✓ | ✓ | ✓ | ✓ |
| Suporte e atualizações do Windows | Suporte do Windows | ✓ cartão | ✓ | ✓ | ✓ | ✓ |
| Reinício pendente | Reinício pendente | ✓ cartão | ✓ | ✓ | ✓ | ✓ |
| Última manutenção | Histórico de manutenções | ✓ cartão | — | ✓ | ✓ | ✓ |
| Programas desatualizados (sem os marcados para ficar na versão atual) | Atualizar programas | — | ✓ | ✓ | — | — |
| Telas azuis | Telas azuis | — | ✓ | ✓ | ✓ | ✓ |
| Teste de memória | Teste de memória | — | — | ✓ | ✓ | — |
| Eventos críticos | Eventos críticos | — | — | — | ✓ | — |
| Bateria | Saúde da bateria | ✓ cartão | — | — | ✓ | ✓ |
| BitLocker | Chave de recuperação do BitLocker | — | — | — | ✓ auditoria | ✓ auditoria |
| Manutenção agendada parada | Manutenção agendada | ✓ ponto de atenção | — | — | — | ✓ |
| Ativação do Windows | Sobre este PC | — | — | — | ✓ | — |
| Integridade da memória | Auditoria de segurança | — | — | — | — | — |
| Exclusões do antivírus arriscadas | Auditoria de segurança | — | — | — | — | ✓ |

**O que entra no Histórico de mudanças:**
- os ajustes do Windows (com desfazer), também os que uma chave retira sem terem sido feitos pelo TechInfoCare ("Ajuste retirado"; o desfazer devolve o que havia);
- os programas marcados para ficar na versão atual e os que voltam a atualizar (com desfazer);
- o DNS (com desfazer);
- os itens que abrem com o Windows (com desfazer);
- os recursos opcionais (com desfazer);
- as limpezas do registro que as versões até a 5.0.2 fizeram (com desfazer);
- as teclas que trocam o idioma do teclado (com desfazer);
- o que sobrou de programas desinstalados, tirado da inicialização (sem desfazer);
- os atalhos quebrados, os arquivos duplicados, os restos de programas e o que sai da pasta Downloads (para a Lixeira ou em definitivo);
- os aplicativos do Windows removidos e os programas instalados (também a ferramenta do fabricante, em Atualizações), atualizados e desinstalados;
- as atualizações do Windows e a correção do Windows Update, e os drivers;
- o monitor na bandeja, a chave do BitLocker criada e a Proteção do Sistema ligada para criar um ponto de restauração;
- o Instalador de Aplicativo registrado de novo, a fila de impressão esvaziada ou o serviço de impressão reiniciado (ou ligado) e o relógio acertado;
- o reparo de rede, a manutenção agendada, o CHKDSK que corrigiu ou agendou o reparo (pelo Reparo ou no fim do Otimizar) e o que voltou de um backup;
- o próprio desfazer ("Desfeito").

Parar no meio, ou fechar a janela, não tira nada da lista: o que já tinha mudado entra nela.

A lista fica na ordem em que as mudanças foram feitas, a mais recente primeiro, mesmo com o relógio do PC errado, e guarda as 200 últimas. Quando uma mudança não consegue entrar (o arquivo do histórico em uso por outro programa), a tela avisa que ela foi feita, mas ficou fora do Histórico.

## O que fica de fora, de propósito

| O quê | Por quê |
|---|---|
| A saúde do disco e as telas azuis no Início | A leitura do disco leva segundos, e o Início precisa abrir rápido. Vale medir a abertura num PC (`logs\abertura.log`) antes; o monitor e o Verificar o PC já cobrem |
| A saúde do disco na verificação rápida | A leitura do disco é lenta para uma verificação feita para ser rápida |
| A limpeza de componentes (WinSxS) e Acelerar agora no histórico | Não mudam configuração do Windows: só limpam |
| Liberar memória e Limpar o registro | Saíram na 6.0. O Windows já esvazia a memória quando falta, e forçar só faz cada programa buscar de novo no disco o que perdeu; e a Microsoft não dá suporte a limpadores de registro (KB 2563254). Nenhum dos dois deixava o PC mais rápido |
| O backup dos arquivos pessoais | Seria uma função nova, e não uma integração |
| Atualizador automático, catálogo baixado e site do autor original | Saíram no fork: nada do PC é enviado, a lista de programas e as datas de suporte vêm embutidas, e atualizar é abrir o TechInfoCare-Setup.cmd da versão nova |
| Senha em texto puro | O backup não grava senhas de Wi-Fi e a chave do BitLocker só aparece na tela; backup antigo com a pasta `wifi` é restaurado só com opção desmarcada e aviso |
| Mudar algo no perfil Servidor | Somente leitura de propósito: a recusa é do núcleo, antes de rodar, e não depende de esconder botão |
