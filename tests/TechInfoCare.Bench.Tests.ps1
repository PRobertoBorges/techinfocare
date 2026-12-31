# SPDX-License-Identifier: GPL-3.0-only
# Copyright (C) 2026 Guilherme Henn
# Pester 5 tests for the bench mode (TechInfoCare 4, Fase 3, lote 11). Run on Linux with fictional data only:
# the action plan from findings, execution only of approved allowlisted items, the masked snapshot and the
# before/after comparison, and the profile gates. No collector touches a real machine.

BeforeAll {
    $root = Split-Path -Parent $PSScriptRoot
    $script:Root = $root
    $script:TestData = Join-Path ([System.IO.Path]::GetTempPath()) "TechInfoCare-bench-tests-$PID"
    $env:LOCALAPPDATA = $script:TestData
    Remove-Item -Path Env:TECHINFOCARE_PROFILE -ErrorAction SilentlyContinue
    $env:TECHINFOCARE_LANG = 'pt'

    foreach ($name in @('Core', 'Console', 'Audit', 'Bench', 'Navigation')) {
        Import-Module -Name (Join-Path $root "modules/$name.psm1") -Force -DisableNameChecking -Global
    }

    $script:BadData = @{
        IsServer = $false
        OsCaption = 'Microsoft Windows 11 Pro'
        OsBuild = '26100'
        UptimeDays = 2
        PendingReboot = $false
        Disks = @(@{ Letter = 'C:'; FreePercent = 8.0 })
        DiskHealth = @(@{ Failing = $false })
        CriticalServicesStopped = @()
        EventErrors7Days = 0
        AntivirusEnabled = $false
        RealTimeProtectionEnabled = $false
        SignatureAgeDays = 12
        ActiveThreats = 0
        FirewallProfilesOff = @('Public')
        WindowsUpdateDisabled = $false
        LastUpdateAgeDays = 5
        LocalAdminCount = 1
        GuestEnabled = $false
        BuiltinAdminEnabled = $false
        ShareCount = 0
        ShareEveryoneFull = $false
        Smb1Enabled = $true
        PowerShellV2Enabled = $false
        TelnetEnabled = $false
        RdpEnabled = $false
        OfficeVersion = ''
    }
    $script:Findings = @(Get-WinForgeAuditFindings -Data $script:BadData -Scope Completa)
}

AfterAll {
    Remove-Item -LiteralPath $script:TestData -Recurse -Force -ErrorAction SilentlyContinue
}

Describe 'Bench action plan' {
    It 'builds executable items only for allowlisted existing flows, worst first' {
        $plan = @(Get-WinForgeBenchActionPlan -Findings $script:Findings -OutdatedCount 3 -CleanupBytes 2GB -StartupEnabled 14)
        $ids = @($plan | ForEach-Object { $_.Id })

        $ids | Should -Contain 'bench.security-scan'
        $ids | Should -Contain 'bench.cleanup'
        $ids | Should -Contain 'bench.features'
        $ids | Should -Contain 'bench.winget'
        $ids | Should -Contain 'bench.startup'
        # The scan covers the signature finding; no separate signatures item.
        $ids | Should -Not -Contain 'bench.signatures'
        # Firewall has no safe executable flow from the bench: manual item with the recommendation.
        $ids | Should -Contain 'manual.protecao.firewall'
        @($plan | Where-Object { $_.Id -eq 'manual.protecao.firewall' })[0].Executable | Should -BeFalse

        foreach ($item in @($plan | Where-Object { $_.Executable })) {
            $item.Command | Should -BeIn @('Invoke-WinForgeSecurityCheck', 'Update-WinForgeDefenderSignatures',
                'Invoke-WinForgeQuickCleanup', 'Set-WinForgeWindowsFeatures', 'Update-WinForgeSoftware', 'Set-WinForgeStartupItems')
        }

        $order = Get-WinForgeAuditRiskOrder
        $ranks = @($plan | ForEach-Object { $order.IndexOf($_.Risk) })
        $ranks | Should -Be @($ranks | Sort-Object)
    }

    It 'a healthy bench produces an empty plan' {
        $good = @(Get-WinForgeAuditFindings -Data @{
            IsServer = $false; OsCaption = 'Microsoft Windows 11 Pro'; OsBuild = '26100'; UptimeDays = 1
            PendingReboot = $false; Disks = @(@{ Letter = 'C:'; FreePercent = 60.0 }); DiskHealth = @(@{ Failing = $false })
            CriticalServicesStopped = @(); EventErrors7Days = 0; AntivirusEnabled = $true; RealTimeProtectionEnabled = $true
            SignatureAgeDays = 0; ActiveThreats = 0; FirewallProfilesOff = @(); WindowsUpdateDisabled = $false
            LastUpdateAgeDays = 3; LocalAdminCount = 1; GuestEnabled = $false; BuiltinAdminEnabled = $false
            ShareCount = 0; ShareEveryoneFull = $false; Smb1Enabled = $false; PowerShellV2Enabled = $false
            TelnetEnabled = $false; RdpEnabled = $false; OfficeVersion = ''
        } -Scope Completa)
        @(Get-WinForgeBenchActionPlan -Findings $good -OutdatedCount 0 -CleanupBytes 100MB -StartupEnabled 4).Count | Should -Be 0
    }
}

