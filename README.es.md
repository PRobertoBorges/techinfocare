<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="brand/logo/assinatura-fundo-escuro.svg">
    <source media="(prefers-color-scheme: light)" srcset="brand/logo/assinatura-fundo-claro.svg">
    <img src="brand/logo/assinatura-fundo-claro.svg" width="420" alt="TechInfoCare, de 2HBorges">
  </picture>
</p>

<p align="center">
  <img src="https://img.shields.io/badge/versi%C3%B3n-4.0.0-0E9C8C" alt="Versión 4.0.0">
  <a href="LICENSE"><img src="https://img.shields.io/badge/licencia-GPL--3.0--only-0B2B4B" alt="Licencia GPLv3"></a>
  <a href="#requisitos"><img src="https://img.shields.io/badge/Windows-10%20%7C%2011-0078D4" alt="Windows 10 y 11"></a>
  <a href="#requisitos"><img src="https://img.shields.io/badge/PowerShell-5.1-5391FE" alt="Windows PowerShell 5.1"></a>
  <a href="#para-quien-desarrolla"><img src="https://img.shields.io/badge/pruebas-273%2F273-0E9C8C" alt="Pruebas 273 de 273"></a>
  <img src="https://img.shields.io/badge/idioma-pt--BR%20primero-0B2B4B" alt="Portugués de Brasil primero">
</p>

<p align="center"><a href="README.md">Português</a> · <a href="README.en.md">English</a> · <strong>Español</strong></p>

# TechInfoCare

El **TechInfoCare**, de **2HBorges**, cuida Windows 10 y 11 en un solo lugar: limpia, repara, audita y avisa antes del problema. Muestra el plan antes de ejecutar, pregunta antes de lo que pesa y guarda cómo estaban las cosas para poder volver atrás.

