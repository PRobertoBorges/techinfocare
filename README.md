<p align="center">
  <img src="brand/logo/assinatura-fundo-claro.svg" width="360" alt="TechInfoCare, by 2HBorges">
</p>

# TechInfoCare

**By 2HBorges** · Program icon: [`assets/TechInfoCare.svg`](assets/TechInfoCare.svg)

[![GPL-3.0-only license](https://img.shields.io/badge/license-GPL--3.0--only-blue)](LICENSE)
[![Windows 10 and 11](https://img.shields.io/badge/Windows-10%20%7C%2011-0078D4)](#requirements)
[![Windows PowerShell 5.1](https://img.shields.io/badge/PowerShell-5.1-5391FE)](#requirements)

**English** · [Português](README.pt-BR.md) · [Español](README.es.md)

**TechInfoCare** is a free, open-source maintenance tool by **2HBorges** for Windows 10 and 11. It cleans, repairs, updates and warns you before trouble, in a simple window or, if you prefer, a terminal menu. It asks before anything that matters, shows you the plan before running it, and keeps track of how things were, so you can go back.

> [!NOTE]
> **TechInfoCare 4 is in development — not released yet.** There is no download and no product page online for now. The project address is [github.com/PRobertoBorges/techinfocare](https://github.com/PRobertoBorges/techinfocare) (repository rename planned when this version closes) and the 2HBorges brand lives at [2hborges.uk](https://2hborges.uk). The program does not update itself, does not download a catalog and does not point to the original author's website.

The visual identity is the **17B — Varredura Vital** logo, in navy `#0B2B4B` and teal `#0E9C8C`.

## Why TechInfoCare

- **Everything in one place:** cleanup, Windows repair, updates, network, security, programs and tweaks, in four groups: Care, Fix, Protect and Configure.
- **An approvable plan:** **Optimize** shows the plan item by item — what each step does, its risk and whether it can be undone — before running. You tick and untick; without your approval, nothing runs. This covers all three levels, including Quick, which also creates a restore point.
- **Audit and Bench mode, read-only:** under **Fix > Diagnostics**, the risk-band audit (Critical to OK) and the bench — outdated programs only listed, cleanup preview with totals only — show the PC's state without changing anything. Fixing is a second step, with an approvable item-by-item plan.
- **A report ready to send:** the report and the support bundle come out masked by default, with no user or PC name, paths, IP/MAC, serials or e-mails; passwords and keys never go in.
- **No scares:** anything that deletes or goes deep into the system asks first. Each tweak keeps its original value.
- **Warns before trouble:** an optional icon near the clock warns when the disk fills up or shows signs of failing, protection turns off or maintenance is due.
- **Uses Windows' own tools:** Windows Update, Microsoft Defender, DISM, SFC, CHKDSK and winget, with no third-party "boosters".
- **Passwords never in plain text:** the backup before formatting does not save Wi-Fi passwords, and the BitLocker recovery key is shown on screen only, never in a file or in the log.
- **Your data stays on your PC:** no account and no telemetry.

## Profiles: Home, Technician and Server

The same program behaves according to who is using it:

| Profile | For whom | How it behaves |
|---|---|---|
| **Home** (`Casa`) | Home use | The usual guided flow, with questions in plain words. This is the default. |
| **Technician** (`Tecnico`) | People who look after other people's PCs | Every change asks for explicit confirmation on screen or in the console (the default is **No**) and is recorded. Approving the Optimize plan is that confirmation. |
| **Server** (`Servidor`) | Windows Server | **Read-only.** Any change is refused by the program's core before it runs — not just a hidden button. On Windows Server this profile is forced, with no tray monitor, no monthly task, no automatic elevation and no Wi-Fi password or BitLocker key shown. |

The choice is kept in preferences and can be given when opening: `-Profile Casa`, `-Profile Tecnico` or `-Profile Servidor` (in the window and in the console). On Windows Server, the session is Server even with another saved choice.

## Open and install

While version 4 is in development, the way in is a copy of this repository (or, once a package is published, its extracted folder):

1. Open **TechInfoCare.cmd** from the folder to use it without installing, or **TechInfoCare-Console.cmd** for the terminal menu.
2. To install, open **TechInfoCare-Setup.cmd** and accept the Windows administrator prompt. TechInfoCare goes to `Program Files\TechInfoCare`, with the **TechInfoCare.lnk** shortcut in the Start menu and the **TechInfoCare** entry in **Settings > Apps**.
3. On **Home**, the health score tells you how the PC is doing, and two buttons take care of the rest:
   - **Check the PC** checks the PC in 10 steps and fixes what is safe with one click;
   - **Optimize** has three levels — quick, in minutes; recommended, for every month; and full, which also repairs Windows and the disk (it can take more than an hour). At every level, you approve the plan before any step runs.

**Coming from the original WinForge?** TechInfoCare lives alongside it: installation, shortcut, monitor, monthly task and data are separate. Data is kept in `%LOCALAPPDATA%\TechInfoCare`; on first opening, whatever is in `%LOCALAPPDATA%\WinForge` is **copied** to the new folder, without deleting the old one.

## What it does

| Group | Pages | For example |
|---|---|---|
| **Care** | Maintenance, Cleanup, Performance | Quick cleanup, disk space analysis, duplicate files, what opens with Windows, scheduled maintenance |
| **Fix** | Repair, Diagnostics, Network | Repair Windows (DISM and SFC), check the disk for errors (CHKDSK), blue screens with the likely cause, memory test, disk health, network repair, stuck printing |
| **Protect** | Security, Updates | Protection status, security audit, BitLocker recovery key (on screen only), Windows updates, drivers and programs |
| **Configure** | Programs, Windows tweaks, Personalization | Install and uninstall programs, backup before formatting (no passwords), 53 Windows tweaks with ready-made profiles |

And also:

- **Tray monitor** (optional, Home and Technician profiles): warns before trouble, and clicking the warning opens the right action. It starts with Windows through the `TechInfoCare Monitor` entry.
- **Scheduled maintenance** (optional): a light cleanup and a report every month, through the `\TechInfoCare\Manutencao-Mensal` task.
- **Change history** (in Maintenance): what TechInfoCare changed on the PC, with undo for what can be undone.
- **Three languages:** Portuguese, English and Spanish, following the Windows language (choose it in **About TechInfoCare > Language**).

## Requirements

- Windows 10 or 11, with the Windows PowerShell 5.1 that comes with it. On Windows Server, the Server profile is read-only.
- Administrator rights for many of the actions that change things. TechInfoCare asks for them when it opens (except in the Server profile); without them, it opens anyway and asks again when an action needs them.
- App Installer (winget) to install, update and uninstall programs. It comes with Windows; if it is missing, TechInfoCare offers to repair it.
- Internet only for what depends on it: Windows and program updates, network tests and what you ask for.

## Security and privacy

> [!IMPORTANT]
> The scripts are not digitally signed, and Windows may warn you when opening them. Use only a copy from a source you trust and, once a package is published with a SHA-256, check the zip in PowerShell: the result must match the published one.
>
> ```powershell
> Get-FileHash .\TechInfoCare.zip -Algorithm SHA256
> ```

- **Nothing from your PC is sent.** There is no automatic updater and no catalog download: the program list and Windows support dates are built in. It only goes online for the network tests you ask for (speed, connectivity and public IP). Everything else goes through the tools of Windows and of each program: Windows Update, Microsoft Defender, winget, the Microsoft Store and the browsers' own updaters.
- **Not everything can be undone:** what cleanup deletes and uninstalled programs do not come back through TechInfoCare. That is why it asks — and, in Optimize, shows the plan — first.
- **TechInfoCare's data** (logs, reports and history) is kept in `%LOCALAPPDATA%\TechInfoCare`. The backup before formatting does not copy your personal files or Wi-Fi networks (passwords are not saved). An old backup from another program with a `wifi` folder may hold passwords in plain text: protect it. The BitLocker recovery key is shown on screen only, never saved to a file.

## Update and uninstall

- **Update:** there is no automatic update. With a copy of the new version in hand, extract the full folder and open its **TechInfoCare-Setup.cmd**: it updates the installation in `Program Files\TechInfoCare`, keeping the previous files to roll back if something fails. If a file swap stops midway, the program warns you and asks you to run that installer from a complete copy — nothing runs on its own from the swap marker.
- **Uninstall:** from **Settings > Apps** (the **TechInfoCare** entry), or by opening **TechInfoCare-Setup.cmd** in the installed folder. It asks whether to also delete the data in `%LOCALAPPDATA%\TechInfoCare`. The original WinForge installation and data, if any, are not touched. Windows tweaks stay as they are: to go back, first use **Windows tweaks > Undo TechInfoCare tweaks**.

## Command line

```powershell
.\TechInfoCare-Console.cmd                      # terminal menu
.\TechInfoCare-Console.cmd -Action Check -Json  # quick checkup, as JSON
.\TechInfoCare-Console.cmd -Action Report       # HTML and text report
.\TechInfoCare-Console.cmd -Profile Tecnico     # Casa, Tecnico or Servidor
.\TechInfoCare-Console.cmd -Language en         # pt, en or es
```

The quick checkup does not ask for administrator rights and gives the result in the exit code: 0 all good, 1 items need attention, 2 something critical, 3 could not be checked.

## FAQ

<details>
<summary><strong>Has TechInfoCare been released? Where do I download it?</strong></summary>

Not yet. Version 4 is in development, with no published download and no product page online. The project address is github.com/PRobertoBorges/techinfocare; when there is a release, that is where it will appear.
</details>

<details>
<summary><strong>Does TechInfoCare make the PC faster?</strong></summary>

It removes what weighs on the PC for no reason (temporary files, what opens with Windows, programs weighing on it now), repairs Windows and keeps everything up to date. It does not promise a speed number: the gain depends on how the PC was.
</details>

<details>
<summary><strong>Does it replace my antivirus?</strong></summary>

No. TechInfoCare's security uses Windows' own Microsoft Defender: it checks the protection, updates the signatures and runs the scan. With another antivirus installed, the Defender actions are left out.
</details>

<details>
<summary><strong>Can I use it on a server?</strong></summary>

You can look, not touch: on Windows Server the Server profile is forced and read-only. Diagnostics, reports and the quick checkup work; any change is refused before it runs.
</details>

<details>
<summary><strong>Something changed that I didn't want. How do I go back?</strong></summary>

In **Maintenance > Change history**, each change that can be undone has its undo. For all Windows tweaks at once, **Windows tweaks > Undo TechInfoCare tweaks**. And the restore point from Optimize brings the system back through Windows System Restore.
</details>

<details>
<summary><strong>Does it work without internet?</strong></summary>

Cleanup, diagnostics, tweaks and most repairs do. Windows and program updates and network tests need internet.
</details>

<details>
<summary><strong>Why does it ask for administrator rights?</strong></summary>

Repairing Windows, installing updates and changing system settings require them. If you decline, TechInfoCare opens anyway, and the actions that need them show the shield and ask again. In the Server profile it does not ask: it is read-only.
</details>

## Help

Have a question or found a problem? Use the Discussions and issues of **this repository**. To help investigate a problem, include:

- The TechInfoCare version, the profile used (Home, Technician or Server) and the Windows version and build.
- The interface used: window or terminal.
- The action you ran and the steps to reproduce the problem.
- What you expected and what happened instead.
- The full error message or a screenshot.

**About TechInfoCare > Support package** puts the logs, the quick checkup and the latest report in a zip. Before sharing logs, reports or the package, review them and remove personal information.

**Found a security issue?** Please don't open a public issue: follow this repository's [security policy](.github/SECURITY.md) and use **Report a vulnerability**, which only this project's maintainer sees.

## For developers

- [Technical documentation (in Portuguese)](docs/documentacao-tecnica.md): how the program is built, where everything is and how to change the code. Newcomers start with "Comece por aqui" (start here).
- [Documentation index (in Portuguese)](docs/README.md) and the [feature map (in Portuguese)](docs/funcionalidades.md).
- Entry points: `TechInfoCare.cmd`, `TechInfoCare-Console.cmd` and `TechInfoCare-Setup.cmd` open `TechInfoCare.Gui.ps1`, `TechInfoCare.Console.ps1` and `TechInfoCare.Setup.ps1`; the monitor is `TechInfoCare.Agent.ps1`.
- `modules/`: the features; `gui/`: the window; `lang/`: the translations (gettext); `tools/`: signing, the release zip and translations; `brand/`: the brand; `assets/TechInfoCare.svg`: the icon.
- [What changed in each version (in Portuguese)](CHANGELOG.md), including this fork's changes.

## Origin and license

TechInfoCare, by 2HBorges, is a fork of **WinForge** 6.0.1, by **Guilherme Henn** (© 2026), modified as listed in the [CHANGELOG](CHANGELOG.md) (in Portuguese). It is not the original author's official release, and the credit to him stays here, separate from the product brand.

License: [GNU GPL version 3 only (GPL-3.0-only)](LICENSE), the same as the original project, with the [LICENSE](LICENSE) file unchanged.
