# Como contribuir · Contributing — TechInfoCare

[Português](#português) · [English](#english)

O **TechInfoCare**, da 2HBorges, está em desenvolvimento (versão 4, ainda não lançada). O endereço do projeto é github.com/PRobertoBorges/techinfocare, com a renomeação do repositório prevista no fechamento da versão.

## Português

- **Tem uma dúvida?** Pergunte nas Discussions deste repositório.
- **Achou um problema?** Abra uma issue pelo formulário **Problema**.
- **Tem uma ideia?** Use o formulário **Sugestão**.
- **Achou uma falha de segurança?** Não abra uma issue pública: siga a [política de segurança](SECURITY.md).

### Código

Pull requests são bem-vindos. Para uma mudança grande, abra uma issue antes, para combinarmos o caminho.

Antes de mandar um pull request, siga a seção "Antes de mandar uma mudança" da [documentação técnica](../docs/documentacao-tecnica.md): o código roda no Windows PowerShell 5.1, os scripts ficam em UTF-8 com BOM e CRLF, e os textos novos são traduzidos para inglês e espanhol.

Pontos de entrada e nomes atuais: `TechInfoCare.cmd`, `TechInfoCare-Console.cmd` e `TechInfoCare-Setup.cmd` abrem `TechInfoCare.Gui.ps1`, `TechInfoCare.Console.ps1` e `TechInfoCare.Setup.ps1`; o monitor é o `TechInfoCare.Agent.ps1`. Os testes ficam em `tests/TechInfoCare.*.Tests.ps1` e `tests/TechInfoCare.Windows.ps1`, e o modelo de tradução é o `tools/TechInfoCare.pot`.

**Marca e nomes internos:** tudo o que a pessoa vê é TechInfoCare, da 2HBorges. As funções internas mantêm o prefixo `WinForge` (por exemplo, `Get-WinForgeText`) de propósito, para sincronizar com o projeto original sem renomear o código inteiro — não renomeie funções internas num pull request de marca. O crédito ao autor original e a licença ficam separados, no README e no arquivo LICENSE.

Ao contribuir, você concorda que sua contribuição seja distribuída sob a licença do projeto, a GNU GPL, versão 3 somente (GPL-3.0-only).

## English

**TechInfoCare**, by 2HBorges, is in development (version 4, not released yet). The project address is github.com/PRobertoBorges/techinfocare, with the repository rename planned when this version closes.

- **Have a question?** Ask in this repository's Discussions.
- **Found a bug?** Open an issue with the **Problema / Bug** form.
- **Have an idea?** Use the **Sugestão / Feature request** form.
- **Found a security issue?** Don't open a public issue: follow the [security policy](SECURITY.md).

Pull requests are welcome. For a large change, open an issue first so we can agree on the approach.

Before sending a pull request, follow "Antes de mandar uma mudança" in the technical documentation (in Portuguese): code must run on Windows PowerShell 5.1, scripts are UTF-8 with BOM and CRLF, and new UI text is translated into English and Spanish.

Entry points and current names: `TechInfoCare.cmd`, `TechInfoCare-Console.cmd` and `TechInfoCare-Setup.cmd` open `TechInfoCare.Gui.ps1`, `TechInfoCare.Console.ps1` and `TechInfoCare.Setup.ps1`; the monitor is `TechInfoCare.Agent.ps1`. Tests live in `tests/TechInfoCare.*.Tests.ps1` and `tests/TechInfoCare.Windows.ps1`, and the translation template is `tools/TechInfoCare.pot`.

**Brand and internal names:** everything the user sees is TechInfoCare, by 2HBorges. Internal functions keep the `WinForge` prefix (for example, `Get-WinForgeText`) on purpose, to stay in sync with the original project without renaming the whole codebase — do not rename internal functions in a branding pull request. The credit to the original author and the license stay separate, in the README and the LICENSE file.

By contributing, you agree that your contribution is distributed under the project's license, GNU GPL version 3 only (GPL-3.0-only).
