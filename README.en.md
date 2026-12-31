<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="brand/logo/assinatura-fundo-escuro.svg">
    <source media="(prefers-color-scheme: light)" srcset="brand/logo/assinatura-fundo-claro.svg">
    <img src="brand/logo/assinatura-fundo-claro.svg" width="420" alt="TechInfoCare, by 2HBorges">
  </picture>
</p>

<p align="center">
  <img src="https://img.shields.io/badge/version-4.0.0%20in%20development-0E9C8C" alt="Version 4.0.0 in development">
  <a href="LICENSE"><img src="https://img.shields.io/badge/license-GPL--3.0--only-0B2B4B" alt="GPLv3 license"></a>
  <a href="#requirements"><img src="https://img.shields.io/badge/Windows-10%20%7C%2011-0078D4" alt="Windows 10 and 11"></a>
  <a href="#requirements"><img src="https://img.shields.io/badge/PowerShell-5.1-5391FE" alt="Windows PowerShell 5.1"></a>
  <a href="#for-developers"><img src="https://img.shields.io/badge/tests-256%2F256-0E9C8C" alt="Tests 256 of 256"></a>
  <img src="https://img.shields.io/badge/language-pt--BR%20first-0B2B4B" alt="Brazilian Portuguese first">
</p>

<p align="center"><a href="README.md">Português</a> · <strong>English</strong> · <a href="README.es.md">Español</a></p>

# TechInfoCare

**TechInfoCare**, by **2HBorges**, looks after Windows 10 and 11 in one place: it cleans, repairs, audits and warns before trouble starts. It shows the plan before running anything, asks before anything heavy, and remembers how things were so you can undo.

