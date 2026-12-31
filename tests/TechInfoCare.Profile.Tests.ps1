# SPDX-License-Identifier: GPL-3.0-only
# Copyright (C) 2026 Guilherme Henn
# Pester 5 tests for the profile gate (TechInfoCare 4, Fase 2, lote 2). Run on Linux with mocks/stubs:
# no Windows action is executed, only the gate decisions in Core/Navigation/GuiHost/Agent/Menus.

BeforeAll {
    $root = Split-Path -Parent $PSScriptRoot
    $script:TestData = Join-Path ([System.IO.Path]::GetTempPath()) "TechInfoCare-profile-tests-$PID"
    $env:LOCALAPPDATA = $script:TestData
    Remove-Item -Path Env:TECHINFOCARE_PROFILE -ErrorAction SilentlyContinue
    $env:TECHINFOCARE_LANG = 'pt'

    foreach ($name in @('Core', 'Console', 'Navigation', 'GuiHost', 'Agent', 'Menus')) {
        Import-Module -Name (Join-Path $root "modules/$name.psm1") -Force -DisableNameChecking -Global
    }

    # Stubs: the confirmation answer and the console pause are controlled by the tests.
    $global:WinForgeTestConfirmAnswer = $false
    function global:Confirm-WinForgeAction { param ([string]$Message, [string]$DefaultKey, [string]$YesLabel, [string]$NoLabel, [switch]$Danger) return [bool]$global:WinForgeTestConfirmAnswer }
    function global:Wait-WinForgeKey { param ([string]$Message) }
    $global:WinForgeTestMutationRan = $false
    function global:Invoke-FakeMutation { $global:WinForgeTestMutationRan = $true }
}

AfterAll {
    Remove-Item -LiteralPath $script:TestData -Recurse -Force -ErrorAction SilentlyContinue
}

Describe 'Profile classification' {
    It 'classifies every navigation item, with no hole' {
        $items = @(Get-WinForgeNavigation | ForEach-Object { $_.Items })
        $source = [System.IO.File]::ReadAllText((Join-Path $root 'modules/Navigation.psm1'))
        $tableIds = @([regex]::Matches($source, '"([a-z]+\.[a-z0-9-]+)"\s*=\s*"(Read|Mutation)"') | ForEach-Object { $_.Groups[1].Value } | Sort-Object -Unique)
        $itemIds = @($items | ForEach-Object { [string]$_.Id } | Sort-Object -Unique)

        $items.Count | Should -BeGreaterThan 90
        ($tableIds -join ' ') | Should -Be ($itemIds -join ' ')
        @($items | Where-Object { $_.Access -notin @('Read', 'Mutation') }).Count | Should -Be 0
    }

    It 'unknown or unclassified command counts as mutation (fail-closed)' {
        Get-WinForgeCommandAccess -Command 'Invoke-SomethingNew' | Should -Be 'Mutation'
        Get-WinForgeCommandAccess -Command '' | Should -Be 'Mutation'
        Get-WinForgeNavAccess -Id 'new.item' | Should -Be 'Mutation'
        Get-WinForgeShortcutAccess -Name 'SomethingNew' | Should -Be 'Mutation'
    }

    It 'embedded mutation stays mutation' {
        Get-WinForgeCommandAccess -Command 'Invoke-WinForgeDismAndSfc -Embedded -PassThru' | Should -Be 'Mutation'
        Get-WinForgeCommandAccess -Command 'Invoke-WinForgeTweakToggle -Tweak x -AlreadyConfirmed' | Should -Be 'Mutation'
        Get-WinForgeCommandAccess -Command 'Invoke-WinForgeReport' | Should -Be 'Read'
    }
}

