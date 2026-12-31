<p align="center">
  <img src="brand/logo/assinatura-fundo-claro.svg" width="360" alt="TechInfoCare, de 2HBorges">
</p>

# TechInfoCare

**De 2HBorges** · Icono del programa: [`assets/TechInfoCare.svg`](assets/TechInfoCare.svg)

[![Licencia GPL-3.0-only](https://img.shields.io/badge/licencia-GPL--3.0--only-blue)](LICENSE)
[![Windows 10 y 11](https://img.shields.io/badge/Windows-10%20%7C%2011-0078D4)](#requisitos)
[![Windows PowerShell 5.1](https://img.shields.io/badge/PowerShell-5.1-5391FE)](#requisitos)

[English](README.md) · [Português](README.pt-BR.md) · **Español**

**TechInfoCare** es un programa gratuito y de código abierto de **2HBorges** para cuidar Windows 10 y 11 en un solo lugar. Limpia, repara, actualiza y avisa antes del problema, en una ventana sencilla o, si lo prefieres, en un menú en el terminal. Pregunta antes de lo que tiene peso, muestra el plan antes de ejecutarlo y guarda cómo estaban las cosas, para que puedas volver atrás.

> [!NOTE]
> **TechInfoCare 4 está en desarrollo — aún no se ha lanzado.** Por ahora no hay descarga ni página del producto en línea. La dirección del proyecto es [github.com/PRobertoBorges/techinfocare](https://github.com/PRobertoBorges/techinfocare) (renombrado del repositorio previsto al cerrar esta versión) y la marca 2HBorges está en [2hborges.uk](https://2hborges.uk). El programa no se actualiza solo, no descarga catálogo y no apunta al sitio del autor original.

La identidad visual es el logo **17B — Varredura Vital**, en azul marino `#0B2B4B` y verde azulado (teal) `#0E9C8C`.

## Por qué TechInfoCare

- **Todo en un solo lugar:** limpieza, reparación de Windows, actualizaciones, red, seguridad, programas y ajustes, en cuatro grupos: Cuidar, Reparar, Proteger y Configurar.
- **Plan aprobable:** **Optimizar** muestra el plan punto por punto — qué hace cada paso, su riesgo y si se puede deshacer — antes de ejecutarlo. Marcas y desmarcas; sin tu aprobación, nada se ejecuta. Vale para los tres niveles, incluido el rápido, que también crea un punto de restauración.
- **Auditoría y Modo Banco, solo lectura:** en **Reparar > Diagnóstico**, la auditoría por nivel de riesgo (Crítico a OK) y el banco — programas desactualizados solo listados, vista previa de limpieza solo con totales — muestran el estado del PC sin cambiar nada. Corregir es un segundo paso, con plan aprobable punto por punto.
- **Informe listo para enviar:** el informe y el paquete de soporte salen enmascarados por defecto, sin nombre de usuario ni del PC, rutas, IP/MAC, series ni correos; contraseñas y claves nunca entran.
- **Sin sustos:** lo que borra o toca a fondo el sistema pregunta antes. Cada ajuste guarda el valor original.
- **Avisa antes del problema:** un icono junto al reloj, opcional, avisa cuando el disco se llena o da señales de falla, la protección se desactiva o falta mantenimiento.
- **Usa las herramientas de Windows:** Windows Update, Microsoft Defender, DISM, SFC, CHKDSK y winget, sin "aceleradores" de otras empresas.
- **Contraseñas nunca en texto plano:** la copia antes de formatear no guarda contraseñas de Wi-Fi, y la clave de recuperación de BitLocker se muestra solo en pantalla, nunca en un archivo ni en el registro.
- **Tus datos se quedan en tu PC:** sin cuenta y sin telemetría.

## Perfiles: Casa, Técnico y Servidor

El mismo programa se comporta según quién lo usa:

| Perfil | Para quién | Cómo se comporta |
|---|---|---|
| **Casa** | Uso doméstico | El flujo guiado de siempre, con las preguntas en palabras sencillas. Es el predeterminado. |
| **Técnico** (`Tecnico`) | Quien cuida los PC de otras personas | Todo cambio pide confirmación explícita en pantalla o en la consola (el predeterminado es **No**) y queda registrado. Aprobar el plan de Optimizar es esa confirmación. |
| **Servidor** (`Servidor`) | Windows Server | **Solo lectura.** Cualquier cambio es rechazado por el núcleo del programa antes de ejecutarse — no es solo un botón oculto. En Windows Server este perfil es forzado, sin monitor en la bandeja, sin tarea mensual, sin elevación automática y sin mostrar contraseña de Wi-Fi ni clave de BitLocker. |

La elección se guarda en las preferencias y puede indicarse al abrir: `-Profile Casa`, `-Profile Tecnico` o `-Profile Servidor` (en la ventana y en la consola). En Windows Server, la sesión es Servidor aunque haya otra elección guardada.

## Abrir e instalar

Mientras la versión 4 está en desarrollo, el camino es una copia de este repositorio (o, cuando haya un paquete publicado, su carpeta extraída):

1. Abre **TechInfoCare.cmd** desde la carpeta para usarlo sin instalar, o **TechInfoCare-Console.cmd** para el menú en el terminal.
2. Para instalarlo, abre **TechInfoCare-Setup.cmd** y acepta el aviso de administrador de Windows. TechInfoCare va a `Program Files\TechInfoCare`, con el acceso directo **TechInfoCare.lnk** en el menú Inicio y la entrada **TechInfoCare** en **Configuración > Aplicaciones**.
3. En el **Inicio**, la nota de salud dice cómo está el PC, y dos botones se encargan del resto:
   - **Revisar el PC** revisa el PC en 10 pasos y corrige con un clic lo que es seguro;
   - **Optimizar** tiene tres niveles: el rápido, en minutos; el recomendado, para cada mes; y el completo, que también repara Windows y el disco (puede tardar más de una hora). En los tres, apruebas el plan antes de que se ejecute cualquier paso.

**¿Vienes del WinForge original?** TechInfoCare convive con él: instalación, acceso directo, monitor, tarea mensual y datos son separados. Los datos se guardan en `%LOCALAPPDATA%\TechInfoCare`; en la primera apertura, lo que haya en `%LOCALAPPDATA%\WinForge` se **copia** a la carpeta nueva, sin borrar la antigua.

## Lo que hace

| Grupo | Páginas | Por ejemplo |
|---|---|---|
| **Cuidar** | Mantenimiento, Limpieza, Rendimiento | Limpieza rápida, análisis del espacio, archivos duplicados, lo que se abre con Windows, mantenimiento programado |
| **Reparar** | Reparación, Diagnóstico, Red | Reparar Windows (DISM y SFC), buscar errores en el disco (CHKDSK), pantallas azules con la causa probable, prueba de memoria, salud de los discos, reparación de la red, la impresión atascada |
| **Proteger** | Seguridad, Actualizaciones | Estado de la protección, auditoría de seguridad, clave de recuperación de BitLocker (solo en pantalla), actualizaciones de Windows, controladores y programas |
| **Configurar** | Programas, Ajustes de Windows, Personalización | Instalar y desinstalar programas, copia antes de formatear (sin contraseñas), 53 ajustes de Windows con perfiles listos |

Y además:

- **Monitor en la bandeja** (opcional, perfiles Casa y Técnico): avisa antes del problema, y el clic en el aviso abre la acción correcta. Se abre con Windows mediante la entrada `TechInfoCare Monitor`.
- **Mantenimiento programado** (opcional): una limpieza ligera y un informe cada mes, mediante la tarea `\TechInfoCare\Manutencao-Mensal`.
- **Historial de cambios** (en Mantenimiento): lo que TechInfoCare cambió en el PC, con la opción de deshacer lo que tiene vuelta atrás.
- **Tres idiomas:** portugués, inglés y español, siguiendo el idioma de Windows (se elige en **Acerca de TechInfoCare > Idioma**).

## Requisitos

- Windows 10 u 11, con el Windows PowerShell 5.1 que ya trae. En Windows Server, el perfil Servidor es solo lectura.
- Permisos de administrador para buena parte de las acciones que cambian cosas. TechInfoCare los pide al abrir (excepto en el perfil Servidor); sin ellos, se abre igual y los vuelve a pedir cuando una acción los necesita.
- El Instalador de aplicación (winget) para instalar, actualizar y desinstalar programas. Viene con Windows; si falta, TechInfoCare ofrece repararlo.
- Internet solo para lo que depende de ella: las actualizaciones de Windows y de los programas, las pruebas de red y lo que pidas.

## Seguridad y privacidad

> [!IMPORTANT]
> Los scripts no tienen firma digital, y Windows puede avisar al abrirlos. Usa solo una copia de una fuente en la que confíes y, cuando haya un paquete publicado con SHA-256, comprueba el zip en PowerShell: el resultado debe ser igual al publicado.
>
> ```powershell
> Get-FileHash .\TechInfoCare.zip -Algorithm SHA256
> ```

- **No se envía nada de tu PC.** No hay actualizador automático ni descarga de catálogo: la lista de programas y las fechas de soporte de Windows vienen integradas. Solo se conecta a internet en las pruebas de red que pides (velocidad, conectividad e IP pública). Lo demás pasa por las herramientas de Windows y de cada programa: Windows Update, Microsoft Defender, winget, Microsoft Store y los actualizadores de los navegadores.
- **No todo tiene vuelta atrás:** lo que la limpieza borra y los programas desinstalados no vuelven por TechInfoCare. Por eso pregunta — y, en Optimizar, muestra el plan — antes.
- **Los datos de TechInfoCare** (registros, informes e historiales) se guardan en `%LOCALAPPDATA%\TechInfoCare`. La copia antes de formatear no copia tus archivos personales ni las redes Wi-Fi (las contraseñas no se guardan). Una copia antigua, de otro programa, con la carpeta `wifi` puede tener contraseñas en texto plano: protégela. La clave de recuperación de BitLocker se muestra solo en pantalla, nunca se guarda en un archivo.

## Actualizar y desinstalar

- **Actualizar:** no hay actualización automática. Con una copia de la versión nueva en la mano, extrae la carpeta completa y abre su **TechInfoCare-Setup.cmd**: actualiza la instalación en `Program Files\TechInfoCare` guardando los archivos anteriores para volver atrás si algo falla. Si un intercambio de archivos se detiene a mitad de camino, el programa avisa y pide ejecutar ese instalador desde una copia completa: nada se ejecuta solo desde la marca del intercambio.
- **Desinstalar:** desde **Configuración > Aplicaciones** (la entrada **TechInfoCare**), o abriendo **TechInfoCare-Setup.cmd** en la carpeta instalada. Pregunta si también borra los datos de `%LOCALAPPDATA%\TechInfoCare`. La instalación y los datos del WinForge original, si existen, no se tocan. Los ajustes de Windows se quedan como están: para volver a como estaban, usa antes **Ajustes de Windows > Deshacer ajustes de TechInfoCare**.

## Línea de comandos

```powershell
.\TechInfoCare-Console.cmd                      # menú en el terminal
.\TechInfoCare-Console.cmd -Action Check -Json  # revisión rápida, en JSON
.\TechInfoCare-Console.cmd -Action Report       # informe HTML y texto
.\TechInfoCare-Console.cmd -Profile Tecnico     # Casa, Tecnico o Servidor
.\TechInfoCare-Console.cmd -Language es         # pt, en o es
```

La revisión rápida no pide permisos de administrador y dice el resultado en el código de salida: 0 todo al día, 1 puntos de atención, 2 algo crítico, 3 no se pudo evaluar.

## Preguntas frecuentes

<details>
<summary><strong>¿TechInfoCare ya se ha lanzado? ¿Dónde lo descargo?</strong></summary>

Todavía no. La versión 4 está en desarrollo, sin descarga publicada y sin página del producto en línea. La dirección del proyecto es github.com/PRobertoBorges/techinfocare; cuando haya lanzamiento, aparecerá allí.
</details>

<details>
<summary><strong>¿TechInfoCare hace el PC más rápido?</strong></summary>

Quita lo que pesa sin necesidad (temporales, lo que se abre con Windows, programas pesando ahora), repara Windows y mantiene todo al día. No promete un número de velocidad: la ganancia depende de cómo estaba el PC.
</details>

<details>
<summary><strong>¿Sustituye al antivirus?</strong></summary>

No. La seguridad de TechInfoCare usa el Microsoft Defender del propio Windows: comprueba la protección, actualiza las firmas y ejecuta la revisión. Con otro antivirus instalado, las acciones de Defender quedan fuera.
</details>

<details>
<summary><strong>¿Puedo usarlo en un servidor?</strong></summary>

Puedes mirar, no tocar: en Windows Server el perfil Servidor es forzado y solo lectura. El diagnóstico, el informe y la revisión rápida funcionan; cualquier cambio se rechaza antes de ejecutarse.
</details>

<details>
<summary><strong>Cambió algo que yo no quería. ¿Cómo vuelvo?</strong></summary>

En **Mantenimiento > Historial de cambios**, cada cambio que tiene vuelta atrás tiene su deshacer. Para todos los ajustes de Windows de una vez, **Ajustes de Windows > Deshacer ajustes de TechInfoCare**. Y el punto de restauración de Optimizar devuelve el sistema mediante Restaurar sistema de Windows.
</details>

<details>
<summary><strong>¿Funciona sin internet?</strong></summary>

La limpieza, el diagnóstico, los ajustes y buena parte de las reparaciones, sí. Las actualizaciones de Windows y de los programas y las pruebas de red necesitan internet.
</details>

<details>
<summary><strong>¿Por qué pide permisos de administrador?</strong></summary>

Reparar Windows, instalar actualizaciones y cambiar ajustes del sistema los exigen. Si los rechazas, TechInfoCare se abre igual, y las acciones que los necesitan muestran el escudo y los vuelven a pedir. En el perfil Servidor no los pide: es solo lectura.
</details>

## Ayuda

¿Tienes una duda o encontraste un problema? Usa las Discussions y los issues de **este repositorio**. Para ayudar en el análisis de un problema, indica:

- La versión de TechInfoCare, el perfil usado (Casa, Técnico o Servidor) y la versión y compilación de Windows.
- La interfaz usada: ventana o terminal.
- La función ejecutada y los pasos para reproducir el problema.
- El resultado esperado y lo que ocurrió.
- El mensaje de error completo o una captura de pantalla.

**Acerca de TechInfoCare > Paquete de soporte** reúne los registros, la revisión rápida y el último informe en un zip. Antes de compartir registros, informes o el paquete, revisa el contenido y quita la información personal.

**¿Encontraste una falla de seguridad?** No abras un issue público: sigue la [política de seguridad](.github/SECURITY.md) de este repositorio y usa **Report a vulnerability**, que solo llega al mantenedor de este proyecto.

## Para quien desarrolla

- [Documentación técnica (en portugués)](docs/documentacao-tecnica.md): cómo está hecho el programa, dónde está cada cosa y cómo cambiar el código. Quien llega ahora empieza por "Comece por aqui".
- [Índice de la documentación (en portugués)](docs/README.md) y el [mapa de funcionalidades (en portugués)](docs/funcionalidades.md).
- Puntos de entrada: `TechInfoCare.cmd`, `TechInfoCare-Console.cmd` y `TechInfoCare-Setup.cmd` abren `TechInfoCare.Gui.ps1`, `TechInfoCare.Console.ps1` y `TechInfoCare.Setup.ps1`; el monitor es `TechInfoCare.Agent.ps1`.
- `modules/`: las funciones; `gui/`: la ventana; `lang/`: las traducciones (gettext); `tools/`: firma, el zip de la versión y traducciones; `brand/`: la marca; `assets/TechInfoCare.svg`: el icono.
- [Lo que cambió en cada versión (en portugués)](CHANGELOG.md), incluidos los cambios de este fork.

## Origen y licencia

TechInfoCare, de 2HBorges, es un fork de **WinForge** 6.0.1, de **Guilherme Henn** (© 2026), modificado según el [CHANGELOG](CHANGELOG.md) (en portugués). No es la versión oficial del autor original, y el crédito a él queda aquí, separado de la marca del producto.

Licencia: [GNU GPL, versión 3 solamente (GPL-3.0-only)](LICENSE), la misma del proyecto original, con el archivo [LICENSE](LICENSE) intacto.
