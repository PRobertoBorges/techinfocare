# Política de segurança · Security policy · Política de seguridad

[Português](#português) · [English](#english) · [Español](#español)

## Português

### Versões que recebem correções

Só a versão mais recente deste fork recebe correções de segurança. Não há atualização automática: atualize abrindo o **WinForge-Setup.cmd** da pasta da versão nova.

### Como relatar uma falha

Não abra uma issue pública para uma falha de segurança: ela fica visível para todos antes da correção.

1. Abra a aba **Security** deste repositório e clique em **Report a vulnerability**. O relato chega só ao mantenedor deste fork.
2. Conte o que acontece, a versão do WinForge, a versão e a build do Windows e os passos para reproduzir.
3. A primeira resposta vem pelo próprio relato, em até 7 dias. Combinamos juntos quando a falha pode ser divulgada, depois da correção.


### O que conta como falha de segurança

- Um jeito de fazer o WinForge rodar código que não é dele, ou com mais permissão do que deveria.
- Um jeito de fazer o instalador local gravar arquivos diferentes dos da cópia aberta.
- Dados do PC (senhas, chaves, arquivos) gravados ou enviados para onde não deveriam.

O aviso do Windows ao abrir scripts sem assinatura digital é conhecido e está no README.

## English

### Supported versions

Only the latest version of this fork receives security fixes. There is no automatic update: update by opening **WinForge-Setup.cmd** from the new version's folder.

### Reporting a vulnerability

Please don't open a public issue for a security problem.

1. Open this repository's **Security** tab and click **Report a vulnerability**. Only this fork's maintainer sees the report.
2. Describe what happens, the WinForge version, the Windows version and build, and the steps to reproduce.
3. You'll get a first reply in the report itself within 7 days. We'll agree on when to disclose it, after the fix.


### What counts as a security issue

- A way to make WinForge run code that isn't its own, or with more permission than it should have.
- A way to make the local installer write files other than those in the opened copy.
- PC data (passwords, keys, files) saved or sent where it shouldn't be.

The Windows warning about scripts without a digital signature is known and covered in the README.

## Español

Solo la versión más reciente de este fork recibe correcciones de seguridad. No hay actualización automática: actualiza abriendo **WinForge-Setup.cmd** de la carpeta de la versión nueva. No abras un issue público: usa **Report a vulnerability** en la pestaña **Security** de este repositorio. La primera respuesta llega en un plazo de 7 días.
