# SPDX-License-Identifier: GPL-3.0-only
# Copyright (C) 2026 Guilherme Henn
# Pester 5 tests for the read-only audit (TechInfoCare 4, Fase 3, lote 10). Run on Linux with fictional data
# only: risk classification, profile scope, the recorded Tecnico run, report items and masking. No collector
# touches a real machine and no mutator exists in the module to call.

BeforeAll {
    $root = Split-Path -Parent $PSScriptRoot
    $script:Root = $root
    $script:TestData = Join-Path ([System.IO.Path]::GetTempPath()) "TechInfoCare-audit-tests-$PID"
    $env:LOCALAPPDATA = $script:TestData
    Remove-Item -Path Env:TECHINFOCARE_PROFILE -ErrorAction SilentlyContinue
    $env:TECHINFOCARE_LANG = 'pt'

    foreach ($name in @('Core', 'Console', 'Audit', 'Reports', 'Navigation')) {
        Import-Module -Name (Join-Path $root "modules/$name.psm1") -Force -DisableNameChecking -Global
    }

    # A fictional machine with planted problems in every band.
    $script:BadData = @{
        IsServer = $true
        OsCaption = 'Microsoft Windows Server 2022 Standard'
        OsBuild = '20348'
        UptimeDays = 120
        PendingReboot = $true
        Disks = @(@{ Letter = 'C:'; FreePercent = 3.0 }, @{ Letter = 'D:'; FreePercent = 42.0 })
        DiskHealth = @(@{ Failing = $true })
        CriticalServicesStopped = @('wuauserv')
        EventErrors7Days = 80
        AntivirusEnabled = $false
        RealTimeProtectionEnabled = $false
        SignatureAgeDays = 12
        ActiveThreats = 1
        FirewallProfilesOff = @('Public')
        WindowsUpdateDisabled = $true
        LastUpdateAgeDays = 75
        LocalAdminCount = 6
        GuestEnabled = $true
        BuiltinAdminEnabled = $true
        ShareCount = 2
        ShareEveryoneFull = $true
        Smb1Enabled = $true
        PowerShellV2Enabled = $true
        TelnetEnabled = $true
        RdpEnabled = $true
        RdpNlaEnabled = $false
        OfficeVersion = '16.0.17928.20114'
        OfficeChannel = 'Current'
        OfficeLicensed = $false
        OfficeUpdatesEnabled = $false
    }

    $script:GoodData = @{
        IsServer = $false
        OsCaption = 'Microsoft Windows 11 Pro'
        OsBuild = '26100'
        UptimeDays = 2
        PendingReboot = $false
        Disks = @(@{ Letter = 'C:'; FreePercent = 55.0 })
        DiskHealth = @(@{ Failing = $false })
        CriticalServicesStopped = @()
        EventErrors7Days = 0
        AntivirusEnabled = $true
        RealTimeProtectionEnabled = $true
        SignatureAgeDays = 0
        ActiveThreats = 0
        FirewallProfilesOff = @()
        WindowsUpdateDisabled = $false
        LastUpdateAgeDays = 5
        LocalAdminCount = 1
        GuestEnabled = $false
        BuiltinAdminEnabled = $false
        ShareCount = 0
        ShareEveryoneFull = $false
        Smb1Enabled = $false
        PowerShellV2Enabled = $false
        TelnetEnabled = $false
        RdpEnabled = $false
        OfficeVersion = ''
    }
}

AfterAll {
    Remove-Item -LiteralPath $script:TestData -Recurse -Force -ErrorAction SilentlyContinue
}

