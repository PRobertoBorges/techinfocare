<p align="center">
  <img src="assets/WinForge.svg" width="96" height="96" alt="Icono de WinForge: un yunque blanco con la cara naranja">
</p>

# WinForge

[![Licencia GPLv3](https://img.shields.io/badge/licencia-GPLv3-blue)](LICENSE)
[![Windows 10 y 11](https://img.shields.io/badge/Windows-10%20%7C%2011-0078D4)](#requisitos)
[![Windows PowerShell 5.1](https://img.shields.io/badge/PowerShell-5.1-5391FE)](#requisitos)

[English](README.md) · [Português](README.pt-BR.md) · **Español**

WinForge es un programa gratuito y de código abierto para cuidar Windows 10 y 11 en un solo lugar. Limpia, repara, actualiza y avisa antes del problema, en una ventana sencilla o, si lo prefieres, en un menú en el terminal. Pregunta antes de lo que tiene peso y guarda cómo estaban las cosas, para que puedas volver atrás.

> **TechInfoCare 4 en construcción:** este repositorio es un fork de WinForge 6.0.1 (© 2026 Guilherme Henn, GNU GPL v3), modificado según el [CHANGELOG](CHANGELOG.md) (en portugués). No es la versión oficial del autor y aún no tiene descarga propia: el programa no se actualiza solo, no descarga catálogo y no apunta al sitio del autor. Para actualizar una copia instalada, abre **WinForge-Setup.cmd** de la carpeta de la versión nueva.

<p align="center">
  <img src="docs/images/inicio-es.png" width="820" alt="La pantalla Inicio de WinForge, con la nota de salud del PC y los botones Revisar el PC y Optimizar">
</p>

## Por qué WinForge

- **Todo en un solo lugar:** limpieza, reparación de Windows, actualizaciones, red, seguridad, programas y ajustes, en cuatro grupos: Cuidar, Reparar, Proteger y Configurar.
- **Sin sustos:** lo que borra o toca a fondo el sistema pregunta antes. Cada ajuste guarda el valor original, y **Optimizar** crea un punto de restauración antes de actualizar o reparar Windows.
- **Avisa antes del problema:** un icono junto al reloj, opcional, avisa cuando el disco se llena o da señales de falla, la protección se desactiva o falta mantenimiento.
- **Usa las herramientas de Windows:** Windows Update, Microsoft Defender, DISM, SFC, CHKDSK y winget, sin "aceleradores" de otras empresas.
- **Tus datos se quedan en tu PC:** sin cuenta y sin telemetría.

## Empezar

1. Descarga **WinForge.zip** y extrae la carpeta completa (clic derecho > **Extraer todo**).
2. Abre **WinForge-Setup.cmd** y acepta el aviso de administrador de Windows. WinForge queda en el menú Inicio y en **Configuración > Aplicaciones**.
3. Abre WinForge. En el **Inicio**, la nota de salud dice cómo está el PC, y dos botones se encargan del resto:
   - **Revisar el PC** revisa el PC en 10 pasos y corrige con un clic lo que es seguro;
   - **Optimizar** tiene tres niveles: la optimización rápida, en minutos y sin preguntas; la recomendada, para cada mes; y la completa, que también repara Windows y el disco (puede tardar más de una hora). Las preguntas vienen al principio y después sigue solo.

¿Prefieres no instalarlo? Abre **WinForge.cmd** directamente desde la carpeta extraída.

## Lo que hace

| Grupo | Páginas | Por ejemplo |
|---|---|---|
| **Cuidar** | Mantenimiento, Limpieza, Rendimiento | Limpieza rápida, análisis del espacio, archivos duplicados, lo que se abre con Windows, mantenimiento programado |
| **Reparar** | Reparación, Diagnóstico, Red | Reparar Windows (DISM y SFC), buscar errores en el disco (CHKDSK), pantallas azules con la causa probable, prueba de memoria, salud de los discos, reparación de la red, la impresión atascada |
| **Proteger** | Seguridad, Actualizaciones | Estado de la protección, auditoría de seguridad, clave de recuperación de BitLocker, actualizaciones de Windows, controladores y programas |
| **Configurar** | Programas, Ajustes de Windows, Personalización | Instalar y desinstalar programas, copia antes de formatear, 53 ajustes de Windows con perfiles listos |

Y además:

- **Monitor en la bandeja** (opcional): avisa antes del problema, y el clic en el aviso abre la acción correcta.
- **Historial de cambios** (en Mantenimiento): lo que WinForge cambió en el PC, con la opción de deshacer lo que tiene vuelta atrás.
- **Tres idiomas:** portugués, inglés y español, siguiendo el idioma de Windows (se elige en **Acerca de WinForge > Idioma**).

## Requisitos

- Windows 10 u 11, con el Windows PowerShell 5.1 que ya trae.
- Permisos de administrador para buena parte de las acciones. WinForge los pide al abrir; sin ellos, se abre igual y los vuelve a pedir cuando una acción los necesita.
- El Instalador de aplicación (winget) para instalar, actualizar y desinstalar programas. Viene con Windows; si falta, WinForge ofrece repararlo.
- Internet solo para lo que depende de ella: las actualizaciones de Windows y de los programas, las pruebas de red y lo que pidas.

## Seguridad y privacidad

> [!IMPORTANT]
> Los scripts no tienen firma digital, y Windows puede avisar al abrirlos. Usa solo una copia de una fuente en la que confíes y, si hay un SHA-256 publicado para ella, comprueba el zip en PowerShell: el resultado debe ser igual al publicado.
>
> ```powershell
> Get-FileHash .\WinForge.zip -Algorithm SHA256
> ```

- **No se envía nada de tu PC.** El programa no busca una versión nueva ni descarga catálogo: la lista de programas y las fechas de soporte de Windows vienen integradas. Solo se conecta a internet en las pruebas de red que pides (velocidad, conectividad e IP pública). Lo demás pasa por las herramientas de Windows y de cada programa: Windows Update, Microsoft Defender, winget, Microsoft Store y los actualizadores de los navegadores.
- **No todo tiene vuelta atrás:** lo que la limpieza borra y los programas desinstalados no vuelven por WinForge. Por eso pregunta antes.
- **Los datos de WinForge** (registros, informes e historiales) se guardan en `%LOCALAPPDATA%\WinForge`. La copia antes de formatear no copia tus archivos personales ni las redes Wi-Fi (las contraseñas no se guardan). Una copia antigua con la carpeta `wifi` puede tener contraseñas en texto: protégela. La clave de recuperación de BitLocker se muestra solo en pantalla, nunca se guarda en un archivo.

## Actualizar y desinstalar

- **Actualizar:** no hay actualización automática. Consigue la versión nueva, extrae la carpeta completa y abre su **WinForge-Setup.cmd**: actualiza la instalación guardando los archivos anteriores para volver atrás si algo falla. Si un intercambio de archivos se detiene a mitad de camino, el programa avisa y pide ejecutar ese instalador desde una copia completa: nada se ejecuta solo desde la marca del intercambio.
- **Desinstalar:** desde **Configuración > Aplicaciones**, o abriendo **WinForge-Setup.cmd** en la carpeta instalada. Pregunta si también borra los datos de `%LOCALAPPDATA%\WinForge`. Los ajustes de Windows se quedan como están: para volver a como estaban, usa antes **Ajustes de Windows > Deshacer ajustes de WinForge**.

## Línea de comandos

```powershell
.\WinForge-Console.cmd                      # menú en el terminal
.\WinForge-Console.cmd -Action Check -Json  # revisión rápida, en JSON
.\WinForge-Console.cmd -Action Report       # informe HTML y de texto
.\WinForge-Console.cmd -Language es         # pt, en o es
```

La revisión rápida no pide permisos de administrador y da el resultado en el código de salida: 0 todo al día, 1 puntos de atención, 2 algo crítico, 3 no se pudo evaluar.

## Preguntas frecuentes

<details>
<summary><strong>¿WinForge hace el PC más rápido?</strong></summary>

Quita lo que pesa sin necesidad (archivos temporales, lo que se abre con Windows, programas que pesan ahora), repara Windows y mantiene todo al día. No promete una cifra de velocidad: la mejora depende de cómo estaba el PC.
</details>

<details>
<summary><strong>¿Sustituye al antivirus?</strong></summary>

No. La seguridad de WinForge usa el Microsoft Defender del propio Windows: revisa la protección, actualiza las firmas y hace el análisis. Con otro antivirus instalado, las acciones de Defender quedan fuera.
</details>

<details>
<summary><strong>Cambió algo que no quería. ¿Cómo vuelvo atrás?</strong></summary>

En **Mantenimiento > Historial de cambios**, cada cambio que tiene vuelta atrás tiene su opción de deshacer. Para todos los ajustes de Windows a la vez, **Ajustes de Windows > Deshacer ajustes de WinForge**. Y el punto de restauración que Optimizar crea (en los niveles recomendado y completo) devuelve el sistema con Restaurar sistema de Windows.
</details>

<details>
<summary><strong>¿Funciona sin internet?</strong></summary>

La limpieza, el diagnóstico, los ajustes y buena parte de las reparaciones, sí. Las actualizaciones de Windows y de los programas y las pruebas de red necesitan internet.
</details>

<details>
<summary><strong>¿Por qué pide permisos de administrador?</strong></summary>

Reparar Windows, instalar actualizaciones y cambiar ajustes del sistema los necesitan. Si los rechazas, WinForge se abre igual, y las acciones que los necesitan muestran el escudo y los vuelven a pedir.
</details>

## Ayuda

¿Tienes una duda o encontraste un problema? Usa las Discussions y los issues de **este repositorio**. Para ayudar a investigar un problema, incluye:

- La versión de WinForge y la versión y compilación de Windows.
- La interfaz utilizada: ventana o terminal.
- La función ejecutada y los pasos para reproducir el problema.
- El resultado esperado y lo que ocurrió.
- El mensaje de error completo o una captura de pantalla.

**Acerca de WinForge > Paquete de soporte** reúne los registros, la revisión rápida y el último informe en un zip. Antes de compartir registros, informes o el paquete, revisa su contenido y elimina la información personal.

**¿Encontraste un fallo de seguridad?** No abras un issue público: sigue la [política de seguridad](.github/SECURITY.md) de este repositorio y usa **Report a vulnerability**, que solo ve el mantenedor de este fork.

## Para desarrolladores

- [Documentación técnica (en portugués)](docs/documentacao-tecnica.md): cómo está hecho el programa, dónde está cada cosa y cómo cambiar el código. Quien llega ahora empieza por "Comece por aqui" (empieza aquí).
- [Índice de la documentación (en portugués)](docs/README.md): el mapa de funciones y la documentación técnica.
- `modules/`: las funciones; `gui/`: la ventana; `lang/`: las traducciones (gettext); `tools/`: firma, el zip de la versión, traducciones y el Brand Kit; `brand/`: la marca.
- [Qué cambió en cada versión (en portugués)](CHANGELOG.md), incluidos los cambios de este fork respecto a WinForge 6.0.1.

## Licencia

[GNU GPL, solo versión 3](LICENSE) · © 2026 Guilherme Henn, autor del WinForge original. Este fork mantiene la misma licencia; los cambios están marcados en el [CHANGELOG](CHANGELOG.md).