Describe 'Servidor profile gate' {
    BeforeEach { [void](Initialize-WinForgeProfile -Profile Servidor) }

    It 'refuses mutation before running, allows reading' {
        { Assert-WinForgeProfileAllows -Access Mutation -Name 'Invoke-WinForgeRecommendedMaintenance' } | Should -Throw '*Perfil Servidor*'
        Assert-WinForgeProfileAllows -Access Read -Name 'Invoke-WinForgeReport' | Should -BeTrue
        { Confirm-WinForgeProfileMutation -Access Mutation -Name 'cleanup.quick' } | Should -Throw '*Perfil Servidor*'
    }

    It 'generic Core mutators refuse in Servidor' {
        { Set-WinForgeRegistryDWord -Path 'HKCU:\Software\WinForgeTest' -Name 'X' -Value 1 } | Should -Throw '*Perfil Servidor*'
        { Remove-WinForgeItem -Path $script:TestData } | Should -Throw '*Perfil Servidor*'
        { Invoke-WinForgeNative -FilePath 'cipher.exe' -Arguments @('/w:C:\') } | Should -Throw '*Perfil Servidor*'
        { Restart-WinForgeExplorerShell } | Should -Throw '*Perfil Servidor*'
    }

    It 'console dispatch does not run a mutation item' {
        $global:WinForgeTestMutationRan = $false
        $item = [PSCustomObject]@{ Id = 'fake.mutation'; Label = 'Fake'; Kind = 'Action'; Command = 'Invoke-FakeMutation'; Shortcut = '' }
        Invoke-WinForgeNavItem -Item $item
        $global:WinForgeTestMutationRan | Should -BeFalse
    }

    It 'background reader refuses mutation commands' {
        $reader = [PSCustomObject]@{ Ps = $null; Runspace = $null; ModuleRoot = ''; Modules = @(); Command = ''; StartedAt = $null; Watch = $null; Async = $null }
        Start-WinForgeGuiRead -Reader $reader -Command 'Invoke-WinForgeRecommendedMaintenance' | Should -BeFalse
    }

    It 'agent action ids are read-only in Servidor' {
        foreach ($id in @(Get-WinForgeAgentActionIds)) {
            Get-WinForgeNavAccess -Id $id | Should -Be 'Read'
        }
    }

    It 'IPC window request outside the profile allowlist is dropped' {
        $path = Get-WinForgeWindowRequestPath
        $now = (Get-Date).ToString('o', [System.Globalization.CultureInfo]::InvariantCulture)
        Write-WinForgeStateJson -Path $path -InputObject ([ordered]@{ Action = 'maintenance.recommended'; At = $now; Root = ''; App = '' })
        (Receive-WinForgeWindowRequest).Action | Should -Be ''

        Write-WinForgeStateJson -Path $path -InputObject ([ordered]@{ Action = 'diagnostics.pending-reboot'; At = $now; Root = ''; App = '' })
        (Receive-WinForgeWindowRequest).Action | Should -Be 'diagnostics.pending-reboot'

        Write-WinForgeStateJson -Path $path -InputObject ([ordered]@{ Action = 'software.uninstall'; At = $now; Root = ''; App = '' })
        (Receive-WinForgeWindowRequest).Action | Should -Be ''
    }
}

Describe 'Profile resolution' {
    It 'Windows Server forces Servidor even when Casa is requested' {
        Initialize-WinForgeProfile -Profile Casa -WindowsServer | Should -Be 'Servidor'
        Get-WinForgeProfile | Should -Be 'Servidor'
    }

    It 'default without choice is Casa' {
        Remove-Item -Path Env:TECHINFOCARE_PROFILE -ErrorAction SilentlyContinue
        [void](Set-WinForgeSetting -Name 'Profile' -Value '')
        Initialize-WinForgeProfile | Should -Be 'Casa'
    }
}

Describe 'Tecnico profile confirmation' {
    BeforeEach {
        [void](Initialize-WinForgeProfile -Profile Tecnico)
        $global:WinForgeTestConfirmAnswer = $false
    }

    It 'mutation without explicit confirmation does not run' {
        Confirm-WinForgeProfileMutation -Access Mutation -Name 'cleanup.quick' -Label 'Limpeza rápida' | Should -BeFalse
        { Assert-WinForgeProfileAllows -Access Mutation -Name 'cleanup.quick' } | Should -Throw '*confirmação explícita*'
    }

    It 'confirmed mutation runs and covers the embedded flow' {
        $global:WinForgeTestConfirmAnswer = $true
        Confirm-WinForgeProfileMutation -Access Mutation -Name 'maintenance.recommended' -Label 'Otimizar' | Should -BeTrue
        Assert-WinForgeProfileAllows -Access Mutation -Name 'Invoke-WinForgeDismAndSfc -Embedded' | Should -BeTrue
    }

    It 'reading needs no confirmation' {
        Confirm-WinForgeProfileMutation -Access Read -Name 'diagnostics.report' | Should -BeTrue
    }
}

Describe 'Casa profile keeps current behavior' {
    It 'mutation passes without confirmation' {
        [void](Initialize-WinForgeProfile -Profile Casa)
        Confirm-WinForgeProfileMutation -Access Mutation -Name 'cleanup.quick' | Should -BeTrue
        Assert-WinForgeProfileAllows -Access Mutation -Name 'cleanup.quick' | Should -BeTrue
    }
}
