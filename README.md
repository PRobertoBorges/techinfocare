<p align="center">
  <img src="assets/WinForge.svg" width="96" height="96" alt="WinForge icon: a white anvil with an orange face">
</p>

# WinForge

[![GPLv3 license](https://img.shields.io/badge/license-GPLv3-blue)](LICENSE)
[![Windows 10 and 11](https://img.shields.io/badge/Windows-10%20%7C%2011-0078D4)](#requirements)
[![Windows PowerShell 5.1](https://img.shields.io/badge/PowerShell-5.1-5391FE)](#requirements)

**English** · [Português](README.pt-BR.md) · [Español](README.es.md)

WinForge is a free, open-source maintenance tool for Windows 10 and 11. It cleans, repairs, updates and warns you before trouble, in a simple window or, if you prefer, a terminal menu. It asks before anything that matters and keeps track of how things were, so you can go back.

> **TechInfoCare 4 in progress:** this repository is a fork of WinForge 6.0.1 (© 2026 Guilherme Henn, GNU GPL v3), modified as listed in the [CHANGELOG](CHANGELOG.md) (in Portuguese). It is not the author's official release and has no download of its own yet: the program does not update itself, does not download a catalog and does not point to the author's website. To update an installed copy, open **WinForge-Setup.cmd** from the new version's folder.

<p align="center">
  <img src="docs/images/inicio-en.png" width="820" alt="WinForge's Home screen, with the PC health score and the Check PC and Optimize buttons">
</p>

## Why WinForge

- **Everything in one place:** cleanup, Windows repair, updates, network, security, programs and tweaks, in four groups: Care, Fix, Protect and Configure.
- **No scares:** anything that deletes or goes deep into the system asks first. Each tweak keeps its original value, and **Optimize** creates a restore point before updating or repairing Windows.
- **Warns before trouble:** an optional icon near the clock warns when the disk fills up or shows signs of failing, protection turns off or maintenance is due.
- **Uses Windows' own tools:** Windows Update, Microsoft Defender, DISM, SFC, CHKDSK and winget, with no third-party "boosters".
- **Your data stays on your PC:** no account and no telemetry.

## Get started

1. Download **WinForge.zip** and extract the whole folder (right-click > **Extract All**).
2. Open **WinForge-Setup.cmd** and accept the Windows administrator prompt. WinForge shows up in the Start menu and in **Settings > Apps**.
3. Open WinForge. On **Home**, the health score tells you how the PC is doing, and two buttons take care of the rest:
   - **Check the PC** checks the PC in 10 steps and fixes what is safe with one click;
   - **Optimize** has three levels: the quick optimization, in minutes and with no questions; the recommended one, for every month; and the full one, which also repairs Windows and the disk (it can take more than an hour). The questions come first, then it carries on by itself.

Rather not install? Open **WinForge.cmd** straight from the extracted folder.

## What it does

| Group | Pages | For example |
|---|---|---|
| **Care** | Maintenance, Cleanup, Performance | Quick cleanup, disk space analysis, duplicate files, what opens with Windows, scheduled maintenance |
| **Fix** | Repair, Diagnostics, Network | Repair Windows (DISM and SFC), check the disk for errors (CHKDSK), blue screens with the likely cause, memory test, disk health, network repair, stuck printing |
| **Protect** | Security, Updates | Protection status, security audit, BitLocker recovery key, Windows updates, drivers and programs |
| **Configure** | Programs, Windows tweaks, Personalization | Install and uninstall programs, backup before formatting, 53 Windows tweaks with ready-made profiles |

And also:

- **Tray monitor** (optional): warns before trouble, and clicking the warning opens the right action.
- **Change history** (in Maintenance): what WinForge changed on the PC, with undo for what can be undone.
- **Three languages:** Portuguese, English and Spanish, following the Windows language (choose it in **About WinForge > Language**).

## Requirements

- Windows 10 or 11, with the Windows PowerShell 5.1 that comes with it.
- Administrator rights for many of the actions. WinForge asks for them when it opens; without them, it opens anyway and asks again when an action needs them.
- App Installer (winget) to install, update and uninstall programs. It comes with Windows; if it is missing, WinForge offers to repair it.
- Internet only for what depends on it: Windows and program updates, network tests and what you ask for.

## Security and privacy

> [!IMPORTANT]
> The scripts are not digitally signed, and Windows may warn you when opening them. Use only a copy from a source you trust and, if a SHA-256 is published for it, check the zip in PowerShell: the result must match the published one.
>
> ```powershell
> Get-FileHash .\WinForge.zip -Algorithm SHA256
> ```

- **Nothing from your PC is sent.** The program does not look for a new version or download a catalog: the program list and Windows support dates are built in. It only goes online for the network tests you ask for (speed, connectivity and public IP). Everything else goes through the tools of Windows and of each program: Windows Update, Microsoft Defender, winget, the Microsoft Store and the browsers' own updaters.
- **Not everything can be undone:** what cleanup deletes and uninstalled programs do not come back through WinForge. That is why it asks first.
- **WinForge's data** (logs, reports and history) is kept in `%LOCALAPPDATA%\WinForge`. The backup before formatting does not copy your personal files or Wi-Fi networks (passwords are not saved). An old backup with a `wifi` folder may hold passwords in plain text: protect it. The BitLocker recovery key is shown on screen only, never saved to a file.

## Update and uninstall

- **Update:** there is no automatic update. Get the new version, extract the full folder and open its **WinForge-Setup.cmd**: it updates the installation keeping the previous files to roll back if something fails. If a file swap stops midway, the program warns you and asks you to run that installer from a complete copy — nothing runs on its own from the swap marker.
- **Uninstall:** from **Settings > Apps**, or by opening **WinForge-Setup.cmd** in the installed folder. It asks whether to also delete the data in `%LOCALAPPDATA%\WinForge`. Windows tweaks stay as they are: to go back, first use **Windows tweaks > Undo WinForge tweaks**.

## Command line

```powershell
.\WinForge-Console.cmd                      # terminal menu
.\WinForge-Console.cmd -Action Check -Json  # quick checkup, as JSON
.\WinForge-Console.cmd -Action Report       # HTML and text report
.\WinForge-Console.cmd -Language en         # pt, en or es
```

The quick checkup does not ask for administrator rights and gives the result in the exit code: 0 all good, 1 items need attention, 2 something critical, 3 could not be checked.

## FAQ

<details>
<summary><strong>Does WinForge make the PC faster?</strong></summary>

It removes what weighs on the PC for no reason (temporary files, what opens with Windows, programs weighing on it now), repairs Windows and keeps everything up to date. It does not promise a speed number: the gain depends on how the PC was.
</details>

<details>
<summary><strong>Does it replace my antivirus?</strong></summary>

No. WinForge's security uses Windows' own Microsoft Defender: it checks the protection, updates the signatures and runs the scan. With another antivirus installed, the Defender actions are left out.
</details>

<details>
<summary><strong>Something changed that I didn't want. How do I go back?</strong></summary>

In **Maintenance > Change history**, each change that can be undone has its undo. For all Windows tweaks at once, **Windows tweaks > Undo WinForge tweaks**. And the restore point that Optimize creates (at the recommended and full levels) brings the system back through Windows System Restore.
</details>

<details>
<summary><strong>Does it work without internet?</strong></summary>

Cleanup, diagnostics, tweaks and most repairs do. Windows and program updates and network tests need internet.
</details>

<details>
<summary><strong>Why does it ask for administrator rights?</strong></summary>

Repairing Windows, installing updates and changing system settings require them. If you decline, WinForge opens anyway, and the actions that need them show the shield and ask again.
</details>

## Help

Have a question or found a problem? Use the Discussions and issues of **this repository**. To help investigate a problem, include:

- The WinForge version and the Windows version and build.
- The interface used: window or terminal.
- The action you ran and the steps to reproduce the problem.
- What you expected and what happened instead.
- The full error message or a screenshot.

**About WinForge > Support package** puts the logs, the quick checkup and the latest report in a zip. Before sharing logs, reports or the package, review them and remove personal information.

**Found a security issue?** Please don't open a public issue: follow this repository's [security policy](.github/SECURITY.md) and use **Report a vulnerability**, which only this fork's maintainer sees.

## For developers

- [Technical documentation (in Portuguese)](docs/documentacao-tecnica.md): how the program is built, where everything is and how to change the code. Newcomers start with "Comece por aqui" (start here).
- [Documentation index (in Portuguese)](docs/README.md): the feature map and the technical documentation.
- `modules/`: the features; `gui/`: the window; `lang/`: the translations (gettext); `tools/`: signing, the release zip, translations and the Brand Kit; `brand/`: the brand.
- [What changed in each version (in Portuguese)](CHANGELOG.md), including this fork's changes from WinForge 6.0.1.

## License

[GNU GPL version 3 only](LICENSE) · © 2026 Guilherme Henn, author of the original WinForge. This fork keeps the same license; changes are marked in the [CHANGELOG](CHANGELOG.md).