Describe 'Risk classification' {
    It 'classifies the planted problems into the right bands, worst first' {
        $findings = @(Get-WinForgeAuditFindings -Data $script:BadData -Scope Completa)
        $byId = @{}
        foreach ($finding in $findings) { $byId[$finding.Id] = $finding.Risk }

        $byId['disco.espaco.C:'] | Should -Be 'Critico'
        $byId['disco.saude'] | Should -Be 'Critico'
        $byId['protecao.antivirus'] | Should -Be 'Critico'
        $byId['protecao.ameacas'] | Should -Be 'Critico'
        $byId['rede.compartilhamentos'] | Should -Be 'Critico'
        $byId['legado.smb1'] | Should -Be 'Critico'
        $byId['sistema.tempo-ligado'] | Should -Be 'Alto'
        $byId['servicos.criticos'] | Should -Be 'Alto'
        $byId['eventos.erros'] | Should -Be 'Alto'
        $byId['contas.admins'] | Should -Be 'Alto'
        $byId['contas.convidado'] | Should -Be 'Alto'
        $byId['rede.remota'] | Should -Be 'Alto'
        $byId['legado.telnet'] | Should -Be 'Alto'
        $byId['office.ativacao'] | Should -Be 'Medio'
        $byId['disco.espaco.D:'] | Should -Be 'Ok'

        $order = Get-WinForgeAuditRiskOrder
        $ranks = @($findings | ForEach-Object { $order.IndexOf($_.Risk) })
        $ranks | Should -Be @($ranks | Sort-Object)
    }

    It 'a healthy machine comes back with no Critico, Alto or Medio' {
        $findings = @(Get-WinForgeAuditFindings -Data $script:GoodData -Scope Completa)
        @($findings | Where-Object { $_.Risk -in @('Critico', 'Alto', 'Medio') }).Count | Should -Be 0
        @($findings | Where-Object { $_.Risk -eq 'Ok' }).Count | Should -BeGreaterThan 5
    }

    It 'SMB1 is Alto on a workstation and Critico on a server' {
        $workstation = $script:BadData.Clone()
        $workstation.IsServer = $false
        $finding = @(Get-WinForgeAuditFindings -Data $workstation -Scope Completa | Where-Object { $_.Id -eq 'legado.smb1' })[0]
        $finding.Risk | Should -Be 'Alto'
    }

    It 'unread parts say so instead of passing as OK' {
        $findings = @(Get-WinForgeAuditFindings -Data @{} -Scope Completa)
        @($findings | Where-Object { $_.Evidence -match 'Não foi possível ler' }).Count | Should -BeGreaterThan 3
        @($findings | Where-Object { $_.Risk -eq 'Ok' }).Count | Should -Be 0
    }

    It 'every finding above Baixo carries a recommendation in plain Portuguese' {
        $findings = @(Get-WinForgeAuditFindings -Data $script:BadData -Scope Completa)
        @($findings | Where-Object { $_.Risk -in @('Critico', 'Alto', 'Medio') -and [string]::IsNullOrWhiteSpace($_.Recommendation) }).Count | Should -Be 0
    }

    It 'summary counts every band' {
        $findings = @(Get-WinForgeAuditFindings -Data $script:BadData -Scope Completa)
        $summary = Get-WinForgeAuditSummary -Findings $findings
        $summary.Total | Should -Be $findings.Count
        ($summary.Counts.Values | Measure-Object -Sum).Sum | Should -Be $findings.Count
        Format-WinForgeAuditSummary -Findings $findings | Should -Match 'Crítico:'
    }
}

Describe 'Profile scope' {
    It 'Casa is summarized, Tecnico and Servidor are complete' {
        Get-WinForgeAuditScopeForProfile -Profile Casa | Should -Be 'Resumida'
        Get-WinForgeAuditScopeForProfile -Profile Tecnico | Should -Be 'Completa'
        Get-WinForgeAuditScopeForProfile -Profile Servidor | Should -Be 'Completa'
    }

    It 'the summarized audit leaves out services, events, accounts, shares and legacy' {
        $findings = @(Get-WinForgeAuditFindings -Data $script:BadData -Scope Resumida)
        @($findings | Where-Object { $_.Id -match '^(servicos|eventos|contas|rede|legado)\.' }).Count | Should -Be 0
        @($findings | Where-Object { $_.Id -match '^(sistema|disco|protecao|atualizacao|office)\.' }).Count | Should -BeGreaterThan 5
    }

    It 'the audit item is classified Read and allowed on Servidor' {
        Get-WinForgeNavAccess -Id 'diagnostics.audit' | Should -Be 'Read'
        Get-WinForgeCommandAccess -Command 'Show-WinForgeAudit' | Should -Be 'Read'
        [void](Initialize-WinForgeProfile -Profile Servidor -WindowsServer)
        Assert-WinForgeProfileAllows -Access (Get-WinForgeNavAccess -Id 'diagnostics.audit') -Name 'Show-WinForgeAudit' | Should -BeTrue
        $item = Get-WinForgeNavItem -Id 'diagnostics.audit'
        $item.Command | Should -Be 'Show-WinForgeAudit'
    }

    It 'Tecnico run is recorded with counts only, Casa and Servidor write no audit log' {
        $logPath = Join-Path $script:TestData 'TechInfoCare/logs/auditoria.log'
        Remove-Item -LiteralPath $logPath -Force -ErrorAction SilentlyContinue

        [void](Initialize-WinForgeProfile -Profile Casa)
        [void](Invoke-WinForgeAudit -Data $script:GoodData)
        Test-Path -LiteralPath $logPath | Should -BeFalse

        [void](Initialize-WinForgeProfile -Profile Tecnico)
        [void](Invoke-WinForgeAudit -Data $script:BadData)
        Test-Path -LiteralPath $logPath | Should -BeTrue
        $line = Get-Content -LiteralPath $logPath -Raw
        $line | Should -Match 'AUDITORIA perfil=Tecnico escopo=Completa critico=\d+'
        $line | Should -Not -Match 'Windows Server|20348'
    }
}

