# TechInfoCare 4.0.0, da 2HBorges

Primeira versão pública do TechInfoCare 4 (31/12/2026): limpa, repara, audita e avisa antes do problema no Windows 10 e 11, mostrando o plano antes de executar e perguntando antes do que tem peso.

## Download

| Arquivo | Para quem |
|---|---|
| `TechInfoCare-4.0.0-Setup.exe` | Instalador de arquivo único: confere o pacote embutido, extrai e abre o instalador. |
| `TechInfoCare-4.0.0.zip` | O mesmo produto em ZIP, para extrair e abrir o `TechInfoCare-Setup.cmd`. É também o arquivo que a atualização pelo próprio TechInfoCare usa. |
| `SHA256SUMS.txt` | Hashes SHA-256 dos arquivos acima, para conferir antes de abrir. |

Confira o hash antes de abrir, no PowerShell:

```powershell
Get-FileHash .\TechInfoCare-4.0.0-Setup.exe -Algorithm SHA256
```

e compare com a linha do mesmo arquivo no `SHA256SUMS.txt`. Divergiu, não abra: baixe de novo desta página.

## O que tem

- **123 itens** em 12 páginas, 53 ajustes do Windows com desfazer, 3 perfis (Casa, Técnico e Servidor somente leitura, forçado no Windows Server), 3 idiomas (português, inglês e espanhol) e suíte automatizada de 273/273 testes.
- **Diagnóstico de verdade:** auditoria por faixa de risco e auditoria pro (exclusões do Defender, portas, firewall, Entra ID/domínio, BitLocker, certificados, autoruns), inicialização lenta, Modo Bancada somente leitura.
- **Office e nuvem:** auditoria e erros do Office, cache, reparo oficial, análise e correção de OST/PST, complementos do Outlook, OneDrive e cache do Teams.
- **Relatório e laudo em PDF** com a marca, mascarados por padrão e prontos para enviar; inventário em JSON e CSV para GLPI ou planilha.
- **Privacidade:** nada é enviado para fora, sem conta e sem telemetria. Relatório mascarado por padrão; senha de Wi-Fi e chave do BitLocker nunca vão para arquivo em texto puro.
- **Nada se atualiza sozinho:** a atualização do próprio TechInfoCare só consulta o GitHub quando você clica, e só instala com o hash conferido.

## Requisitos

- Windows 10 ou 11, 64 bits, com o Windows PowerShell 5.1 que já vem no Windows.
- Administrador para instalar e para as ações que mexem no sistema; o perfil Servidor é somente leitura.
- Internet só para o que você pedir: instalar programas pelo winget, testar a velocidade e buscar atualização ao clicar.

## O que esta versão não promete

- Assinatura digital com certificado próprio não elimina o aviso do SmartScreen em máquinas de terceiros até haver reputação; confira o hash publicado.
- Número de velocidade de internet e de disco é medição da hora, não promessa da operadora nem do fabricante.
- Em servidor de verdade, use primeiro em VM ou laboratório: o perfil Servidor recusa mudanças, mas a primeira prova é sua.

## Licença e crédito

GNU GPL, versão 3 somente. O TechInfoCare é baseado no [WinForge](https://github.com/guilhermehenn/winforge), de Guilherme Henn, com o crédito ao autor original mantido. A marca TechInfoCare e 2HBorges é de Paulo Roberto de Souza Borges; a GPL cobre o código, não a marca. O código-fonte completo está neste repositório, na mesma licença.
