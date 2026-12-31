# SPDX-License-Identifier: GPL-3.0-only
# Copyright (C) 2026 Guilherme Henn
# Pester 5 tests for persistence opt-in (TechInfoCare 4, Fase 2, lote 6; audit item 7). Run on Linux:
# no Run key, task or Windows program is really created; the gate decisions and the allowlists are tested.

BeforeAll {
    $root = Split-Path -Parent $PSScriptRoot
    $script:TestData = Join-Path ([System.IO.Path]::GetTempPath()) "TechInfoCare-persistence-tests-$PID"
    $env:LOCALAPPDATA = $script:TestData
    $env:TECHINFOCARE_LANG = 'pt'
    Remove-Item -Path Env:TECHINFOCARE_PROFILE -ErrorAction SilentlyContinue

    foreach ($name in @('Core', 'Console', 'Navigation', 'Launcher', 'Agent', 'Schedule', 'Repair', 'Install', 'SetupWindow')) {
        Import-Module -Name (Join-Path $root "modules/$name.psm1") -Force -DisableNameChecking -Global
    }

    [void](Initialize-WinForgeProfile -Profile Casa)
    $script:LogPath = Join-Path (Join-Path (Join-Path $script:TestData 'TechInfoCare') 'logs') 'persistencia.log'
    function Get-PersistenceLog {
        if (Test-Path -LiteralPath $script:LogPath) { return [System.IO.File]::ReadAllText($script:LogPath) }
        return ''
    }
}

AfterAll {
    Remove-Item -LiteralPath $script:TestData -Recurse -Force -ErrorAction SilentlyContinue
}

Describe 'Persistence opt-in gate' {
    It 'refuses to turn on without an explicit source, and logs it' {
        { Assert-WinForgePersistenceOptIn -What Monitor } | Should -Throw '*escolha explícita*'
        { Assert-WinForgePersistenceOptIn -What TarefaMensal -Source 'Silent' } | Should -Throw '*escolha explícita*'
        Get-PersistenceLog | Should -Match 'RECUSADO item=Monitor motivo=sem-opt-in'
    }

    It 'accepts screen, installer, command line and preserve-existing, logging each' {
        foreach ($source in @('Screen', 'Installer', 'CommandLine', 'PreserveExisting')) {
            Assert-WinForgePersistenceOptIn -What Monitor -Source $source | Should -BeTrue
        }
        Get-PersistenceLog | Should -Match 'OPT-IN item=Monitor fonte=Screen'
        Get-PersistenceLog | Should -Match 'OPT-IN item=Monitor fonte=PreserveExisting'
    }

    It 'server profile refuses even with opt-in' {
        [void](Initialize-WinForgeProfile -Profile Servidor)
        try {
            { Assert-WinForgePersistenceOptIn -What TarefaMensal -Source Screen } | Should -Throw '*Servidor*'
        }
        finally {
            [void](Initialize-WinForgeProfile -Profile Casa)
        }
    }

    It 'enabling the monitor without opt-in never reaches the Run key' {
        { Enable-WinForgeAgent } | Should -Throw '*escolha explícita*'
    }

    It 'registering the monthly task without opt-in fails before any task exists' {
        $result = Register-WinForgeScheduledMaintenance -Day 1
        $result.Kind | Should -Be 'Failed'
        $result.Detail | Should -Match 'escolha explícita'
    }

    It 'opt-in is recorded before the Windows step (which cannot run here)' {
        # On Linux the Run key / elevation step fails after the gate; the opt-in line is the proof it was explicit.
        try { [void](Enable-WinForgeAgent -OptInSource Screen) } catch { }
        Get-PersistenceLog | Should -Match 'OPT-IN item=Monitor fonte=Screen'
        $result = Register-WinForgeScheduledMaintenance -Day 1 -OptInSource Installer
        $result.Kind | Should -Be 'Failed'
        Get-PersistenceLog | Should -Match 'OPT-IN item=TarefaMensal fonte=Installer'
    }
}

