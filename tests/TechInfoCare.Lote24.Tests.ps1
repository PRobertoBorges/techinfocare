# SPDX-License-Identifier: GPL-3.0-only
# Copyright (C) 2026 Guilherme Henn
# Pester 5 tests for lote 24 (ajustes do teste real no BRGS, 31/12/2026): download em blocos com
# fallback de 403, leituras em paralelo, plural de verdade, botão Instalar no Sobre e firewall
# da auditoria pro sem chamada por regra. Dados fictícios, sem rede.

BeforeAll {
    $root = Split-Path -Parent $PSScriptRoot
    $script:Root = $root
    $env:TECHINFOCARE_LANG = 'pt'
    foreach ($name in @('Core', 'Console', 'Network', 'GuiHost', 'Navigation', 'Install', 'Audit')) {
        Import-Module -Name (Join-Path $root "modules/$name.psm1") -Force -DisableNameChecking -Global
    }
}

Describe 'Speed download in blocks' {
    It 'plans 100 MB as blocks within the endpoint limit' {
        $plan = @(Get-WinForgeDownloadChunkPlan -MaxBytes 100000000)
        ($plan | Measure-Object -Sum).Sum | Should -Be 100000000
        ($plan | Measure-Object -Maximum).Maximum | Should -BeLessOrEqual 25000000
    }
    It 'halves the block after a 403, down to the floor' {
        Get-WinForgeNextChunkBytes -ChunkBytes 25000000 | Should -Be 12500000
        Get-WinForgeNextChunkBytes -ChunkBytes 1500000 | Should -Be 1000000
        Get-WinForgeNextChunkBytes -ChunkBytes 1000000 | Should -Be 0
    }
    It 'identifies itself with its own User-Agent and keeps latency in the partial result' {
        $source = [System.IO.File]::ReadAllText((Join-Path $script:Root 'modules/Network.psm1'))
        $source | Should -Match 'UserAgent\.ParseAdd\("TechInfoCare/'
        $source | Should -Match 'Measure-WinForgeSpeedLatencyOnly'
        $source | Should -Match '\$latencyInfo\.LatencyMs'
        $source | Should -Match '\$latencyInfo\.JitterMs'
    }
}

Describe 'Parallel reads' {
    It 'read runs beside read; anything else waits' {
        Get-WinForgeParallelDecision -RunningAccess 'Read' -NewAccess 'Read' | Should -Be 'Background'
        Get-WinForgeParallelDecision -RunningAccess 'Read' -NewAccess 'Mutation' | Should -Be 'Wait'
        Get-WinForgeParallelDecision -RunningAccess 'Mutation' -NewAccess 'Read' | Should -Be 'Wait'
        Get-WinForgeParallelDecision -RunningAccess 'Mutation' -NewAccess 'Mutation' | Should -Be 'Wait'
        Get-WinForgeParallelDecision -RunningAccess '' -NewAccess 'Mutation' | Should -Be 'Allow'
    }
}

Describe 'Real singular and plural' {
    It 'no lazy (s) or (ões) in screen text' {
        $files = @(Get-ChildItem -Path (Join-Path $script:Root 'modules'), (Join-Path $script:Root 'gui') -Filter '*.ps*' -File)
        $files += @(Get-ChildItem -Path $script:Root -Filter '*.ps1' -File)
        $offenders = @()
        foreach ($file in $files) {
            foreach ($line in [System.IO.File]::ReadAllLines($file.FullName)) {
                if ($line.TrimStart().StartsWith('#')) { continue }
                if ($line -match 'argument\(s\)|argumento\(s\)') { continue }
                if ($line -match '\(s\)|\(ões\)|\(is\)') { $offenders += "$($file.Name): $line" }
            }
        }
        $offenders | Should -BeNullOrEmpty
    }
    It 'counts agree' {
        Format-WinForgeCount -Count 1 -One 'regra' -Many 'regras' | Should -Be '1 regra'
        Format-WinForgeCount -Count 2 -One 'regra' -Many 'regras' | Should -Be '2 regras'
        Format-WinForgeCount -Count 0 -One 'exclusão' -Many 'exclusões' | Should -Be '0 exclusões'
    }
}

Describe 'Install button in About' {
    It 'navigation has app.install as Mutation, 123 items' {
        $items = @(Get-WinForgeNavigation | ForEach-Object { $_.Items })
        $items.Count | Should -Be 123
        $install = @($items | Where-Object { $_.Id -eq 'app.install' })[0]
        $install.Command | Should -Be 'Install-WinForgeApp'
        Get-WinForgeCommandAccess -Command 'Install-WinForgeApp' | Should -Be 'Mutation'
    }
    It 'state text no longer tells the user to open the .cmd by hand' {
        $source = [System.IO.File]::ReadAllText((Join-Path $script:Root 'modules/Install.psm1'))
        $source | Should -Not -Match 'abra o TechInfoCare-Setup\.cmd desta pasta'
        $source | Should -Match 'function Install-WinForgeApp'
    }
}

Describe 'Pro audit firewall without per-rule calls' {
    It 'reads address and port filters once, crossed by InstanceID' {
        $source = [System.IO.File]::ReadAllText((Join-Path $script:Root 'modules/Audit.psm1'))
        $source | Should -Match 'Get-NetFirewallAddressFilter -All'
        $source | Should -Match 'Get-NetFirewallPortFilter -All'
        $source | Should -Not -Match '\$rule \| Get-NetFirewall'
    }
}
