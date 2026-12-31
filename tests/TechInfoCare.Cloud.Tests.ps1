# SPDX-License-Identifier: GPL-3.0-only
# Copyright (C) 2026 Guilherme Henn
# Pester 5 tests for lote 16 (OneDrive, Teams cache, Outlook add-ins). Fictional data only.

BeforeAll {
    $root = Split-Path -Parent $PSScriptRoot
    $script:Root = $root
    $env:LOCALAPPDATA = Join-Path ([System.IO.Path]::GetTempPath()) "TechInfoCare-cloud-tests-$PID"
    Remove-Item -Path Env:TECHINFOCARE_PROFILE -ErrorAction SilentlyContinue
    $env:TECHINFOCARE_LANG = 'pt'
    foreach ($name in @('Core', 'Console', 'Audit', 'Office', 'Navigation')) {
        Import-Module -Name (Join-Path $root "modules/$name.psm1") -Force -DisableNameChecking -Global
    }
}

Describe 'OneDrive account summary' {
    It 'masks the e-mail and names the account kind' {
        $accounts = @(Get-WinForgeOneDriveAccountSummary -Entries @(
            @{ Name = 'Business1'; UserEmail = 'paulo@empresa.com.br'; UserFolder = 'C:\Users\Paulo\OneDrive - Empresa' },
            @{ Name = 'Personal'; UserEmail = 'alguem@outlook.com'; UserFolder = 'C:\Users\Paulo\OneDrive' }
        ))
        $accounts[0].Kind | Should -Be 'Empresa'
        $accounts[0].Email | Should -Be 'p***@empresa.com.br'
        $accounts[1].Kind | Should -Be 'Pessoal'
        $accounts[1].Email | Should -Be 'a***@outlook.com'
    }
    It 'returns empty for an invalid e-mail instead of inventing one' {
        ConvertTo-WinForgeMaskedEmail -Email 'sem-arroba' | Should -Be ''
        ConvertTo-WinForgeMaskedEmail -Email '' | Should -Be ''
    }
}

Describe 'Teams cache plan allowlist' {
    It 'keeps only known cache folders' {
        $plan = @(Get-WinForgeTeamsCachePlan -Entries @(
            @{ Name = 'TeamsNovo'; Label = 'novo'; Path = 'C:\cache\teams'; Bytes = 100 },
            @{ Name = 'Documentos'; Label = 'docs'; Path = 'C:\Users\Paulo\Documents'; Bytes = 999 },
            @{ Name = 'TeamsClassicoCache'; Label = 'classico'; Path = ''; Bytes = 50 }
        ))
        $plan.Count | Should -Be 1
        $plan[0].Name | Should -Be 'TeamsNovo'
    }
}

Describe 'Outlook add-in state' {
    It 'reads LoadBehavior' {
        (Get-WinForgeOutlookAddinState -LoadBehavior 3).Enabled | Should -BeTrue
        (Get-WinForgeOutlookAddinState -LoadBehavior 2).Enabled | Should -BeFalse
        (Get-WinForgeOutlookAddinState -LoadBehavior 0).Enabled | Should -BeFalse
        (Get-WinForgeOutlookAddinState -LoadBehavior $null).Text | Should -Match 'não foi possível'
    }
    It 'decodes a readable name from a binary disabled item and stays honest otherwise' {
        $bytes = [System.Text.Encoding]::Unicode.GetBytes("xx Contoso.Addin yy")
        ConvertFrom-WinForgeDisabledItemValue -Value $bytes | Should -Match 'Contoso'
        ConvertFrom-WinForgeDisabledItemValue -Value ([byte[]](1, 2, 3, 4)) | Should -Be ''
    }
}

Describe 'Profile classification (lote 16)' {
    It 'classifies the four new items' {
        Get-WinForgeNavAccess -Id 'diagnostics.onedrive' | Should -Be 'Read'
        Get-WinForgeNavAccess -Id 'diagnostics.teams-cache' | Should -Be 'Mutation'
        Get-WinForgeNavAccess -Id 'diagnostics.outlook-addins' | Should -Be 'Read'
        Get-WinForgeNavAccess -Id 'diagnostics.outlook-addins-enable' | Should -Be 'Mutation'
        Get-WinForgeCommandAccess -Command 'Show-WinForgeOneDriveStatus' | Should -Be 'Read'
        Get-WinForgeCommandAccess -Command 'Clear-WinForgeTeamsCache' | Should -Be 'Mutation'
        Get-WinForgeCommandAccess -Command 'Enable-WinForgeOutlookAddin' | Should -Be 'Mutation'
    }
}
