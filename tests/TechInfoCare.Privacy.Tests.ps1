# SPDX-License-Identifier: GPL-3.0-only
# Copyright (C) 2026 Guilherme Henn
# Pester 5 tests for report/support-package privacy (TechInfoCare 4, Fase 2, lote 9). Run on Linux with
# fictional data only: masking decisions, per-category opt-in, the support plan inventory, masked copies and
# the recorded choice. No real report, package, user or machine data is touched.

BeforeAll {
    $root = Split-Path -Parent $PSScriptRoot
    $script:Root = $root
    $script:TestData = Join-Path ([System.IO.Path]::GetTempPath()) "TechInfoCare-privacy-tests-$PID"
    $env:LOCALAPPDATA = $script:TestData
    Remove-Item -Path Env:TECHINFOCARE_PROFILE -ErrorAction SilentlyContinue
    $env:TECHINFOCARE_LANG = 'pt'

    foreach ($name in @('Core', 'Console', 'Reports')) {
        Import-Module -Name (Join-Path $root "modules/$name.psm1") -Force -DisableNameChecking -Global
    }

    # Stubs controlled by the tests: the multi-select answer (categories picked, or $null = cancelled).
    $global:WinForgeTestPicked = @()
    $global:WinForgeTestSelectCalls = 0
    $global:WinForgeTestSelectOptions = @()
    function global:Read-WinForgeMultiSelect {
        param ([string]$Message, [object[]]$Options, [switch]$NoSelectAll, [switch]$AllowNone, [string]$ConfirmLabel, [string]$CancelLabel)
        $global:WinForgeTestSelectCalls++
        $global:WinForgeTestSelectOptions = @($Options)
        if ($null -eq $global:WinForgeTestPicked) { return $null }
        return @($global:WinForgeTestPicked)
    }

    $script:Sample = @"
usuario paulo.teste no PC BRGS-TESTE, ip 192.168.10.23, mac AA:BB:CC:DD:EE:FF, email paulo@exemplo.com
senha: segredo123 token=abc123 chave 123456-123456-123456-123456-123456-123456-123456-123456
caminho C:\Users\paulo.teste\Docs\relatorio.txt e \\servidor\pasta\arq.txt SSID: CasaWiFi
Serial: ABC123XYZ versao 10.0.26100.1 hora 12:34:56 ipv6 fe80::1ff:fe23:4567
"@

    function script:Protect-Sample {
        param ([string[]]$Include = @())
        return (Protect-WinForgeReportText -Text $script:Sample -Include $Include -UserName 'paulo.teste' -ComputerName 'BRGS-TESTE')
    }
}

AfterAll {
    Remove-Item -LiteralPath $script:TestData -Recurse -Force -ErrorAction SilentlyContinue
}

Describe 'Masking by default' {
    BeforeEach { [void](Initialize-WinForgeProfile -Profile Casa) }

    It 'masks identity, paths, network, serial and email, keeping version and time readable' {
        $masked = Protect-Sample
        foreach ($secret in @('paulo.teste', 'BRGS-TESTE', '192.168.10.23', 'AA:BB:CC:DD:EE:FF', 'paulo@exemplo.com', 'CasaWiFi', 'ABC123XYZ', 'segredo123', 'abc123')) {
            $masked | Should -Not -Match ([regex]::Escape($secret))
        }
        $masked | Should -Match '10\.0\.26100\.1'
        $masked | Should -Match '12:34:56'
        $masked | Should -Match 'relatorio\.txt'
    }

    It 'never lets a secret through, even with every category included' {
        $all = @((Get-WinForgeReportPrivacyCategories) | ForEach-Object { $_.Key })
        $masked = Protect-Sample -Include $all
        $masked | Should -Not -Match 'segredo123'
        $masked | Should -Not -Match '123456-123456'
        $masked | Should -Match 'paulo\.teste'
        $masked | Should -Match '192\.168\.10\.23'
        $wifi = Protect-WinForgeReportText -Text '<keyMaterial>senhaDoWifi</keyMaterial>' -Include $all
        $wifi | Should -Not -Match 'senhaDoWifi'
    }

    It 'opt-in is per category: Rede keeps IP/MAC/SSID and still masks the rest' {
        $masked = Protect-Sample -Include @('Rede')
        $masked | Should -Match '192\.168\.10\.23'
        $masked | Should -Match 'CasaWiFi'
        $masked | Should -Not -Match 'paulo@exemplo\.com'
        $masked | Should -Not -Match 'ABC123XYZ'
    }

    It 'including paths still hides the account name in the user folder' {
        $masked = Protect-Sample -Include @('Caminhos')
        $masked | Should -Match 'Docs'
        $masked | Should -Not -Match 'paulo\.teste'
    }

    It 'unknown categories never become an inclusion' {
        $choice = ConvertTo-WinForgePrivacyChoice -Include @('Rede', 'Tudo', 'senha')
        $choice['Rede'] | Should -BeTrue
        @($choice.Values | Where-Object { $_ }).Count | Should -Be 1
    }
}