> [!NOTE]
> **Version 4.0.0 in development, not released yet.** There is no published download and no product page live. The project lives at [github.com/PRobertoBorges/techinfocare](https://github.com/PRobertoBorges/techinfocare) and the 2HBorges brand at [2hborges.uk](https://2hborges.uk). Nothing updates itself and no catalog is downloaded: checking for a new TechInfoCare version only queries GitHub when you click, with the hash verified before any file is swapped.

## By the numbers

| | |
|---|---|
| **123 items** across 12 pages | 104 built-in functions and 19 shortcuts to Windows tools |
| **53 Windows tweaks** | In 10 groups, each storing the original value for undo |
| **3 profiles** | Home, Technician and Server (read-only, forced on Windows Server) |
| **3 languages** | Portuguese, English and Spanish, following the Windows language |
| **256 automated tests** | Full Pester suite green on every batch |
| **Zero cost** | No account, no telemetry, no paid service |

## What it does

| Area | Highlights |
|---|---|
| **Care** — Maintenance, Cleanup, Performance | Check this PC in 10 steps, Optimize with an item-by-item approvable plan at all three levels, cleanup with preview, disk space and duplicates, startup programs, optional scheduled maintenance |
| **Fix** — Repair, Diagnostics, Network | DISM and SFC, CHKDSK, blue screens with likely cause, memory test, disk health and speed, network repair, internet speed with latency and jitter |
| **Real diagnostics** | Risk-tier audit (Critical to OK) and pro audit: Defender exclusions, listening ports, inbound firewall rules, Entra ID/domain join, BitLocker, certificates with expiry alerts, autoruns with signature checks, slow startup with who delayed it |
| **Office and cloud** | Office audit (version, channel by name, activation without reading keys), recent errors, cache cleanup, official quick/full repair, OST/PST analysis and repair, Outlook add-ins, OneDrive status and Teams cache |
| **Bench mode** | One read-only screen with the audit summary, outdated programs listed only, cleanup preview with totals only and an approvable plan; masked snapshot to compare before and after |
| **Reports** | Report and branded PDF findings document, masked by default and ready to send; exportable inventory in JSON and CSV for GLPI or a spreadsheet |
| **Protect** — Security, Updates | Protection status, BitLocker key on screen only, Windows, driver and program updates with item-by-item choice |
| **Configure** — Programs, Tweaks, Personalization | Install and uninstall via winget, pre-format backup without passwords, 53 tweaks with undo |

## Profiles: Home, Technician and Server

| Profile | Who for | Behavior |
|---|---|---|
| **Home** (`Casa`) | Home use | Guided flow, plain-language questions. The default. |
| **Technician** (`Tecnico`) | People who look after other people's PCs | Every change needs explicit confirmation (default **No**) and is logged. |
| **Server** (`Servidor`) | Windows Server | **Read-only, forced.** Any change is refused by the core before it runs, with no tray monitor, no monthly task and no automatic elevation. |

Pick it in preferences or at launch: `-Profile Casa`, `-Profile Tecnico` or `-Profile Servidor`, in the window and the console.

## Privacy

- **Reports masked by default:** no user or PC name, paths, IP/MAC, serials or e-mails. Including anything is a per-category choice, logged without the values. On the Server profile, always masked.
- **Secrets never get in:** Wi-Fi passwords never go into backups or reports, and the BitLocker recovery key is shown on screen only, never written to a file or log.
- **Nothing is sent:** no account, no telemetry. Internet only for what you ask: updates, network tests and the version check when you click.

## Open and install in 3 steps

While version 4 is in development, start from a copy of this repository:

1. **Open without installing:** `TechInfoCare.cmd` for the window or `TechInfoCare-Console.cmd` for the terminal menu.
2. **Install:** `TechInfoCare-Setup.cmd`, accept the Administrator prompt, pick the folder (default `Program Files\TechInfoCare`) and what starts enabled: shortcut yes, tray monitor and monthly maintenance unchecked, your call.
3. **Use it:** on **Home**, the health score shows how the PC is doing; **Check this PC** checks and fixes what is safe, **Optimize** shows the plan before any step runs. Updating later means running the new copy's installer, or **About > Update TechInfoCare** once a version is published. Uninstall via **Settings > Apps**.

Coming from the original WinForge? Both coexist: separate install, shortcut, monitor, task and data, with old data copied over without deleting the original folder.

## Requirements

- Windows 10 or 11 with the built-in Windows PowerShell 5.1. On Windows Server, the read-only Server profile.
- Administrator for most changes. Without it the program still opens and asks again when an action needs it; on Server, it never asks.
- winget (App Installer) for programs; if missing, TechInfoCare offers to repair it.
- Internet only for what depends on it.

> [!IMPORTANT]
> The scripts are not digitally signed yet and Windows may warn when opening them. Only use a copy from a source you trust. When a package is published, verify its SHA-256 before opening: `Get-FileHash .\TechInfoCare.zip -Algorithm SHA256`.

## Command line

```powershell
.\TechInfoCare-Console.cmd                      # terminal menu
.\TechInfoCare-Console.cmd -Action Check -Json  # quick check as JSON
.\TechInfoCare-Console.cmd -Action Report       # HTML and text report
.\TechInfoCare-Console.cmd -Profile Tecnico     # Casa, Tecnico or Servidor
.\TechInfoCare-Console.cmd -Language en         # pt, en or es
```

The quick check needs no Administrator and answers through the exit code: 0 all good, 1 attention, 2 critical, 3 could not evaluate.

## Project layout

```
TechInfoCare.cmd / -Console.cmd / -Setup.cmd   entry points
TechInfoCare.Gui.ps1                           the window (WPF)
TechInfoCare.Console.ps1                       the terminal menu
TechInfoCare.Setup.ps1                         installer and uninstaller
TechInfoCare.Agent.ps1                         tray monitor (optional)
modules/                                       the functions, by area
gui/                                           the window, in parts
lang/                                          translations (gettext): pt, en, es
brand/                                         17B brand, colors and usage
assets/                                        program icon
tools/                                         reproducible package, signing, translations
tests/                                         Pester suite
docs/                                          technical docs and feature map (Portuguese)
```

## For developers

- Start with the [technical documentation](docs/documentacao-tecnica.md) and the [feature map](docs/funcionalidades.md), both in Portuguese; the index is [docs/README.md](docs/README.md).
- Tests: `Invoke-Pester -Path .\tests` on Windows PowerShell 5.1 or PowerShell 7. The suite currently has **256 tests** and runs without touching the real machine.
- New changes come with a test, English and Spanish translations with no empty strings, and a [CHANGELOG](CHANGELOG.md) entry.
- Found a problem? Issues and Discussions in this repository, with version, profile, Windows build and steps to reproduce. Security flaws do not go to a public issue: follow the [security policy](.github/SECURITY.md).

## Origin and license

TechInfoCare, by 2HBorges, is a fork of **WinForge** 6.0.1 by **Guilherme Henn** (© 2026), modified as described in the [CHANGELOG](CHANGELOG.md). It is not the original author's official release; his credit stays here, separate from the product brand.

License: [GNU GPL, version 3 only (GPL-3.0-only)](LICENSE), the same as the original project, with the [LICENSE](LICENSE) file intact. The visual identity is the **17B, Vital Sweep** logo, in navy `#0B2B4B` and teal `#0E9C8C`.
