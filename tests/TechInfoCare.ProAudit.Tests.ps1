# SPDX-License-Identifier: GPL-3.0-only
# Copyright (C) 2026 Guilherme Henn
# Pester 5 tests for the pro audit (TechInfoCare 4, lote 15). Fictional data only: certificate expiry
# bands, Defender exclusions, risky listening ports, dsregcmd parsing, BitLocker protectors and the
# Read classification of the new items. No collector touches a real machine here.

BeforeAll {
    $root = Split-Path -Parent $PSScriptRoot
    $script:Root = $root
    $env:LOCALAPPDATA = Join-Path ([System.IO.Path]::GetTempPath()) "TechInfoCare-proaudit-tests-$PID"
    Remove-Item -Path Env:TECHINFOCARE_PROFILE -ErrorAction SilentlyContinue
    $env:TECHINFOCARE_LANG = 'pt'

    foreach ($name in @('Core', 'Console', 'Audit', 'Navigation')) {
        Import-Module -Name (Join-Path $root "modules/$name.psm1") -Force -DisableNameChecking -Global
    }

    $script:Base = @{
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
        Certificates = @()
        BitLocker = @{ ProtectionOn = $true; HasRecoveryProtector = $true; HasTpmProtector = $true }
        DefenderExclusions = @{ Paths = @(); Processes = @(); Extensions = @() }
        ListeningPorts = @(@{ Port = 443; Protocol = 'TCP'; Process = 'servico' })
        FirewallInboundAllow = @{ ThirdParty = 0; AnyAny = 0 }
        IdentityJoin = @{ AzureAdJoined = $true; DomainJoined = $false; WorkplaceJoined = $false }
    }
}

Describe 'Certificate expiry bands' {
    It 'classifies expired, 30 days, 90 days and healthy' {
        Get-WinForgeCertificateRisk -DaysRemaining -1 | Should -Be 'Critico'
        Get-WinForgeCertificateRisk -DaysRemaining 0 | Should -Be 'Alto'
        Get-WinForgeCertificateRisk -DaysRemaining 30 | Should -Be 'Alto'
        Get-WinForgeCertificateRisk -DaysRemaining 31 | Should -Be 'Medio'
        Get-WinForgeCertificateRisk -DaysRemaining 90 | Should -Be 'Medio'
        Get-WinForgeCertificateRisk -DaysRemaining 91 | Should -Be 'Ok'
        Get-WinForgeCertificateRisk -DaysRemaining 200 -NotYetValid $true | Should -Be 'Medio'
    }

    It 'the finding counts each band and never carries a subject name' {
        $data = $script:Base.Clone()
        $data.Certificates = @(
            @{ Store = 'Usuario'; Subject = 'FULANO FICTICIO'; Issuer = 'AC Ficticia'; NotAfter = '2026-01-01'; DaysRemaining = -5; HasPrivateKey = $true },
            @{ Store = 'Usuario'; Subject = 'BELTRANO FICTICIO'; Issuer = 'AC Ficticia'; NotAfter = '2027-01-20'; DaysRemaining = 20; HasPrivateKey = $true },
            @{ Store = 'Maquina'; Subject = 'PC-FICTICIO'; Issuer = 'AC Ficticia'; NotAfter = '2028-01-01'; DaysRemaining = 365; HasPrivateKey = $false }
        )
        $finding = @(Get-WinForgeAuditFindings -Data $data -Scope Completa | Where-Object { $_.Id -eq 'certificados.vencimento' })[0]
        $finding.Risk | Should -Be 'Critico'
        $finding.Evidence | Should -Match '3 certificado'
        $finding.Evidence | Should -Not -Match 'FICTICIO'
    }
}

