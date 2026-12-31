# SPDX-License-Identifier: GPL-3.0-only
# Copyright (C) 2026 Guilherme Henn
# Pester 5 tests for confirmations and safe defaults (TechInfoCare 4, Fase 2, lote 7; audit item 8).
# Run on Linux with stubs: no Windows action is executed.

BeforeAll {
    $root = Split-Path -Parent $PSScriptRoot
    $script:Root = $root
    $script:TestData = Join-Path ([System.IO.Path]::GetTempPath()) "TechInfoCare-confirmation-tests-$PID"
    $env:LOCALAPPDATA = $script:TestData
    $env:TECHINFOCARE_LANG = 'pt'
    Remove-Item -Path Env:TECHINFOCARE_PROFILE -ErrorAction SilentlyContinue

    foreach ($name in @('Core', 'Console', 'Performance', 'Software')) {
        Import-Module -Name (Join-Path $root "modules/$name.psm1") -Force -DisableNameChecking -Global
    }

    $global:WinForgeTestConfirmAnswer = $false
    $global:WinForgeTestConfirmCalls = @()
    function global:Confirm-WinForgeAction {
        param ([string]$Message, [string]$DefaultKey, [string]$YesLabel, [string]$NoLabel, [switch]$Danger)
        $global:WinForgeTestConfirmCalls += [PSCustomObject]@{ Message = $Message; DefaultKey = $DefaultKey; Danger = [bool]$Danger }
        return [bool]$global:WinForgeTestConfirmAnswer
    }
    $global:WinForgeTestTempCleared = $false
    function global:Clear-WinForgeUserTemp {
        $global:WinForgeTestTempCleared = $true
        return (New-WinForgeResult -Kind Ok -Data @{ FreedBytes = 0 })
    }
    $global:WinForgeGuiMode = $true

    [void](Initialize-WinForgeProfile -Profile Casa)
    $script:LogPath = Join-Path (Join-Path (Join-Path $script:TestData 'TechInfoCare') 'logs') 'confirmacoes.log'
    function Get-ConfirmationLog {
        if (Test-Path -LiteralPath $script:LogPath) { return [System.IO.File]::ReadAllText($script:LogPath) }
        return ''
    }
    function Reset-ConfirmStub {
        param ([bool]$Answer)
        $global:WinForgeTestConfirmAnswer = $Answer
        $global:WinForgeTestConfirmCalls = @()
    }
}

AfterAll {
    Remove-Item -LiteralPath $script:TestData -Recurse -Force -ErrorAction SilentlyContinue
}

Describe 'High-impact confirmation helper' {
    It 'asks with No as default and logs the refusal with profile and origin' {
        Reset-ConfirmStub -Answer $false
        Confirm-WinForgeHighImpact -Id 'test.refused' -Message 'Apagar?' | Should -BeFalse
        $global:WinForgeTestConfirmCalls.Count | Should -Be 1
        $global:WinForgeTestConfirmCalls[0].DefaultKey | Should -Be 'N'
        Get-ConfirmationLog | Should -Match 'RECUSADO id=test\.refused perfil=Casa origem=janela'
    }

    It 'logs acceptance' {
        Reset-ConfirmStub -Answer $true
        Confirm-WinForgeHighImpact -Id 'test.accepted' -Message 'Apagar?' -Danger | Should -BeTrue
        $global:WinForgeTestConfirmCalls[0].Danger | Should -BeTrue
        Get-ConfirmationLog | Should -Match 'ACEITO id=test\.accepted'
    }

    It 'does not ask again inside an approved plan, and logs the coverage' {
        Reset-ConfirmStub -Answer $false
        $token = Start-WinForgeApprovedPlan -Name 'Teste' -ItemIds @('performance.boost')
        try {
            Confirm-WinForgeHighImpact -Id 'performance.boost' -Message 'Apagar?' -PlanItemId @('performance.boost') | Should -BeTrue
        }
        finally { Stop-WinForgeApprovedPlan -Token $token }
        $global:WinForgeTestConfirmCalls.Count | Should -Be 0
        Get-ConfirmationLog | Should -Match 'COBERTO-PLANO id=performance\.boost'
    }

    It 'asks outside an approved plan even for a plan item (Embedded alone does not skip)' {
        Reset-ConfirmStub -Answer $false
        Confirm-WinForgeHighImpact -Id 'performance.boost' -Message 'Apagar?' -PlanItemId @('performance.boost') | Should -BeFalse
        $global:WinForgeTestConfirmCalls.Count | Should -Be 1
    }

    It 'server profile refuses mutation before asking' {
        Reset-ConfirmStub -Answer $true
        [void](Initialize-WinForgeProfile -Profile Servidor)
        try {
            { Confirm-WinForgeHighImpact -Id 'test.server' -Message 'Apagar?' } | Should -Throw '*Servidor*'
        }
        finally { [void](Initialize-WinForgeProfile -Profile Casa) }
        $global:WinForgeTestConfirmCalls.Count | Should -Be 0
        Get-ConfirmationLog | Should -Match 'RECUSADO id=test\.server perfil=Servidor'
    }
}

Describe 'Boost and winget-all do not run without approval' {
    It 'Acelerar agora refused deletes nothing' {
        Reset-ConfirmStub -Answer $false
        $global:WinForgeTestTempCleared = $false
        Invoke-WinForgeBoost
        $global:WinForgeTestTempCleared | Should -BeFalse
        $global:WinForgeTestConfirmCalls[0].DefaultKey | Should -Be 'N'
    }

    It 'winget upgrade --all fallback refused runs nothing' {
        Reset-ConfirmStub -Answer $false
        $plan = [PSCustomObject]@{ Action = 'All'; Ids = @(); Packages = @() }
        $result = Invoke-WinForgeWingetUpgradePlan -Plan $plan
        $result.Kind | Should -Be 'Skipped'
        $global:WinForgeTestConfirmCalls.Count | Should -Be 1
        Get-ConfirmationLog | Should -Match 'RECUSADO id=updates\.winget-all'
    }
}

Describe 'Safe defaults in the corrected points (static)' {
    It 'clock, drivers, undo, public IP and tweak toggle use the safe path' {
        $clock = [System.IO.File]::ReadAllText((Join-Path $script:Root 'modules/NetworkTools.psm1'))
        $clock | Should -Match 'Confirm-WinForgeHighImpact -Id "network\.clock-set"'
        $clock | Should -Not -Match "Pôr o relógio.*DefaultKey `"S`""

        $drivers = [System.IO.File]::ReadAllText((Join-Path $script:Root 'modules/Drivers.psm1'))
        $drivers | Should -Match 'Confirm-WinForgeHighImpact -Id "drivers\.install"'

        $journal = [System.IO.File]::ReadAllText((Join-Path $script:Root 'modules/Journal.psm1'))
        $journal | Should -Match 'Confirm-WinForgeHighImpact -Id "history\.undo"'

        $network = [System.IO.File]::ReadAllText((Join-Path $script:Root 'modules/Network.psm1'))
        $network | Should -Match 'Confirm-WinForgeHighImpact -Id "network\.public-ip" -ReadOnly'

        $tweaks = [System.IO.File]::ReadAllText((Join-Path $script:Root 'modules/Tweaks.psm1'))
        $tweaks | Should -Match '\$defaultKey = "N"'
        $tweaks | Should -Not -Match '\$defaultKey = "S"'
    }
}