Describe 'Profile rules' {
    It 'Servidor forces everything masked, even complete or with categories' {
        [void](Initialize-WinForgeProfile -Profile Servidor -WindowsServer)
        $privacy = Resolve-WinForgeReportPrivacy -Include @('Rede', 'Identidade') -LocalComplete
        $privacy.Forced | Should -BeTrue
        $privacy.Complete | Should -BeFalse
        @($privacy.Include).Count | Should -Be 0
    }

    It 'Servidor is not even asked: the choice comes back empty without a prompt' {
        [void](Initialize-WinForgeProfile -Profile Servidor -WindowsServer)
        $global:WinForgeTestSelectCalls = 0
        $privacy = Read-WinForgePrivacyChoice -What 'o relatório'
        $global:WinForgeTestSelectCalls | Should -Be 0
        @($privacy.Include).Count | Should -Be 0
    }

    It 'Tecnico chooses per category and the options all start unmarked' {
        [void](Initialize-WinForgeProfile -Profile Tecnico)
        $global:WinForgeTestPicked = @('Rede')
        $privacy = Read-WinForgePrivacyChoice -What 'o pacote de suporte'
        @($privacy.Include) | Should -Be @('Rede')
        @($global:WinForgeTestSelectOptions | Where-Object { $_.Selected }).Count | Should -Be 0
    }

    It 'cancelling the choice returns null so nothing is generated' {
        [void](Initialize-WinForgeProfile -Profile Casa)
        $global:WinForgeTestPicked = $null
        Read-WinForgePrivacyChoice -What 'o relatório' | Should -BeNullOrEmpty
        $global:WinForgeTestPicked = @()
    }

    It 'the recorded choice lists categories and profile, never values' {
        [void](Initialize-WinForgeProfile -Profile Tecnico)
        $privacy = Resolve-WinForgeReportPrivacy -Include @('Rede')
        Write-WinForgePrivacyLog -Artifact 'relatorio' -Privacy $privacy
        $log = [System.IO.File]::ReadAllText((Join-Path (Get-WinForgeDataPath) 'logs/privacidade.log'))
        $log | Should -Match 'artefato=relatorio perfil=Tecnico incluidas=Rede'
        $log | Should -Not -Match 'paulo|192\.168'
    }
}