Describe 'Defender exclusions' {
    It 'broad paths and extensions are Alto, punctual ones are Medio' {
        Test-WinForgeBroadExclusion -Value 'C:\' -Kind Path | Should -BeTrue
        Test-WinForgeBroadExclusion -Value 'C:\Users' -Kind Path | Should -BeTrue
        Test-WinForgeBroadExclusion -Value 'C:\Users\fulano' -Kind Path | Should -BeTrue
        Test-WinForgeBroadExclusion -Value 'C:\Trabalho\projeto' -Kind Path | Should -BeFalse
        Test-WinForgeBroadExclusion -Value 'exe' -Kind Extension | Should -BeTrue
        Test-WinForgeBroadExclusion -Value 'tmp' -Kind Extension | Should -BeFalse

        $broad = $script:Base.Clone()
        $broad.DefenderExclusions = @{ Paths = @('D:\'); Processes = @(); Extensions = @() }
        (@(Get-WinForgeAuditFindings -Data $broad -Scope Completa | Where-Object { $_.Id -eq 'protecao.exclusoes' })[0]).Risk | Should -Be 'Alto'

        $punctual = $script:Base.Clone()
        $punctual.DefenderExclusions = @{ Paths = @('C:\Trabalho\projeto'); Processes = @('app.exe'); Extensions = @() }
        $finding = @(Get-WinForgeAuditFindings -Data $punctual -Scope Completa | Where-Object { $_.Id -eq 'protecao.exclusoes' })[0]
        $finding.Risk | Should -Be 'Medio'
        $finding.Evidence | Should -Not -Match 'Trabalho'
    }
}

Describe 'Risky listening ports and firewall inbound' {
    It 'labels known risky ports and counts them in the finding' {
        Get-WinForgeRiskyPortLabel -Port 3389 | Should -Match 'RDP'
        Get-WinForgeRiskyPortLabel -Port 443 | Should -Be ''

        $data = $script:Base.Clone()
        $data.ListeningPorts = @(
            @{ Port = 445; Protocol = 'TCP'; Process = 'System' },
            @{ Port = 5985; Protocol = 'TCP'; Process = 'svchost' },
            @{ Port = 443; Protocol = 'TCP'; Process = 'servico' }
        )
        $finding = @(Get-WinForgeAuditFindings -Data $data -Scope Completa | Where-Object { $_.Id -eq 'rede.portas' })[0]
        $finding.Risk | Should -Be 'Medio'
        $finding.Evidence | Should -Match '445'
        $finding.Evidence | Should -Match '5985'
    }

    It 'Any/Any inbound rule is Alto' {
        $data = $script:Base.Clone()
        $data.FirewallInboundAllow = @{ ThirdParty = 3; AnyAny = 1 }
        (@(Get-WinForgeAuditFindings -Data $data -Scope Completa | Where-Object { $_.Id -eq 'rede.firewall-entrada' })[0]).Risk | Should -Be 'Alto'
    }
}

Describe 'Identity join and BitLocker' {
    It 'parses dsregcmd keeping only the three booleans' {
        $text = @"
Device State
             AzureAdJoined : YES
          EnterpriseJoined : NO
              DomainJoined : NO
           WorkplaceJoined : YES
                  DeviceId : 00000000-1111-2222-3333-444444444444
                  TenantId : 55555555-6666-7777-8888-999999999999
"@
        $join = ConvertFrom-WinForgeDsregStatus -Text $text
        $join.AzureAdJoined | Should -BeTrue
        $join.DomainJoined | Should -BeFalse
        $join.WorkplaceJoined | Should -BeTrue
        ($join.Values -join ' ') | Should -Not -Match '00000000|55555555'
    }

    It 'BitLocker on without recovery protector is Alto, off is Alto on a workstation' {
        $noRecovery = $script:Base.Clone()
        $noRecovery.BitLocker = @{ ProtectionOn = $true; HasRecoveryProtector = $false; HasTpmProtector = $true }
        (@(Get-WinForgeAuditFindings -Data $noRecovery -Scope Completa | Where-Object { $_.Id -eq 'protecao.bitlocker' })[0]).Risk | Should -Be 'Alto'

        $off = $script:Base.Clone()
        $off.BitLocker = @{ ProtectionOn = $false; HasRecoveryProtector = $false; HasTpmProtector = $false }
        (@(Get-WinForgeAuditFindings -Data $off -Scope Completa | Where-Object { $_.Id -eq 'protecao.bitlocker' })[0]).Risk | Should -Be 'Alto'
    }

    It 'a healthy pro audit has no Critico, Alto or Medio' {
        $findings = @(Get-WinForgeAuditFindings -Data $script:Base -Scope Completa)
        @($findings | Where-Object { $_.Risk -in @('Critico', 'Alto', 'Medio') }).Count | Should -Be 0
    }
}

Describe 'Navigation classification' {
    It 'both new items are Read and allowed on Servidor' {
        foreach ($id in @('diagnostics.certificates', 'diagnostics.pro-audit')) {
            Get-WinForgeNavAccess -Id $id | Should -Be 'Read'
            (Get-WinForgeNavItem -Id $id).Command | Should -Match '^Show-'
        }
        Get-WinForgeCommandAccess -Command 'Show-WinForgeCertificates' | Should -Be 'Read'
        Get-WinForgeCommandAccess -Command 'Show-WinForgeProAudit' | Should -Be 'Read'
        [void](Initialize-WinForgeProfile -Profile Servidor -WindowsServer)
        Assert-WinForgeProfileAllows -Access 'Read' -Name 'Show-WinForgeProAudit' | Should -BeTrue
    }
}
