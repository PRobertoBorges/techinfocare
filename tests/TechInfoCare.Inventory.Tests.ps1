# SPDX-License-Identifier: GPL-3.0-only
# Copyright (C) 2026 Guilherme Henn
# Pester 5 tests for the exportable inventory (TechInfoCare 4, lote 19). Fictional data only:
# JSON format, CSV header/escaping, masking with planted secrets and profile classification.

BeforeAll {
    $root = Split-Path -Parent $PSScriptRoot
    $script:Root = $root
    $script:TestData = Join-Path ([System.IO.Path]::GetTempPath()) "TechInfoCare-inventory-tests-$PID"
    $env:LOCALAPPDATA = $script:TestData
    Remove-Item -Path Env:TECHINFOCARE_PROFILE -ErrorAction SilentlyContinue
    $env:TECHINFOCARE_LANG = 'pt'

    foreach ($name in @('Core', 'Console', 'Audit', 'Office', 'Reports', 'Inventory', 'Navigation')) {
        Import-Module -Name (Join-Path $root "modules/$name.psm1") -Force -DisableNameChecking -Global
    }

    $script:FakeData = @{
        Sistema = [PSCustomObject][ordered]@{ Computador='PC-SECRETO'; Usuario='usuario.secreto'; Windows='Windows 11 Pro'; Build='26100'; Arquitetura='64 bits' }
        Hardware = [PSCustomObject][ordered]@{ CPU='CPU Fictícia'; MemoriaGB=16; PlacaMae='Placa Fictícia'; GPU='GPU Fictícia'; Serial='SERIAL-SECRETO-123' }
        Discos = @([PSCustomObject][ordered]@{ Unidade='C:'; Tipo='Fixo'; TamanhoGB=512; LivreGB=200; Serial='DISCO-SECRETO' })
        Rede = @([PSCustomObject][ordered]@{ Adaptador='Ethernet'; IP='192.168.99.10'; MAC='AA:BB:CC:DD:EE:FF'; Gateway='192.168.99.1'; DNS='192.168.99.1' })
        Programas = @(
            [PSCustomObject][ordered]@{ Nome='Programa, com vírgula'; Versao='1.0'; Editor='Editor "Aspas"'; DataInstalacao='20260101' },
            [PSCustomObject][ordered]@{ Nome='Senha=plantada123'; Versao='2.0'; Editor='Editor'; DataInstalacao='20260102' }
        )
        Office = [PSCustomObject][ordered]@{ Instalado=$true; Versao='16.0.1'; Canal='Atual'; Ativacao='ativado' }
        Certificados = @(
            @{ DaysRemaining = -5 }, @{ DaysRemaining = 10 }, @{ DaysRemaining = 60 }, @{ DaysRemaining = 400 }
        )
        AuditoriaResumo = [PSCustomObject][ordered]@{ Critico=0; Alto=1; Medio=2; Baixo=3; Ok=20; Total=26 }
    }
}

Describe 'Inventory document' {
    It 'has own format, version, date and profile' {
        $privacy = Resolve-WinForgeReportPrivacy
        $document = New-WinForgeInventoryDocument -Data $script:FakeData -Privacy $privacy
        $document.Formato | Should -Be 'TechInfoCare.Inventory'
        $document.Versao | Should -Be 1
        $document.GeradoEm | Should -Match '^\d{4}-\d{2}-\d{2}T'
        $document.Perfil | Should -Be $privacy.Profile
    }

    It 'summarizes certificates by expiry band only' {
        $summary = Get-WinForgeCertificateSummary -Certificates $script:FakeData.Certificados
        $summary.Total | Should -Be 4
        $summary.Vencidos | Should -Be 1
        $summary.Vence30Dias | Should -Be 1
        $summary.Vence90Dias | Should -Be 1
        $summary.EmDia | Should -Be 1
    }
}

Describe 'Inventory CSV' {
    It 'writes header and escapes comma and quotes' {
        $csv = ConvertTo-WinForgeInventoryCsv -Rows $script:FakeData.Programas -Columns @('Nome','Versao','Editor','DataInstalacao')
        $csv | Should -Match '^Nome,Versao,Editor,DataInstalacao'
        $csv | Should -Match '"Programa, com vírgula"'
        $csv | Should -Match '"Editor ""Aspas"""'
    }
}

Describe 'Inventory export' {
    It 'writes valid JSON and CSVs masked, without planted secrets' {
        $out = Join-Path $script:TestData 'saida'
        $written = Export-WinForgeInventory -Directory $out -Data $script:FakeData
        Test-Path -LiteralPath $written.Json | Should -BeTrue
        $jsonText = Get-Content -LiteralPath $written.Json -Raw -Encoding UTF8
        $parsed = $jsonText | ConvertFrom-Json
        $parsed.Formato | Should -Be 'TechInfoCare.Inventory'
        foreach ($name in @('hardware.csv','discos.csv','rede.csv','programas.csv','office.csv','certificados-resumo.csv','auditoria-resumo.csv')) {
            Test-Path -LiteralPath (Join-Path $written.Folder $name) | Should -BeTrue
        }
        $all = ($written.Files | ForEach-Object { Get-Content -LiteralPath $_ -Raw -Encoding UTF8 }) -join "`n"
        foreach ($secret in @('PC-SECRETO','usuario.secreto','SERIAL-SECRETO-123','DISCO-SECRETO','192.168.99.10','AA:BB:CC:DD:EE:FF','plantada123')) {
            $all | Should -Not -Match ([regex]::Escape($secret))
        }
        $all | Should -Match 'Programa, com vírgula'
    }

    It 'is classified Read in navigation and command table' {
        Get-WinForgeNavAccess -Id 'diagnostics.inventory' | Should -Be 'Read'
        Get-WinForgeCommandAccess -Command 'Export-WinForgeInventory' | Should -Be 'Read'
    }
}
