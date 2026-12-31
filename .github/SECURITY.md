# Política de segurança · Security policy · Política de seguridad — TechInfoCare

[Português](#português) · [English](#english) · [Español](#español)

## Português

O **TechInfoCare**, da 2HBorges, está em desenvolvimento (versão 4, ainda não lançada). Esta política vale para este repositório e para as cópias dele.

### Versões que recebem correções

Só a versão mais recente do TechInfoCare recebe correções de segurança. Não há atualização automática nem atualizador embutido: atualizar é abrir o **TechInfoCare-Setup.cmd** da pasta da versão nova.

### Como relatar uma falha

Não abra uma issue pública para uma falha de segurança: ela fica visível para todos antes da correção.

1. Abra a aba **Security** deste repositório e clique em **Report a vulnerability**. O relato chega só ao mantenedor deste projeto.
2. Conte o que acontece, a versão do TechInfoCare, o perfil usado (Casa, Técnico ou Servidor), a versão e a build do Windows e os passos para reproduzir.
3. A primeira resposta vem pelo próprio relato, em até 7 dias. Combinamos juntos quando a falha pode ser divulgada, depois da correção.

### O que conta como falha de segurança

- Um jeito de fazer o TechInfoCare rodar código que não é dele, ou com mais permissão do que deveria.
- Um jeito de mudar algo no perfil Servidor, que é somente leitura, ou de pular a confirmação explícita do perfil Técnico e a aprovação do plano do Otimizar.
- Um jeito de fazer o instalador local gravar arquivos diferentes dos da cópia aberta.
- Dados do PC (senhas, chaves, arquivos) gravados ou enviados para onde não deveriam — senha e chave não podem ir para arquivo em texto puro nem para o log.

O aviso do Windows ao abrir scripts sem assinatura digital é conhecido e está no README.

## English

**TechInfoCare**, by 2HBorges, is in development (version 4, not released yet). This policy covers this repository and copies of it.

### Supported versions

Only the latest TechInfoCare version receives security fixes. There is no automatic update and no built-in updater: to update, open **TechInfoCare-Setup.cmd** from the new version's folder.

### Reporting a vulnerability

Please don't open a public issue for a security problem.

1. Open this repository's **Security** tab and click **Report a vulnerability**. Only this project's maintainer sees the report.
2. Describe what happens, the TechInfoCare version, the profile used (Home, Technician or Server), the Windows version and build, and the steps to reproduce.
3. You'll get a first reply in the report itself within 7 days. We'll agree on when to disclose it, after the fix.

### What counts as a security issue

- A way to make TechInfoCare run code that isn't its own, or with more permission than it should have.
- A way to change something in the Server profile, which is read-only, or to skip the Technician profile's explicit confirmation and the Optimize plan approval.
- A way to make the local installer write files other than those in the opened copy.
- PC data (passwords, keys, files) saved or sent where it shouldn't be — passwords and keys must never go to a plain-text file or to the log.

The Windows warning about scripts without a digital signature is known and covered in the README.

## Español

**TechInfoCare**, de 2HBorges, está en desarrollo (versión 4, aún no lanzada). Esta política vale para este repositorio y sus copias.

Solo la versión más reciente de TechInfoCare recibe correcciones de seguridad. No hay actualización automática ni actualizador integrado: actualizar es abrir **TechInfoCare-Setup.cmd** desde la carpeta de la versión nueva. No abras un issue público: usa **Report a vulnerability** en la pestaña **Security** de este repositorio, indicando la versión de TechInfoCare, el perfil usado (Casa, Técnico o Servidor), la versión y compilación de Windows y los pasos para reproducirlo. La primera respuesta llega en un plazo de 7 días.