Describe 'Report sections' {
    BeforeEach { [void](Initialize-WinForgeProfile -Profile Casa) }

    It 'identity items become (oculto) by default and stay when included' {
        $sections = @(@{ Title = 'Sistema'; Columns = $false; Items = @(
                    @{ Label = 'Usuário'; Value = 'paulo.teste'; Privacy = 'Identidade' },
                    @{ Label = 'Rede'; Value = 'ip 192.168.10.23' }
                ) })
        $masked = @(Protect-WinForgeReportSections -Sections $sections -Privacy (Resolve-WinForgeReportPrivacy))
        $masked[0].Items[0].Value | Should -Be '(oculto)'
        $masked[0].Items[1].Value | Should -Not -Match '192\.168'

        $kept = @(Protect-WinForgeReportSections -Sections $sections -Privacy (Resolve-WinForgeReportPrivacy -Include @('Identidade')))
        $kept[0].Items[0].Value | Should -Be 'paulo.teste'
        # The collected original is not changed by masking.
        $sections[0].Items[0].Value | Should -Be 'paulo.teste'
    }

    It 'the privacy note says what is hidden, or warns on the complete local report' {
        (Get-WinForgePrivacyNote -Privacy (Resolve-WinForgeReportPrivacy)) | Should -Match 'ocultos'
        (Get-WinForgePrivacyNote -Privacy (Resolve-WinForgeReportPrivacy -LocalComplete)) | Should -Match 'completo'
        (Get-WinForgePrivacyNote -Privacy (Resolve-WinForgeReportPrivacy -Include @('Rede'))) | Should -Match 'escolha sua'
    }
}

Describe 'Support package plan and masked copies' {
    BeforeAll {
        $script:FakeData = Join-Path $script:TestData 'fake-data'
        foreach ($folder in @('logs', 'reports')) {
            [void](New-Item -ItemType Directory -Path (Join-Path $script:FakeData $folder) -Force)
        }
        [System.IO.File]::WriteAllText((Join-Path $script:FakeData 'logs/techinfocare-20261231-120000.log'),
            "inicio paulo.teste 192.168.10.23 senha: segredo123`n")
        [System.IO.File]::WriteAllText((Join-Path $script:FakeData 'reports/techinfocare-relatorio-20261231-120000.txt'),
            "Usuário paulo.teste ip 192.168.10.23`n")
        [System.IO.File]::WriteAllText((Join-Path $script:FakeData 'changes.json'),
            '{"path":"C:\\Users\\paulo.teste\\Docs","ip":"192.168.10.23"}')
        [System.IO.File]::WriteAllText((Join-Path $script:FakeData 'settings.json'), '{"Profile":"Casa"}')
    }

    It 'the plan lists what would enter, with sizes and a total, before generating' {
        $plan = Get-WinForgeSupportPackagePlan -DataPath $script:FakeData
        $names = @($plan.Entries | ForEach-Object { $_.Relative })
        $names | Should -Contain 'info.txt'
        $names | Should -Contain 'check.json'
        $names | Should -Contain 'logs/techinfocare-20261231-120000.log'
        $names | Should -Contain 'report/techinfocare-relatorio-20261231-120000.txt'
        $names | Should -Contain 'state/changes.json'
        $plan.TotalBytes | Should -BeGreaterThan 0
        # No backup folder or personal file is ever in the plan.
        @($names | Where-Object { $_ -match 'backup|wifi' }).Count | Should -Be 0
    }

    It 'a copied log/report/history arrives masked, with no secret' {
        foreach ($relative in @('logs/techinfocare-20261231-120000.log', 'reports/techinfocare-relatorio-20261231-120000.txt', 'changes.json')) {
            $target = Join-Path $script:TestData ("masked/" + (Split-Path -Leaf $relative))
            Copy-WinForgeMaskedFile -From (Join-Path $script:FakeData $relative) -To $target -UserName 'paulo.teste' -ComputerName 'BRGS-TESTE'
            $text = [System.IO.File]::ReadAllText($target)
            $text | Should -Not -Match 'paulo\.teste'
            $text | Should -Not -Match '192\.168\.10\.23'
            $text | Should -Not -Match 'segredo123'
        }
    }

    It 'a huge log enters only by its tail' {
        $big = Join-Path $script:FakeData 'logs/techinfocare-big.log'
        [System.IO.File]::WriteAllText($big, ('x' * 600000) + "`nfim do log`n")
        $target = Join-Path $script:TestData 'masked/big.log'
        Copy-WinForgeMaskedFile -From $big -To $target -MaxBytes 524288
        $text = [System.IO.File]::ReadAllText($target)
        $text.Length | Should -BeLessThan 600000
        $text | Should -Match 'fim do log'
        Remove-Item -LiteralPath $big -Force
    }
}
