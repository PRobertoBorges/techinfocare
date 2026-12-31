# SPDX-License-Identifier: GPL-3.0-only
# Copyright (C) 2026 Guilherme Henn
# Pester 5 tests for the PDF laudo (TechInfoCare 4, lote 18). Fictional findings/sections only;
# -NoPdf keeps Edge out of the test, so no browser and no real machine data are touched.

BeforeAll {
    $root = Split-Path -Parent $PSScriptRoot
    $script:Root = $root
    $script:TestData = Join-Path ([System.IO.Path]::GetTempPath()) "TechInfoCare-laudo-tests-$PID"
    $env:LOCALAPPDATA = $script:TestData
    Remove-Item -Path Env:TECHINFOCARE_PROFILE -ErrorAction SilentlyContinue
    $env:TECHINFOCARE_LANG = 'pt'

    foreach ($name in @('Core', 'Console', 'Audit', 'Reports', 'Navigation')) {
        Import-Module -Name (Join-Path $root "modules/$name.psm1") -Force -DisableNameChecking -Global
    }

    $script:Findings = @(
        [PSCustomObject]@{ Id = 'ok.1'; Area = 'Sistema'; Title = 'Tudo certo'; Risk = 'Ok'; Evidence = 'Nada pendente.'; Recommendation = '' },
        [PSCustomObject]@{ Id = 'crit.1'; Area = 'Proteção'; Title = 'Antivírus desligado'; Risk = 'Critico'; Evidence = 'senha: segredo123 no PC BRGS-TESTE, ip 192.168.10.23'; Recommendation = 'Religue já.' }
    )
    $script:Sections = @(
        @{ Title = 'Sistema'; Columns = $false; Items = @(
            @{ Label = 'Usuário'; Value = 'paulo.teste'; Privacy = 'Identidade' },
            @{ Label = 'Windows'; Value = 'Windows 11 (build 26320)' }
        ) }
    )
}

AfterAll {
    Remove-Item -LiteralPath $script:TestData -Recurse -Force -ErrorAction SilentlyContinue
}

Describe 'Laudo file name' {
    It 'uses TechInfoCare-laudo-AAAAMMDD-HHMM.pdf' {
        $when = [datetime]'2026-12-31 17:05:00'
        Get-WinForgeLaudoFileName -When $when | Should -Be 'TechInfoCare-laudo-20261231-1705.pdf'
        Get-WinForgeLaudoFileName -When $when -Base | Should -Be 'TechInfoCare-laudo-20261231-1705'
    }
}

Describe 'Laudo HTML' {
    BeforeEach { [void](Initialize-WinForgeProfile -Profile Casa) }

    It 'has brand, risk summary and findings from worst to OK, masked, without the planted secret' {
        $privacy = Resolve-WinForgeReportPrivacy
        $html = ConvertTo-WinForgeLaudoHtml `
            -Sections @(Protect-WinForgeReportSections -Sections $script:Sections -Privacy $privacy) `
            -Findings @(Protect-WinForgeLaudoFindings -Findings $script:Findings -Privacy $privacy) `
            -Build '4.0.0' -PrivacyNote (Get-WinForgePrivacyNote -Privacy $privacy) -Profile 'Casa' `
            -When ([datetime]'2026-12-31 17:05:00')

        $html | Should -Match 'TechInfoCare'
        $html | Should -Match '2HBorges'
        $html | Should -Match 'Resumo por faixa de risco'
        $html | Should -Match 'Guilherme Henn'
        $html | Should -Match '@media print'
        $html.IndexOf('Antivírus desligado') | Should -BeLessThan $html.IndexOf('Tudo certo')
        foreach ($secret in @('segredo123', '192.168.10.23', 'paulo.teste')) {
            $html | Should -Not -Match ([regex]::Escape($secret))
        }
    }
}

Describe 'Laudo export without PDF (Edge fallback path)' {
    BeforeEach { [void](Initialize-WinForgeProfile -Profile Servidor) }

    It 'saves HTML and a .sha256 that matches, always masked on Servidor' {
        $dir = Join-Path $script:TestData 'laudo'
        $laudo = Export-WinForgeLaudoPdf -Directory $dir -Sections $script:Sections -Findings $script:Findings `
            -When ([datetime]'2026-12-31 17:05:00') -NoPdf -LocalComplete

        $laudo.Pdf | Should -BeNullOrEmpty
        $laudo.PdfProblem | Should -Not -BeNullOrEmpty
        $laudo.Html | Should -Match 'TechInfoCare-laudo-20261231-1705\.html$'
        Test-Path -LiteralPath $laudo.Html | Should -BeTrue
        $laudo.Privacy.Forced | Should -BeTrue
        @($laudo.Privacy.Include).Count | Should -Be 0

        $expected = (Get-FileHash -LiteralPath $laudo.Html -Algorithm SHA256).Hash.ToLowerInvariant()
        $laudo.Hash | Should -Be $expected
        (Get-Content -LiteralPath $laudo.HashPath -Raw) | Should -Match ([regex]::Escape($expected))

        $html = Get-Content -LiteralPath $laudo.Html -Raw
        $html | Should -Not -Match 'segredo123'
        $html | Should -Not -Match 'paulo\.teste'
    }
}

Describe 'Laudo profile classification' {
    It 'is Read in navigation and command tables' {
        Get-WinForgeNavAccess -Id 'diagnostics.laudo' | Should -Be 'Read'
        Get-WinForgeCommandAccess -Command 'Invoke-WinForgeLaudoPdf' | Should -Be 'Read'
        Get-WinForgeCommandAccess -Command 'Export-WinForgeLaudoPdf' | Should -Be 'Read'
        $item = @(Get-WinForgeNavigation | ForEach-Object { $_.Items } | Where-Object { $_.Id -eq 'diagnostics.laudo' }) | Select-Object -First 1
        $item.Command | Should -Be 'Invoke-WinForgeLaudoPdf'
    }
}