> [!NOTE]
> **Versión 4.0.0.** Descarga en la [release v4.0.0](https://github.com/PRobertoBorges/techinfocare/releases/tag/v4.0.0): `TechInfoCare-4.0.0-Setup.exe`, `TechInfoCare-4.0.0.zip` y `SHA256SUMS.txt` para verificar el hash antes de abrir. El proyecto vive en [github.com/PRobertoBorges/techinfocare](https://github.com/PRobertoBorges/techinfocare) y la marca 2HBorges en [2hborges.uk](https://2hborges.uk). Nada se actualiza solo y no se descarga ningún catálogo: buscar una versión nueva del TechInfoCare solo consulta GitHub cuando haces clic, con el hash verificado antes de cambiar cualquier archivo.

## En números

| | |
|---|---|
| **123 elementos** en 12 páginas | 104 funciones propias y 19 accesos a herramientas de Windows |
| **53 ajustes** de Windows | En 10 grupos, cada uno guardando el valor original para deshacer |
| **3 perfiles** | Casa, Técnico y Servidor (solo lectura, forzado en Windows Server) |
| **3 idiomas** | Portugués, inglés y español, siguiendo el idioma de Windows |
| **273 pruebas** automatizadas | Suite Pester completa en verde en cada lote |
| **Costo cero** | Sin cuenta, sin telemetría, sin servicio pago |

## Qué hace

| Área | Destacado |
|---|---|
| **Cuidar** — Mantenimiento, Limpieza, Rendimiento | Revisar el PC en 10 pasos, Optimizar con plan aprobable elemento a elemento en los tres niveles, limpieza con vista previa, espacio y duplicados, inicio con Windows, mantenimiento programado opcional |
| **Reparar** — Reparación, Diagnóstico, Red | DISM y SFC, CHKDSK, pantallas azules con causa probable, memoria, salud y velocidad de discos, reparación de red, velocidad de internet con latencia y jitter |
| **Diagnóstico de verdad** | Auditoría por nivel de riesgo (Crítico a OK) y auditoría pro: exclusiones de Defender, puertos abiertos, reglas de entrada del firewall, Entra ID/dominio, BitLocker, certificados con alerta de vencimiento, autoruns con firma verificada, inicio lento con quién lo retrasó |
| **Office y nube** | Auditoría de Office (versión, canal con nombre, activación sin leer claves), errores recientes, caché, reparación oficial rápida/completa, análisis y corrección de OST/PST, complementos de Outlook, estado de OneDrive y caché de Teams |
| **Modo Banco** | Una pantalla de solo lectura con la auditoría resumida, programas desactualizados solo listados, vista previa de limpieza solo con totales y plan aprobable; foto enmascarada para comparar antes y después |
| **Informes** | Informe y dictamen en PDF con la marca, enmascarados por defecto y listos para enviar; inventario exportable en JSON y CSV para GLPI o planilla |
| **Proteger** — Seguridad, Actualizaciones | Estado de la protección, clave de BitLocker solo en pantalla, actualizaciones de Windows, controladores y programas con elección elemento a elemento |
| **Configurar** — Programas, Ajustes, Personalización | Instalar y desinstalar con winget, copia antes de formatear sin contraseñas, 53 ajustes con deshacer |

## Perfiles: Casa, Técnico y Servidor

| Perfil | Para quién | Comportamiento |
|---|---|---|
| **Casa** | Uso doméstico | Flujo guiado, preguntas en palabras simples. Es el predeterminado. |
| **Técnico** (`Tecnico`) | Quien cuida PCs de otras personas | Cada cambio pide confirmación explícita (predeterminado **No**) y queda registrado. |
| **Servidor** | Windows Server | **Solo lectura, forzado.** Cualquier cambio es rechazado por el núcleo antes de ejecutarse, sin monitor, sin tarea mensual y sin elevación automática. |

La elección queda en las preferencias o al abrir: `-Profile Casa`, `-Profile Tecnico` o `-Profile Servidor`, en la ventana y en la consola.

## Privacidad

- **Informe enmascarado por defecto:** sin nombre de usuario ni del PC, rutas, IP/MAC, series ni correos. Incluir algo es elección por categoría, registrada sin los valores. En el perfil Servidor, siempre enmascarado.
- **El secreto nunca entra:** la contraseña Wi-Fi no va a copias ni informes, y la clave de recuperación de BitLocker aparece solo en pantalla, nunca en archivo o registro.
- **No se envía nada:** sin cuenta y sin telemetría. Internet solo para lo que pides: actualizaciones, pruebas de red y la consulta de versión al hacer clic.

## Abrir e instalar en 3 pasos

Descarga el instalador o el ZIP de la [release v4.0.0](https://github.com/PRobertoBorges/techinfocare/releases/tag/v4.0.0), verifica el SHA-256 y sigue los pasos. Desde una copia de este repositorio también funciona:

1. **Abrir sin instalar:** `TechInfoCare.cmd` para la ventana o `TechInfoCare-Console.cmd` para el menú en terminal.
2. **Instalar:** `TechInfoCare-Setup.cmd`, acepta el pedido de Administrador, elige la carpeta (predeterminada `Program Files\TechInfoCare`) y qué nace activado: acceso directo sí, monitor y mantenimiento mensual desmarcados, tú decides.
3. **Usar:** en **Inicio**, la nota de salud muestra cómo está el PC; **Revisar el PC** revisa y corrige lo seguro, **Optimizar** muestra el plan antes de que corra cualquier paso. Actualizar después es ejecutar el instalador de la copia nueva, o **Acerca de > Actualizar TechInfoCare**. Desinstalar es por **Configuración > Aplicaciones**.

¿Vienes del WinForge original? Conviven: instalación, acceso, monitor, tarea y datos separados, con los datos antiguos copiados sin borrar la carpeta original.

## Requisitos

- Windows 10 u 11 con el Windows PowerShell 5.1 que ya trae. En Windows Server, perfil Servidor de solo lectura.
- Administrador para buena parte de los cambios. Sin él el programa abre igual y lo pide de nuevo cuando una acción lo necesita; en Servidor, nunca lo pide.
- winget (Instalador de aplicaciones) para programas; si falta, el TechInfoCare ofrece repararlo.
- Internet solo para lo que depende de ella.

> [!IMPORTANT]
> Verifica el SHA-256 de la descarga antes de abrir y compáralo con el `SHA256SUMS.txt` de la release: `Get-FileHash .\TechInfoCare-4.0.0.zip -Algorithm SHA256`. La firma con certificado propio no elimina el aviso de SmartScreen en máquinas de terceros hasta tener reputación; usa solo una copia de una fuente en la que confíes.

## Línea de comandos

```powershell
.\TechInfoCare-Console.cmd                      # menú en terminal
.\TechInfoCare-Console.cmd -Action Check -Json  # revisión rápida en JSON
.\TechInfoCare-Console.cmd -Action Report       # informe HTML y texto
.\TechInfoCare-Console.cmd -Profile Tecnico     # Casa, Tecnico o Servidor
.\TechInfoCare-Console.cmd -Language es         # pt, en o es
```

La revisión rápida no pide Administrador y responde en el código de salida: 0 al día, 1 atención, 2 crítico, 3 no se pudo evaluar.

## Estructura del proyecto

```
TechInfoCare.cmd / -Console.cmd / -Setup.cmd   puntos de entrada
TechInfoCare.Gui.ps1                           la ventana (WPF)
TechInfoCare.Console.ps1                       el menú en terminal
TechInfoCare.Setup.ps1                         instalador y desinstalador
TechInfoCare.Agent.ps1                         monitor en la bandeja (opcional)
modules/                                       las funciones, por área
gui/                                           la ventana, por partes
lang/                                          traducciones (gettext): pt, en, es
brand/                                         marca 17B, colores y usos
assets/                                        icono del programa
tools/                                         paquete reproducible, firma, traducciones
tests/                                         suite Pester
docs/                                          documentación técnica y funcionalidades (portugués)
```

## Para quien desarrolla

- Empieza por la [documentación técnica](docs/documentacao-tecnica.md) y el [mapa de funcionalidades](docs/funcionalidades.md), en portugués; el índice está en [docs/README.md](docs/README.md).
- Pruebas: `Invoke-Pester -Path .\tests` en Windows PowerShell 5.1 o PowerShell 7. La suite actual tiene **273 pruebas** y corre sin tocar la máquina real.
- Cada cambio entra con prueba, traducción en inglés y español sin textos vacíos y línea en el [CHANGELOG](CHANGELOG.md).
- ¿Encontraste un problema? Issues y Discussions de este repositorio, con versión, perfil, build de Windows y pasos para reproducir. Una falla de seguridad no va a una issue pública: sigue la [política de seguridad](.github/SECURITY.md).

## Origen y licencia

El TechInfoCare, de 2HBorges, es un fork del **WinForge** 6.0.1, de **Guilherme Henn** (© 2026), modificado según el [CHANGELOG](CHANGELOG.md). No es la versión oficial del autor original; su crédito queda aquí, separado de la marca del producto.

Licencia: [GNU GPL, versión 3 solamente (GPL-3.0-only)](LICENSE), la misma del proyecto original, con el archivo [LICENSE](LICENSE) intacto. La identidad visual es el logo **17B, Barrido Vital**, en marino `#0B2B4B` y teal `#0E9C8C`.
