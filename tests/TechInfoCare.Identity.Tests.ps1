# SPDX-License-Identifier: GPL-3.0-only
# Copyright (C) 2026 Guilherme Henn
# Pester 5 tests for the TechInfoCare identity and legacy migration (TechInfoCare 4, Fase 2, lote 4).
# Run on Linux: only file copies in temp folders and text checks; no Windows action is executed.

BeforeAll {
    $script:Root = Split-Path -Parent $PSScriptRoot
    $script:TestData = Join-Path ([System.IO.Path]::GetTempPath()) "TechInfoCare-identity-tests-$PID"
    $env:LOCALAPPDATA = $script:TestData
    $env:TECHINFOCARE_LANG = 'pt'
    Import-Module -Name (Join-Path $script:Root "modules/Core.psm1") -Force -DisableNameChecking -Global
}

Describe 'Legacy data migration' {
    BeforeEach {
        $script:Case = Join-Path $script:TestData ([guid]::NewGuid().ToString('N'))
        $script:Legacy = Join-Path $script:Case 'WinForge'
        $script:New = Join-Path $script:Case 'TechInfoCare'
        [void](New-Item -ItemType Directory -Path (Join-Path $script:Legacy 'logs') -Force)
        Set-Content -LiteralPath (Join-Path $script:Legacy 'settings.json') -Value '{"Profile":"Tecnico"}' -Encoding UTF8
        Set-Content -LiteralPath (Join-Path $script:Legacy 'logs/perfil.log') -Value 'legado' -Encoding UTF8
    }

    It 'copies legacy data into an empty new folder without deleting the old one' {
        Copy-WinForgeLegacyDataIfNeeded -NewRoot $script:New -LegacyRoot $script:Legacy | Should -BeTrue
        Get-Content -LiteralPath (Join-Path $script:New 'settings.json') -Raw | Should -Match 'Tecnico'
        Test-Path -LiteralPath (Join-Path $script:New 'logs/perfil.log') | Should -BeTrue
        Test-Path -LiteralPath (Join-Path $script:New '.migracao-winforge.json') | Should -BeTrue
        Test-Path -LiteralPath (Join-Path $script:Legacy 'settings.json') | Should -BeTrue
        Test-Path -LiteralPath (Join-Path $script:Legacy 'logs/perfil.log') | Should -BeTrue
    }

    It 'never overwrites data that already exists in the new folder' {
        [void](New-Item -ItemType Directory -Path $script:New -Force)
        Set-Content -LiteralPath (Join-Path $script:New 'settings.json') -Value '{"Profile":"Casa"}' -Encoding UTF8
        Copy-WinForgeLegacyDataIfNeeded -NewRoot $script:New -LegacyRoot $script:Legacy | Should -BeFalse
        Get-Content -LiteralPath (Join-Path $script:New 'settings.json') -Raw | Should -Match 'Casa'
        Test-Path -LiteralPath (Join-Path $script:Legacy 'settings.json') | Should -BeTrue
    }

    It 'does nothing when there is no legacy folder' {
        Copy-WinForgeLegacyDataIfNeeded -NewRoot $script:New -LegacyRoot (Join-Path $script:Case 'nada') | Should -BeFalse
        Test-Path -LiteralPath $script:New | Should -BeFalse
    }
}

Describe 'System identity' {
    It 'uses the new names for data, monitor, task, uninstall and AppId' {
        (Get-Content -LiteralPath (Join-Path $script:Root 'modules/Core.psm1') -Raw) | Should -Match 'Join-Path \(Get-WinForgeLocalAppDataPath\) "TechInfoCare"'
        (Get-Content -LiteralPath (Join-Path $script:Root 'modules/Agent.psm1') -Raw) | Should -Match '"TechInfoCare Monitor"'
        (Get-Content -LiteralPath (Join-Path $script:Root 'modules/Schedule.psm1') -Raw) | Should -Match '"\\TechInfoCare\\"'
        (Get-Content -LiteralPath (Join-Path $script:Root 'modules/Install.psm1') -Raw) | Should -Match 'Uninstall\\TechInfoCare'
        (Get-Content -LiteralPath (Join-Path $script:Root 'modules/Install.psm1') -Raw) | Should -Match 'WinForgePublisher = "2HBorges"'
        (Get-Content -LiteralPath (Join-Path $script:Root 'modules/Launcher.psm1') -Raw) | Should -Match '"TechInfoCare\.App"'
    }

    It 'ships only the new launchers and assets' {
        foreach ($name in @('TechInfoCare.cmd', 'TechInfoCare-Console.cmd', 'TechInfoCare-Setup.cmd', 'TechInfoCare.Gui.ps1', 'TechInfoCare.Console.ps1', 'TechInfoCare.Agent.ps1', 'TechInfoCare.Setup.ps1', 'assets/TechInfoCare.ico', 'assets/TechInfoCare.svg')) {
            Test-Path -LiteralPath (Join-Path $script:Root $name) | Should -BeTrue -Because "$name should exist"
        }
        foreach ($name in @('WinForge.cmd', 'WinForge-Console.cmd', 'WinForge-Setup.cmd', 'WinForge.Gui.ps1', 'assets/WinForge.ico', 'assets/WinForge.svg', 'tools/brand-kit')) {
            Test-Path -LiteralPath (Join-Path $script:Root $name) | Should -BeFalse -Because "$name should be gone"
        }
    }

    It 'shows product, brand and GPL credit' {
        Get-WinForgeProductName | Should -Be 'TechInfoCare'
        Get-WinForgeBrandName | Should -Be '2HBorges'
        (Get-Content -LiteralPath (Join-Path $script:Root 'modules/Launcher.psm1') -Raw) | Should -Match 'baseado no WinForge, de Guilherme Henn'
    }
}