Describe 'Installer and home card never turn persistence on silently' {
    It 'fresh-install screen offers monitor and schedule unchecked, with how to turn off' {
        $screen = Get-WinForgeSetupConfirmScreen -Mode Install -Build '4.0.0' -Root 'C:\Program Files\TechInfoCare'
        $monitor = @($screen.Options | Where-Object { $_.Id -eq 'Monitor' })[0]
        $schedule = @($screen.Options | Where-Object { $_.Id -eq 'Schedule' })[0]
        $monitor.Checked | Should -BeFalse
        $schedule.Checked | Should -BeFalse
        $monitor.Hint | Should -Match 'Desligar'
        $schedule.Hint | Should -Match 'Desligar'
    }

    It 'update screen does not offer persistence again' {
        $screen = Get-WinForgeSetupConfirmScreen -Mode Update -Build '4.0.0' -Current '3.0.0' -Root 'C:\Program Files\TechInfoCare'
        @($screen.Options | Where-Object { $_.Id -in @('Monitor', 'Schedule') }).Count | Should -Be 0
    }

    It 'install package defaults are off and only preserve what already existed' {
        $command = Get-Command Install-WinForgePackage
        $command.Parameters.ContainsKey('EnableMonitor') | Should -BeTrue
        $command.Parameters.ContainsKey('EnableScheduleDay') | Should -BeTrue
        $source = [System.IO.File]::ReadAllText((Join-Path $root 'modules/Install.psm1'))
        $source | Should -Match 'OptInSource PreserveExisting'
        $source | Should -Match '-not \$Current -and \$EnableMonitor'
        $source | Should -Match '-not \$Current -and \$EnableScheduleDay'
    }

    It 'home checklist opens the monitor screen instead of turning it on (-Choose is gone)' {
        $homeSource = [System.IO.File]::ReadAllText((Join-Path $root 'modules/Home.psm1'))
        $agent = [System.IO.File]::ReadAllText((Join-Path $root 'modules/Agent.psm1'))
        $homeSource | Should -Not -Match 'Choose On'
        $agent | Should -Not -Match '\[ValidateSet\("", "On"\)\]'
        $agent | Should -Match 'OptInSource Screen'
    }

    It 'turning off removes and logs (monitor and task)' {
        $agent = [System.IO.File]::ReadAllText((Join-Path $root 'modules/Agent.psm1'))
        $schedule = [System.IO.File]::ReadAllText((Join-Path $root 'modules/Schedule.psm1'))
        $agent | Should -Match 'DESLIGADO item=Monitor'
        $schedule | Should -Match 'DESLIGADO item=TarefaMensal'
        $schedule | Should -Match 'Unregister-ScheduledTask'
    }
}

Describe 'Generic executors are restricted to a known catalog' {
    It 'repair tool catalog accepts only the known tools with exact arguments' {
        Test-WinForgeToolAllowed -FilePath 'dism.exe' -Arguments @('/Online', '/Cleanup-Image', '/RestoreHealth') | Should -BeTrue
        Test-WinForgeToolAllowed -FilePath 'sfc.exe' -Arguments @('/scannow') | Should -BeTrue
        Test-WinForgeToolAllowed -FilePath 'defrag.exe' -Arguments @('C:', '/O', '/U', '/V') | Should -BeTrue
        Test-WinForgeToolAllowed -FilePath 'pnputil.exe' -Arguments @('/scan-devices') | Should -BeTrue
        Test-WinForgeToolAllowed -FilePath 'cmd.exe' -Arguments @('/c', 'whoami') | Should -BeFalse
        Test-WinForgeToolAllowed -FilePath 'dism.exe' -Arguments @('/Online', '/Cleanup-Image', '/RestoreHealth', '/Source:C:\x') | Should -BeFalse
        Test-WinForgeToolAllowed -FilePath 'C:\Temp\dism.exe' -Arguments @('/Online', '/Cleanup-Image', '/RestoreHealth') | Should -BeTrue
        Test-WinForgeToolAllowed -FilePath 'powershell.exe' -Arguments @('-Command', 'x') | Should -BeFalse
    }

    It 'limited executor refuses anything but winget install/upgrade/uninstall' {
        (Invoke-WinForgeLimited -FilePath 'cmd.exe' -Arguments @('/c', 'whoami')).Ran | Should -BeFalse
        (Invoke-WinForgeLimited -FilePath 'winget' -Arguments @('install', '--manifest', 'C:\x.yaml')).Ran | Should -BeFalse
        (Invoke-WinForgeLimited -FilePath 'winget' -Arguments @('source', 'add', 'x')).Ran | Should -BeFalse
        Get-PersistenceLog | Should -Match 'EXECUTOR-RECUSADO'
    }

    It 'the unelevated runner checks the same allowlist on its side' {
        $runner = [System.IO.File]::ReadAllText((Join-Path $root 'TechInfoCare.Unelevated.ps1'))
        $runner | Should -Match 'winget\.exe'
        $runner | Should -Match '--manifest'
        $runner | Should -Match 'fora da lista permitida'
    }

    It 'scheduled maintenance does not run alone in Tecnico or Servidor' {
        [void](Initialize-WinForgeProfile -Profile Tecnico)
        try {
            (Invoke-WinForgeScheduledMaintenance).Kind | Should -Be 'Failed'
        }
        finally {
            [void](Initialize-WinForgeProfile -Profile Casa)
        }
    }
}
