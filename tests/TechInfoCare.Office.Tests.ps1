# SPDX-License-Identifier: GPL-3.0-only
# Copyright (C) 2026 Guilherme Henn
# Pester 5 tests for the Office module (TechInfoCare 4, lote 14). Fictional data only:
# assessment, event grouping, cache plan allowlist, repair arguments, OST/PST size risk
# and profile classification of the six items. No real machine is touched.

BeforeAll {
    $root = Split-Path -Parent $PSScriptRoot
    $script:Root = $root
    $env:LOCALAPPDATA = Join-Path ([System.IO.Path]::GetTempPath()) "TechInfoCare-office-tests-$PID"
    Remove-Item -Path Env:TECHINFOCARE_PROFILE -ErrorAction SilentlyContinue
    $env:TECHINFOCARE_LANG = 'pt'
    foreach ($name in @('Core', 'Console', 'Audit', 'Office', 'Navigation')) {
        Import-Module -Name (Join-Path $root "modules/$name.psm1") -Force -DisableNameChecking -Global
    }
}

Describe 'Office assessment' {
    It 'reports a healthy Click-to-Run install' {
        $data = @{ Installed = $true; Kind = 'ClickToRun'; Version = '16.0.1'; Platform = 'x64'; Channel = 'Atual'; UpdatesEnabled = $true; Licensed = $true; Apps = @('Word', 'Excel') }
        $result = Get-WinForgeOfficeAssessment -Data $data
        $result.Verdict | Should -Match 'em ordem'
        @($result.Lines | Where-Object { $_.Level -in @('Warn', 'Bad') }).Count | Should -Be 0
    }
    It 'flags updates off and no activation' {
        $data = @{ Installed = $true; Kind = 'ClickToRun'; Version = '16.0.1'; Platform = 'x86'; UpdatesEnabled = $false; Licensed = $false }
        $result = Get-WinForgeOfficeAssessment -Data $data
        $result.Verdict | Should -Match 'atenção'
        @($result.Lines | Where-Object { $_.Level -in @('Warn', 'Bad') }).Count | Should -BeGreaterThan 1
    }
    It 'says not found when absent' {
        $result = Get-WinForgeOfficeAssessment -Data @{ Installed = $false }
        $result.Verdict | Should -Match 'Nenhuma instalação'
    }
}

Describe 'Office event grouping' {
    It 'groups by source and id with count and last occurrence' {
        $now = Get-Date
        $events = @(
            [PSCustomObject]@{ ProviderName = 'Microsoft Office'; Id = 1000; TimeCreated = $now.AddDays(-2); Message = "falha   um" },
            [PSCustomObject]@{ ProviderName = 'Microsoft Office'; Id = 1000; TimeCreated = $now.AddDays(-1); Message = 'falha um' },
            [PSCustomObject]@{ ProviderName = 'Outlook'; Id = 27; TimeCreated = $now; Message = ('x' * 300) }
        )
        $groups = @(Group-WinForgeOfficeEvents -Events $events)
        $groups.Count | Should -Be 2
        $groups[0].Count | Should -Be 2
        $groups[0].Last | Should -Be $now.AddDays(-1)
        $groups[1].Message.Length | Should -BeLessOrEqual 160
    }
}

Describe 'Office cache plan' {
    It 'keeps only known cache folders' {
        $entries = @(
            @{ Name = 'OfficeFileCache'; Label = 'a'; Path = 'C:\cache'; Bytes = 10 },
            @{ Name = 'Documents'; Label = 'b'; Path = 'C:\docs'; Bytes = 999 },
            @{ Name = 'RoamCache'; Label = 'c'; Path = ''; Bytes = 5 }
        )
        $plan = @(Get-WinForgeOfficeCachePlan -Entries $entries)
        $plan.Count | Should -Be 1
        $plan[0].Name | Should -Be 'OfficeFileCache'
    }
}

Describe 'Office repair arguments' {
    It 'builds the official Click-to-Run repair command' {
        Get-WinForgeOfficeRepairArguments -Platform 'x64' -Culture 'pt-BR' -Type 'QuickRepair' |
            Should -Be 'scenario=Repair platform=x64 culture=pt-br RepairType=QuickRepair DisplayLevel=True forceappshutdown=False'
        Get-WinForgeOfficeRepairArguments -Platform 'x86' -Culture '' -Type 'FullRepair' |
            Should -Match 'platform=x86 culture=pt-br RepairType=FullRepair'
    }
    It 'never forces apps to shut down' {
        Get-WinForgeOfficeRepairArguments | Should -Match 'forceappshutdown=False'
    }
}

Describe 'OST/PST size risk' {
    It 'classifies by size' {
        Get-WinForgeOfficeDataFileRisk -Bytes 1GB | Should -Be 'Ok'
        Get-WinForgeOfficeDataFileRisk -Bytes 25GB | Should -Be 'Atencao'
        Get-WinForgeOfficeDataFileRisk -Bytes 48GB | Should -Be 'Critico'
    }
}

Describe 'Profile classification of the Office items' {
    It 'classifies reads and mutations' {
        Get-WinForgeNavAccess -Id 'diagnostics.office-audit' | Should -Be 'Read'
        Get-WinForgeNavAccess -Id 'diagnostics.office-errors' | Should -Be 'Read'
        Get-WinForgeNavAccess -Id 'diagnostics.office-cache' | Should -Be 'Mutation'
        Get-WinForgeNavAccess -Id 'diagnostics.office-repair' | Should -Be 'Mutation'
        Get-WinForgeNavAccess -Id 'diagnostics.office-data' | Should -Be 'Read'
        Get-WinForgeNavAccess -Id 'diagnostics.office-data-repair' | Should -Be 'Mutation'
        Get-WinForgeCommandAccess -Command 'Show-WinForgeOfficeAudit' | Should -Be 'Read'
        Get-WinForgeCommandAccess -Command 'Clear-WinForgeOfficeCache' | Should -Be 'Mutation'
    }
    It 'has no mutator in the read-only collectors' {
        $source = [System.IO.File]::ReadAllText((Join-Path $script:Root 'modules/Office.psm1'))
        $audit = $source.Substring($source.IndexOf('function Get-WinForgeOfficeData'), $source.IndexOf('function Show-WinForgeOfficeErrors') - $source.IndexOf('function Get-WinForgeOfficeData'))
        $audit | Should -Not -Match 'Remove-Item|Rename-Item|Copy-Item|Start-Process|Set-ItemProperty'
    }
}