Describe 'Visible brand allowlist' {
    It 'has no standalone WinForge outside credit, history, migration or internal names' {
        # Allowlist explícita: crédito GPL, legado/migração, padrões de reconhecimento de cópia antiga e
        # identificadores internos documentados (funções WinForge*, tipos WinForge.*, formatos WinForge.*).
        $allow = @(
            'Guilherme Henn', 'baseado no WinForge', 'Based on WinForge', 'WinForge original', 'legado', 'Legado',
            'migra', 'Migra', 'cópia antiga', 'copia antiga', 'versão anterior', 'versões anteriores',
            'WinForge\.cmd', 'WinForge-\*', 'WinForge\.\*', 'WinForge Monitor', '\\WinForge\\',
            'SOFTWARE\\WinForge', 'ajustes-winforge', 'winforge-\*', 'WINFORGE_', '\.migracao-winforge',
            'WinForge\.(Result|Outcome|GuiHost|GuiText|GuiOption|ShellIdentity|TokenNative|Power|Changes|Catalog|DnsBackup|Check|Backup|App|SemSessao|OpenWindows|NativeWindow|WindowNative|SettingsNative|UserPreferenceNative|Tweak|Tweaks|ExplorerClosed|StuckTasks|Language|Session|Text)',
            'prefixo WinForge', 'WinForgeLegacyDataFolderName', '"WinForge"', 'WinForge\.\$kind', 'Get-WinForge\.\.\.Guid', 'legacyFolders', '-WinForge\\w', '\(TechInfoCare\|WinForge\)-\(ajustes',
            'Copyright'
        )
        $files = @()
        foreach ($pattern in @('modules/*.psm1', 'modules/*.psd1', 'gui/*.ps1', 'gui/*.xaml', '*.ps1', '*.cmd', 'tools/*.ps1', 'tests/*.ps1')) {
            $files += @(Get-ChildItem -Path (Join-Path $script:Root $pattern) -File -ErrorAction SilentlyContinue)
        }
        $bad = @()
        foreach ($file in $files) {
            if ($file.Name -eq 'TechInfoCare.Identity.Tests.ps1') { continue }
            $lineNumber = 0
            foreach ($line in (Get-Content -LiteralPath $file.FullName -Encoding UTF8)) {
                $lineNumber++
                if ($line -notmatch '(?<![A-Za-z0-9_])WinForge(?![A-Za-z0-9_])') { continue }
                $allowed = $false
                foreach ($pattern in $allow) { if ($line -match $pattern) { $allowed = $true; break } }
                if (-not $allowed) { $bad += "$($file.Name):$lineNumber $line" }
            }
        }
        $bad | Should -BeNullOrEmpty -Because ($bad -join "`n")
    }
}

Describe 'Native type namespace (regressao BRGS 31/12/2026)' {
    It 'references Add-Type types in the TechInfoCare namespace, never WinForge' {
        # Os tipos C# sao compilados em namespace TechInfoCare (lote 4); referencia [WinForge.X]
        # quebra qualquer acao na janela ("Nao e possivel localizar o tipo [WinForge.GuiText]").
        $types = 'GuiText|GuiHost|GuiHostUI|GuiOption|NativeWindow|OpenWindows|ShellIdentity|SettingsNative|UserPreferenceNative|TokenNative|PowerNative|PowerCapabilitiesNative|WindowNative|WindowsReading|WindowsProcess|GuiOutputItem|GuiProgressInfo|GuiPromptRequest|GuiRawUI'
        $files = @()
        foreach ($pattern in @('modules/*.psm1', 'gui/*.ps1', '*.ps1')) {
            $files += @(Get-ChildItem -Path (Join-Path $script:Root $pattern) -File -ErrorAction SilentlyContinue)
        }
        $bad = @()
        foreach ($file in $files) {
            $lineNumber = 0
            foreach ($line in (Get-Content -LiteralPath $file.FullName -Encoding UTF8)) {
                $lineNumber++
                if ($line -match "WinForge\.($types)\b") { $bad += "$($file.Name):$lineNumber $line" }
            }
        }
        $bad | Should -BeNullOrEmpty -Because ($bad -join "`n")
    }
}
