# SPDX-License-Identifier: GPL-3.0-only
# Copyright (C) 2026 Guilherme Henn

# Lista dos módulos do TechInfoCare. Os pontos de entrada (TechInfoCare.Console.ps1, TechInfoCare.Gui.ps1 e
# TechInfoCare.Setup.ps1) e as ações que rodam dentro da janela leem este arquivo; assim a lista existe em um lugar só.
#
#   Common  - tudo o que as ações usam (importado em todos os contextos)
#   Console - menus de texto (apenas TechInfoCare.Console.ps1)
#   Gui     - ponte entre a janela e as ações (apenas TechInfoCare.Gui.ps1, na thread da janela)
#   Setup   - a janela do instalador (apenas TechInfoCare.Setup.ps1; sem eles, o instalador segue no console)
#   Window  - as partes do TechInfoCare.Gui.ps1, por assunto; não são módulos: ficam em gui\MainWindow.<nome>.ps1
@{
    Common  = @(
        'Core',
        'Console',
        'Shortcuts',
        'Shell',
        'Launcher',
        'Install',
        'Cleanup',
        'CleanupTools',
        'Repair',
        'Software',
        'Network',
        'NetworkTools',
        'Diagnostics',
        'WindowsUpdate',
        'Startup',
        'Hardware',
        'Security',
        'Boot',
        'Autoruns',
        'Audit',
        'Bench',
        'Office',
        'SelfUpdate',
        'Reports',
        'Inventory',
        'Tweaks',
        'Backup',
        'WindowsFeatures',
        'PreinstalledApps',
        'Maintenance',
        'Schedule',
        'Catalog',
        'Journal',
        'WindowsSupport',
        'Performance',
        'Drivers',
        'Checkup',
        'Agent',
        'Navigation',
        'Home'
    )

    Console = @(
        'Menus'
    )

    Gui     = @(
        'GuiHost',
        'GuiDesign'
    )

    Setup   = @(
        'GuiDesign',
        'SetupWindow'
    )

    Window  = @(
        'Elements',
        'Theme',
        'Output',
        'Prompts',
        'Run',
        'Pages',
        'HomeCards',
        'Home',
        'Tweaks',
        'Navigation',
        'Placement'
    )
}
