# SPDX-License-Identifier: GPL-3.0-only
# Copyright (C) 2026 Guilherme Henn
# Pester 5 tests for the PDF laudo (TechInfoCare 4, lotes 18 e 29). Fictional findings/sections and
# fictional browsers only; no real browser and no real machine data are touched.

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

Describe 'Laudo PDF browser fallback (lote 29, fictional)' {
    It 'orders standard candidates Edge, Chrome, then Brave' {
        $roots = @('C:\Program Files', 'C:\Program Files (x86)', 'C:\Users\Teste\AppData\Local')
        $candidates = @(Get-WinForgeLaudoBrowserCandidates -Roots $roots)
        $normalized = @($candidates | ForEach-Object { ([string]$_.Path) -replace '/', '\' })

        $candidates.Count | Should -Be 9
        @($candidates | ForEach-Object { $_.Name } | Select-Object -Unique) |
            Should -Be @('Microsoft Edge', 'Google Chrome', 'Brave')
        $normalized[0] | Should -Be 'C:\Program Files\Microsoft\Edge\Application\msedge.exe'
        $normalized[3] | Should -Be 'C:\Program Files\Google\Chrome\Application\chrome.exe'
        $normalized[6] | Should -Be 'C:\Program Files\BraveSoftware\Brave-Browser\Application\brave.exe'
        $normalized[8] | Should -Be 'C:\Users\Teste\AppData\Local\BraveSoftware\Brave-Browser\Application\brave.exe'
    }

    It 'keeps only existing browsers, deduplicated and in fallback order' {
        $candidates = @(
            [PSCustomObject]@{ Name = 'Microsoft Edge'; Path = 'C:\Edge\msedge.exe' },
            [PSCustomObject]@{ Name = 'Microsoft Edge'; Path = 'c:\edge\msedge.exe' },
            [PSCustomObject]@{ Name = 'Google Chrome'; Path = 'C:\Chrome\chrome.exe' },
            [PSCustomObject]@{ Name = 'Brave'; Path = 'C:\Brave\brave.exe' }
        )
        $existing = @('C:\Brave\brave.exe', 'C:\Edge\msedge.exe')
        $found = @(Find-WinForgeLaudoBrowsers -Candidates $candidates -PathExists {
            param($Path) $existing -contains $Path
        })

        @($found | ForEach-Object { $_.Name }) | Should -Be @('Microsoft Edge', 'Brave')
    }

    It 'builds headless arguments with quoted absolute paths and an escaped file URI' {
        $htmlPath = Join-Path $script:TestData 'laudo teste #1.html'
        $pdfPath = Join-Path $script:TestData 'laudo teste.pdf'
        $profileDir = Join-Path $script:TestData 'perfil temporário'
        $arguments = @(Get-WinForgeLaudoBrowserArguments -HtmlPath $htmlPath -PdfPath $pdfPath -ProfileDir $profileDir)

        $arguments[0] | Should -Be '--headless=new'
        $arguments | Should -Contain '--disable-gpu'
        $arguments | Should -Contain '--no-first-run'
        $arguments | Should -Contain '--no-default-browser-check'
        $arguments | Should -Contain "--user-data-dir=`"$([System.IO.Path]::GetFullPath($profileDir))`""
        $arguments | Should -Contain "--print-to-pdf=`"$([System.IO.Path]::GetFullPath($pdfPath))`""
        $arguments[-1] | Should -Match '^file:///'
        $arguments[-1] | Should -Match 'laudo%20teste%20%231\.html$'

        $commandLine = ConvertTo-WinForgeLaudoCommandLine -Arguments $arguments
        $commandLine | Should -Match ([regex]::Escape("--print-to-pdf=`"$([System.IO.Path]::GetFullPath($pdfPath))`""))
        $commandLine | Should -Not -Match 'print-to-pdf=\\"'
    }

    It 'tries Edge, then Chrome, and stops before Brave after a success' {
        $browsers = @(
            [PSCustomObject]@{ Name = 'Microsoft Edge'; Path = 'C:\Edge\msedge.exe' },
            [PSCustomObject]@{ Name = 'Google Chrome'; Path = 'C:\Chrome\chrome.exe' },
            [PSCustomObject]@{ Name = 'Brave'; Path = 'C:\Brave\brave.exe' }
        )
        $tried = New-Object System.Collections.ArrayList
        $problem = ConvertTo-WinForgeLaudoPdf -HtmlPath 'C:\Teste\laudo.html' -PdfPath 'C:\Teste\laudo.pdf' `
            -Browsers $browsers -Attempt {
                param($Browser)
                [void]$tried.Add([string]$Browser.Name)
                if ($Browser.Name -eq 'Microsoft Edge') {
                    return [PSCustomObject]@{
                        Success = $false
                        Problem = 'Microsoft Edge terminou sem gerar o PDF (código de saída 0)'
                    }
                }
                return [PSCustomObject]@{ Success = $true; Problem = '' }
            }

        $problem | Should -Be ''
        @($tried) | Should -Be @('Microsoft Edge', 'Google Chrome')
    }

    It 'reports every browser failure with its exit code when the whole queue fails' {
        $browsers = @(
            [PSCustomObject]@{ Name = 'Microsoft Edge'; Path = 'C:\Edge\msedge.exe' },
            [PSCustomObject]@{ Name = 'Google Chrome'; Path = 'C:\Chrome\chrome.exe' },
            [PSCustomObject]@{ Name = 'Brave'; Path = 'C:\Brave\brave.exe' }
        )
        $problem = ConvertTo-WinForgeLaudoPdf -HtmlPath 'C:\Teste\laudo.html' -PdfPath 'C:\Teste\laudo.pdf' `
            -Browsers $browsers -Attempt {
                param($Browser)
                $code = switch ([string]$Browser.Name) {
                    'Microsoft Edge' { 0 }
                    'Google Chrome' { 21 }
                    default { 3 }
                }
                return [PSCustomObject]@{
                    Success = $false
                    Problem = "$($Browser.Name) falhou ao gerar o PDF (código de saída $code)"
                }
            }

        $problem | Should -Match 'Microsoft Edge.*código de saída 0'
        $problem | Should -Match 'Google Chrome.*código de saída 21'
        $problem | Should -Match 'Brave.*código de saída 3'
        $problem.IndexOf('Microsoft Edge') | Should -BeLessThan $problem.IndexOf('Google Chrome')
        $problem.IndexOf('Google Chrome') | Should -BeLessThan $problem.IndexOf('Brave')
    }

    It 'waits for a non-empty stable PDF and rejects an empty file' {
        $dir = Join-Path $script:TestData 'pdf-wait'
        [void](New-Item -Path $dir -ItemType Directory -Force)
        $ready = Join-Path $dir 'pronto.pdf'
        $empty = Join-Path $dir 'vazio.pdf'
        Set-Content -LiteralPath $ready -Value '%PDF-ficticio' -Encoding ASCII
        [void](New-Item -Path $empty -ItemType File -Force)

        Wait-WinForgeLaudoPdfFile -PdfPath $ready -TimeoutMilliseconds 1000 -PollMilliseconds 10 |
            Should -BeTrue
        Wait-WinForgeLaudoPdfFile -PdfPath $empty -TimeoutMilliseconds 50 -PollMilliseconds 10 |
            Should -BeFalse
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