Describe 'Bench plan execution' {
    BeforeEach {
        [void](Initialize-WinForgeProfile -Profile 'Casa')
        $script:Plan = @(Get-WinForgeBenchActionPlan -Findings $script:Findings -OutdatedCount 3 -CleanupBytes 2GB -StartupEnabled 14)
        $script:Called = @()
    }

    It 'executes only approved items, through the allowlisted command' {
        $results = @(Invoke-WinForgeBenchPlan -Items $script:Plan -ApprovedIds @('bench.cleanup') -Executor {
            param ($Command) $script:Called += $Command
        })
        $script:Called | Should -Be @('Invoke-WinForgeQuickCleanup')
        @($results | Where-Object { $_.Kind -eq 'Ok' }).Count | Should -Be 1
    }

    It 'nothing approved, nothing executes' {
        $results = @(Invoke-WinForgeBenchPlan -Items $script:Plan -ApprovedIds @() -Executor {
            param ($Command) $script:Called += $Command
        })
        $script:Called.Count | Should -Be 0
        $results.Count | Should -Be 0
    }

    It 'a tampered or manual item never executes, even approved' {
        $tampered = @($script:Plan | ForEach-Object {
            if ($_.Id -eq 'bench.cleanup') { $_.Command = 'Remove-Item' }
            $_
        })
        $results = @(Invoke-WinForgeBenchPlan -Items $tampered -ApprovedIds @('bench.cleanup', 'manual.protecao.firewall') -Executor {
            param ($Command) $script:Called += $Command
        })
        $script:Called.Count | Should -Be 0
        @($results | Where-Object { $_.Kind -eq 'Skipped' }).Count | Should -Be 2
    }

    It 'the Servidor profile refuses plan execution before anything runs' {
        [void](Initialize-WinForgeProfile -Profile 'Servidor')
        { Invoke-WinForgeBenchPlan -Items $script:Plan -ApprovedIds @('bench.cleanup') -Executor {
            param ($Command) $script:Called += $Command
        } } | Should -Throw
        $script:Called.Count | Should -Be 0
        [void](Initialize-WinForgeProfile -Profile 'Casa')
    }
}