Describe 'No mutation path' {
    It 'the module contains no mutating command' {
        $source = [System.IO.File]::ReadAllText((Join-Path $script:Root 'modules/Audit.psm1'))
        foreach ($mutator in @('Set-ItemProperty', 'New-ItemProperty', 'Remove-Item', 'Set-Service', 'Start-Service',
                'Stop-Service', 'Restart-Service', 'Set-MpPreference', 'Start-MpScan', 'Update-MpSignature',
                'Disable-WindowsOptionalFeature', 'Enable-WindowsOptionalFeature', 'Set-SmbShare', 'Remove-SmbShare',
                'Set-NetFirewallProfile', 'Set-LocalUser', 'Disable-LocalUser', 'Invoke-Expression', 'DownloadString',
                'Start-Process', 'Set-Date', 'Clear-EventLog')) {
            $source | Should -Not -Match ([regex]::Escape($mutator))
        }
    }

    It 'collectors outside Windows return empty instead of guessing' {
        if ([string]$env:OS -eq 'Windows_NT') { Set-ItResult -Skipped -Because 'collector reads the real machine on Windows' }
        $data = Get-WinForgeAuditData
        $data.Count | Should -Be 0
    }
}

Describe 'Report section' {
    It 'report items start with the band summary and keep worst first' {
        $findings = @(Get-WinForgeAuditFindings -Data $script:BadData -Scope Completa)
        $items = @(ConvertTo-WinForgeAuditReportItems -Findings $findings)
        $items[0].Label | Should -Be 'Resumo por faixa de risco'
        $items[0].Value | Should -Match 'Crítico: \d+'
        $items[1].Label | Should -Be 'Crítico'
        $items[1].Level | Should -Be 'Bad'
    }

    It 'masking from lote 9 applies over the audit section text' {
        $findings = @(New-WinForgeAuditFinding -Id 'teste' -Area 'Sistema' -Title 'Teste' -Risk 'Alto' `
            -Evidence 'usuario paulo.teste no PC BRGS-TESTE, ip 192.168.10.23' -Recommendation 'conferir')
        $items = @(ConvertTo-WinForgeAuditReportItems -Findings $findings)
        $section = @{ Title = 'Auditoria por faixa de risco'; Items = $items; Columns = $false }
        $masked = @(Protect-WinForgeReportSections -Sections @($section) -Privacy (Resolve-WinForgeReportPrivacy))
        $text = ($masked[0].Items | ForEach-Object { "$($_.Label) $($_.Value)" }) -join "`n"
        $text | Should -Not -Match '192\.168\.10\.23'
    }

    It 'evidence carries counts, never account or share names, and no product key' {
        $findings = @(Get-WinForgeAuditFindings -Data $script:BadData -Scope Completa)
        $text = ($findings | ForEach-Object { "$($_.Evidence) $($_.Recommendation)" }) -join "`n"
        $text | Should -Not -Match '\b[A-Z0-9]{5}(-[A-Z0-9]{5}){4}\b'
        ($findings | Where-Object { $_.Id -eq 'contas.admins' }).Evidence | Should -Match '6 conta'
    }
}