Describe 'Bench snapshot and comparison' {
    It 'the snapshot carries counts and bands only, no names or evidence' {
        $snapshot = Get-WinForgeBenchSnapshot -Findings $script:Findings -OutdatedCount 3 -CleanupBytes 2GB -FreePercentMin 8.0 -StartupEnabled 14
        $json = $snapshot | ConvertTo-Json -Depth 5

        $snapshot.Format | Should -Be 'TechInfoCare.Bancada'
        $snapshot.Counts['Critico'] | Should -BeGreaterThan 0
        $json | Should -Not -Match 'Windows 11'
        $json | Should -Not -Match 'Public'
        $json | Should -Not -Match 'Recomendação'
    }

    It 'save and read round-trip in Casa, and Servidor never saves' {
        [void](Initialize-WinForgeProfile -Profile 'Casa')
        $snapshot = Get-WinForgeBenchSnapshot -Findings $script:Findings -OutdatedCount 3 -CleanupBytes 2GB -FreePercentMin 8.0 -StartupEnabled 14
        Save-WinForgeBenchSnapshot -Snapshot $snapshot | Should -BeTrue
        $read = Read-WinForgeBenchSnapshot
        $read.OutdatedCount | Should -Be 3
        $read.FindingRisks.'protecao.antivirus' | Should -Be 'Critico'

        [void](Initialize-WinForgeProfile -Profile 'Servidor')
        Save-WinForgeBenchSnapshot -Snapshot $snapshot | Should -BeFalse
        [void](Initialize-WinForgeProfile -Profile 'Casa')
    }

    It 'a foreign or oversized snapshot file is refused' {
        $path = Join-Path $script:TestData 'foreign.json'
        [void](New-Item -Path $script:TestData -ItemType Directory -Force)
        [System.IO.File]::WriteAllText($path, '{"Format":"Outro","Version":1}')
        Read-WinForgeBenchSnapshot -Path $path | Should -BeNullOrEmpty
    }

    It 'comparison reports improvement and worsening in the right direction' {
        $before = Get-WinForgeBenchSnapshot -Findings $script:Findings -OutdatedCount 5 -CleanupBytes 4GB -FreePercentMin 8.0 -StartupEnabled 14
        $afterFindings = @($script:Findings | ForEach-Object {
            if ($_.Id -eq 'protecao.antivirus') { $_.Risk = 'Ok' }
            $_
        })
        $after = Get-WinForgeBenchSnapshot -Findings $afterFindings -OutdatedCount 1 -CleanupBytes 1GB -FreePercentMin 20.0 -StartupEnabled 16
        $lines = @(Compare-WinForgeBenchSnapshot -Before $before -After $after)

        @($lines | Where-Object { $_.Direction -eq 'Melhorou' }).Count | Should -BeGreaterThan 2
        # Startup went up: that one worsened.
        @($lines | Where-Object { $_.Direction -eq 'Piorou' }).Count | Should -Be 1
    }

    It 'identical snapshots compare as unchanged' {
        $snapshot = Get-WinForgeBenchSnapshot -Findings $script:Findings -OutdatedCount 3 -CleanupBytes 2GB -FreePercentMin 8.0 -StartupEnabled 14
        $lines = @(Compare-WinForgeBenchSnapshot -Before $snapshot -After $snapshot)
        $lines.Count | Should -Be 1
        $lines[0].Direction | Should -Be 'Igual'
    }
}

Describe 'Bench navigation and read-only collection' {
    It 'the bench item is classified Read and reachable in every profile' {
        Get-WinForgeNavAccess -Id 'diagnostics.bench' | Should -Be 'Read'
        Get-WinForgeCommandAccess -Command 'Show-WinForgeBench' | Should -Be 'Read'
        [void](Initialize-WinForgeProfile -Profile 'Servidor')
        Test-WinForgeNavItemAllowed -Id 'diagnostics.bench' | Should -BeTrue
        [void](Initialize-WinForgeProfile -Profile 'Casa')
    }

    It 'the collectors contain no mutator command' {
        $source = [System.IO.File]::ReadAllText((Join-Path $script:Root 'modules/Bench.psm1'))
        foreach ($mutator in @('Remove-Item', 'Clear-RecycleBin', 'Set-ItemProperty', 'New-ItemProperty',
                'Remove-ItemProperty', 'Stop-Service', 'Start-Service', 'Set-Service', 'Disable-ScheduledTask',
                'winget install', 'winget upgrade --all', 'Invoke-Expression')) {
            $source | Should -Not -Match ([regex]::Escape($mutator))
        }
    }
}
