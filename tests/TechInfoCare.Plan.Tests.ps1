# SPDX-License-Identifier: GPL-3.0-only
# Copyright (C) 2026 Guilherme Henn
# Pester 5 tests for the approvable Optimize plan (TechInfoCare 4, Fase 2, lote 3). Run on Linux with mocks/stubs:
# no Windows action is executed; the step actions and confirmations are stubbed and only the plan decisions run.

BeforeAll {
    $root = Split-Path -Parent $PSScriptRoot
    $script:TestData = Join-Path ([System.IO.Path]::GetTempPath()) "TechInfoCare-plan-tests-$PID"
    $env:LOCALAPPDATA = $script:TestData
    Remove-Item -Path Env:TECHINFOCARE_PROFILE -ErrorAction SilentlyContinue
    $env:TECHINFOCARE_LANG = 'pt'

    foreach ($name in @('Core', 'Console', 'Maintenance', 'Cleanup', 'Drivers')) {
        Import-Module -Name (Join-Path $root "modules/$name.psm1") -Force -DisableNameChecking -Global
    }

    # Stubs controlled by the tests: confirmations (queue), the multi-select answer and every step action.
    $global:WinForgeTestLog = @()
    $global:WinForgeTestConfirmAnswers = @()
    $global:WinForgeTestPicked = $null

    function global:Confirm-WinForgeAction {
        param ([string]$Message, [string]$DefaultKey, [string]$YesLabel, [string]$NoLabel, [switch]$Danger)
        $global:WinForgeTestLog += "confirm:$Message"
        if (@($global:WinForgeTestConfirmAnswers).Count -eq 0) { return $false }
        $answer = [bool]$global:WinForgeTestConfirmAnswers[0]
        $global:WinForgeTestConfirmAnswers = @($global:WinForgeTestConfirmAnswers | Select-Object -Skip 1)
        return $answer
    }
    function global:Read-WinForgeMultiSelect {
        param ([string]$Message, [object[]]$Options, [switch]$NoSelectAll, [switch]$AllowNone, [string]$ConfirmLabel, [string]$CancelLabel)
        $global:WinForgeTestLog += "multi:$($Options.Count):$ConfirmLabel"
        if ($null -eq $global:WinForgeTestPicked) { return $null }
        return @($global:WinForgeTestPicked)
    }
    function global:Wait-WinForgeKey { param ([string]$Message) }
    # GUI mode keeps Exit-WinForgeAction from waiting for a key on Linux; prompts are stubbed above.
    $global:WinForgeGuiMode = $true
    function global:Test-WinForgeElevation { param ([string]$Reason) return $true }
    function global:Get-WinForgeSessionInfo { return [PSCustomObject]@{ UserMismatch = $false; IsLaptop = $false } }

    # Step actions of the Quick level (external modules in the real program): record and succeed, unless told otherwise.
    $global:WinForgeTestRestoreKind = 'Ok'
    function global:Invoke-WinForgeRestorePoint {
        param ([switch]$Embedded, [switch]$PassThru, [string]$Description, [switch]$OfferProtection)
        $global:WinForgeTestLog += "step:restore-point:embedded=$Embedded"
        if ($global:WinForgeTestRestoreKind -eq 'Ok') { return (New-WinForgeResult -Kind Ok -Detail 'ponto criado') }
        return (New-WinForgeResult -Kind Warning -Detail 'não criado' -Data @{ NotCreated = $true })
    }
    function global:Update-WinForgeDefenderSignatures {
        param ([switch]$Embedded, [switch]$PassThru)
        $global:WinForgeTestLog += "step:signatures:embedded=$Embedded"
        return (New-WinForgeResult -Kind Ok -Detail 'assinaturas em dia')
    }
    function global:Invoke-WinForgeQuickCleanup {
        param ([switch]$Embedded, [switch]$PassThru, [switch]$SkipRecycleBin)
        $global:WinForgeTestLog += "step:cleanup:embedded=$Embedded"
        return (New-WinForgeResult -Kind Ok -Detail 'liberou 1 MB')
    }
    function global:Find-WinForgeBrokenShortcuts { $global:WinForgeTestLog += 'step:shortcuts'; return @() }
    function global:Get-WinForgeDriveMediaText { param ([string]$Drive) $global:WinForgeTestLog += 'step:trim'; return 'HDD' }
    function global:Get-WinForgeSystemDrive { return 'C:' }

    # The real Clear-RecycleBin cmdlet does not exist on Linux: stub it to prove whether it would run.
    function global:Clear-RecycleBin {
        param ([switch]$Force)
        $global:WinForgeTestLog += 'recycle-bin-emptied'
    }

    # Driver flow dependencies.
    function global:Confirm-WinForgeUpdateConditions { param ([string]$Title, [string]$Reboot, [string]$Battery, [string]$Retry) return $null }
    function global:Find-WinForgeWindowsUpdates {
        param ([string]$Criteria)
        return [PSCustomObject]@{ Updates = @([PSCustomObject]@{ Id = 'driver-1'; Title = 'Driver de teste'; BrowseOnly = $false }); Problem = '' }
    }
    function global:Get-WinForgeDriverPurposeText { param ($Update) return '' }
    function global:Get-WinForgeUpdateSizeText { param ($Update) return '1 MB' }
    function global:Get-WinForgeSelectionQuestion { param ([string]$Verb, [string[]]$Names, [string]$Many, [int]$Limit) return 'Instalar o driver?' }
    function global:Write-WinForgeFirmwareWarning { param ([object[]]$Updates) }
    function global:Measure-WinForgeUpdateDownload { param ([object[]]$Updates) return [PSCustomObject]@{ Metered = $false; Bytes = 0 } }
    function global:Test-WinForgeFirmwareUpdate { param ($Update) return $false }
    function global:New-WinForgeRestorePoint {
        param ([string]$Description)
        $global:WinForgeTestLog += 'drivers:restore-point'
        return (New-WinForgeResult -Kind Warning -Detail 'não criado' -Data @{ NotCreated = $true })
    }
    function global:Invoke-WinForgeUpdateInstall {
        param ([string[]]$Ids, [object[]]$Chosen, [switch]$Drivers, [string]$Criteria)
        $global:WinForgeTestLog += 'drivers:installed'
        return $null
    }
}

AfterAll {
    Remove-Item -LiteralPath $script:TestData -Recurse -Force -ErrorAction SilentlyContinue
}

Describe 'Plan generation (nothing executes)' {
    BeforeEach {
        [void](Initialize-WinForgeProfile -Profile Casa)
        $global:WinForgeTestLog = @()
    }

    It 'every level has an itemized plan with what, risk and undo; Quick includes the restore point' {
        $quick = @(Get-WinForgeMaintenancePlanItems -Level Quick)
        $recommended = @(Get-WinForgeMaintenancePlanItems -Level Recommended)
        $full = @(Get-WinForgeMaintenancePlanItems -Level Full)

        $quick.Count | Should -Be 5
        $recommended.Count | Should -Be 9
        $full.Count | Should -Be 20
        foreach ($items in @($quick, $recommended, $full)) {
            @($items | Where-Object { $_.Id -eq 'restore-point' }).Count | Should -Be 1
            foreach ($item in $items) {
                $item.Description | Should -Not -BeNullOrEmpty
                $item.Risk | Should -Not -BeNullOrEmpty
                $item.Undo | Should -Not -BeNullOrEmpty
            }
        }
        $global:WinForgeTestLog.Count | Should -Be 0
    }
}

Describe 'Plan approval' {
    BeforeEach {
        [void](Initialize-WinForgeProfile -Profile Casa)
        $global:WinForgeTestLog = @()
        $global:WinForgeTestConfirmAnswers = @()
        $global:WinForgeTestPicked = $null
        $global:WinForgeTestRestoreKind = 'Ok'
    }

    It 'unchecked item does not execute; checked items run inside the approved plan' {
        $global:WinForgeTestPicked = @('restore-point', 'signatures', 'shortcuts', 'trim')
        Invoke-WinForgeRecommendedMaintenance -Level Quick

        $global:WinForgeTestLog | Should -Contain 'step:restore-point:embedded=True'
        $global:WinForgeTestLog | Should -Contain 'step:signatures:embedded=True'
        @($global:WinForgeTestLog | Where-Object { $_ -like 'step:cleanup*' }).Count | Should -Be 0
    }

    It 'without approval nothing runs' {
        $global:WinForgeTestPicked = $null
        Invoke-WinForgeRecommendedMaintenance -Level Quick

        @($global:WinForgeTestLog | Where-Object { $_ -like 'step:*' }).Count | Should -Be 0
    }

    It 'unchecking everything is not an approval' {
        $global:WinForgeTestPicked = @()
        Read-WinForgeMaintenancePlanApproval -Level Quick -LevelLabel 'Rápida' | Should -BeNullOrEmpty
    }

    It 'restore point unchecked: explicit warning and question; No cancels before any step' {
        $global:WinForgeTestPicked = @('signatures', 'cleanup', 'shortcuts', 'trim')
        $global:WinForgeTestConfirmAnswers = @($false)
        Invoke-WinForgeRecommendedMaintenance -Level Quick

        $global:WinForgeTestLog | Should -Contain 'confirm:Continuar sem o ponto de restauração?'
        @($global:WinForgeTestLog | Where-Object { $_ -like 'step:*' }).Count | Should -Be 0
    }

    It 'restore point failure stops and asks; No cancels the remaining steps' {
        $global:WinForgeTestPicked = @('restore-point', 'signatures', 'cleanup', 'shortcuts', 'trim')
        $global:WinForgeTestRestoreKind = 'Warning'
        $global:WinForgeTestConfirmAnswers = @($false)
        Invoke-WinForgeRecommendedMaintenance -Level Quick

        $global:WinForgeTestLog | Should -Contain 'step:restore-point:embedded=True'
        $global:WinForgeTestLog | Should -Contain 'confirm:Continuar sem o ponto de restauração?'
        @($global:WinForgeTestLog | Where-Object { $_ -like 'step:signatures*' -or $_ -like 'step:cleanup*' }).Count | Should -Be 0
    }

    It 'Tecnico approval is recorded in plano.log' {
        [void](Initialize-WinForgeProfile -Profile Tecnico)
        $global:WinForgeTestPicked = @('restore-point', 'cleanup')
        $approved = Read-WinForgeMaintenancePlanApproval -Level Quick -LevelLabel 'Rápida'

        @($approved) | Should -Be @('restore-point', 'cleanup')
        $log = Get-Content -LiteralPath (Join-Path $script:TestData 'TechInfoCare/logs/plano.log') -Raw
        $log | Should -Match 'APROVADO perfil=Tecnico plano=Otimizar-Quick itens=restore-point,cleanup desmarcados=signatures,shortcuts,trim'
    }

    It 'outcome is recorded with executed, skipped and failed' {
        $results = @(
            [PSCustomObject]@{ StepId = 'cleanup'; Kind = 'Ok' },
            [PSCustomObject]@{ StepId = 'network'; Kind = 'Skipped' },
            [PSCustomObject]@{ StepId = 'repair'; Kind = 'Failed' }
        )
        Write-WinForgeMaintenancePlanOutcome -Level Full -ApprovedIds @('cleanup', 'network', 'repair') -UncheckedIds @('drivers') -Results $results

        $log = Get-Content -LiteralPath (Join-Path $script:TestData 'TechInfoCare/logs/plano.log') -Raw
        $log | Should -Match 'RESULTADO .*executados=cleanup pulados=drivers \(desmarcado no plano\),network falhos=repair'
    }
}

Describe 'Servidor profile: the plan does not open' {
    BeforeEach {
        [void](Initialize-WinForgeProfile -Profile Servidor)
        $global:WinForgeTestLog = @()
        $global:WinForgeTestPicked = @('restore-point', 'cleanup')
    }

    It 'approval throws and Optimize refuses before the plan list' {
        { Read-WinForgeMaintenancePlanApproval -Level Quick -LevelLabel 'Rápida' } | Should -Throw '*Perfil Servidor*'
        { Start-WinForgeApprovedPlan -Name 'Otimizar' -ItemIds @('cleanup') } | Should -Throw '*Perfil Servidor*'

        Invoke-WinForgeRecommendedMaintenance -Level Quick
        @($global:WinForgeTestLog | Where-Object { $_ -like 'multi:*' -or $_ -like 'step:*' }).Count | Should -Be 0
    }
}

Describe 'Embedded only inside an approved plan' {
    BeforeEach {
        [void](Initialize-WinForgeProfile -Profile Casa)
        $global:WinForgeTestLog = @()
        $global:WinForgeTestConfirmAnswers = @()
    }

    It 'resolve: embedded outside a plan is not embedded; inside, only for approved items' {
        Resolve-WinForgeEmbedded -Embedded -ItemId @('cleanup') | Should -BeFalse

        $token = Start-WinForgeApprovedPlan -Name 'Teste' -ItemIds @('cleanup')
        try {
            Resolve-WinForgeEmbedded -Embedded -ItemId @('cleanup') | Should -BeTrue
            Resolve-WinForgeEmbedded -Embedded -ItemId @('network') | Should -BeFalse
            Resolve-WinForgeEmbedded -ItemId @('cleanup') | Should -BeFalse
        }
        finally {
            Stop-WinForgeApprovedPlan -Token $token
        }

        Resolve-WinForgeEmbedded -Embedded -ItemId @('cleanup') | Should -BeFalse
    }

    It 'embedded outside a plan keeps its own confirmation (recycle bin)' {
        $global:WinForgeTestConfirmAnswers = @($false)
        $result = Clear-WinForgeRecycleBin -Embedded -PassThru -Contents ([PSCustomObject]@{ Count = 2; SizeBytes = 1024 })

        $result.Kind | Should -Be 'Skipped'
        $global:WinForgeTestLog | Should -Contain 'confirm:Deseja esvaziar a Lixeira?'
        $global:WinForgeTestLog | Should -Not -Contain 'recycle-bin-emptied'
    }

    It 'embedded inside an approved plan does not ask again (recycle bin)' {
        $token = Start-WinForgeApprovedPlan -Name 'Teste' -ItemIds @('cleanup')
        try {
            $result = Clear-WinForgeRecycleBin -Embedded -PassThru -Contents ([PSCustomObject]@{ Count = 2; SizeBytes = 1024 })
        }
        finally {
            Stop-WinForgeApprovedPlan -Token $token
        }

        $result.Kind | Should -Be 'Ok'
        $global:WinForgeTestLog | Should -Contain 'recycle-bin-emptied'
        @($global:WinForgeTestLog | Where-Object { $_ -like 'confirm:*' }).Count | Should -Be 0
    }

    It 'every -Embedded/-AlreadyConfirmed function resolves against the plan (coverage)' {
        $presentation = @('Enter-WinForgeAction', 'Exit-WinForgeAction', 'Resolve-WinForgeEmbedded')
        $holes = @()

        foreach ($file in @(Get-ChildItem -LiteralPath (Join-Path $root 'modules') -Filter '*.psm1' -File)) {
            $ast = [System.Management.Automation.Language.Parser]::ParseFile($file.FullName, [ref]$null, [ref]$null)
            $functions = @($ast.FindAll({ param ($node) $node -is [System.Management.Automation.Language.FunctionDefinitionAst] }, $true))
            foreach ($function in $functions) {
                $parameters = @($function.Body.ParamBlock.Parameters | ForEach-Object { $_.Name.VariablePath.UserPath })
                $body = $function.Body.Extent.Text
                if ($parameters -contains 'Embedded' -and $presentation -notcontains $function.Name -and $body -notmatch 'Resolve-WinForgeEmbedded') {
                    $holes += "$($file.Name):$($function.Name)"
                }
                if ($parameters -contains 'AlreadyConfirmed' -and $body -notmatch 'Test-WinForgeGuiMode') {
                    $holes += "$($file.Name):$($function.Name) (AlreadyConfirmed)"
                }
            }
        }

        $holes | Should -BeNullOrEmpty
    }
}

Describe 'Drivers restore point' {
    BeforeEach {
        [void](Initialize-WinForgeProfile -Profile Casa)
        $global:WinForgeTestLog = @()
        $global:WinForgeTestPicked = @('driver-1')
    }

    It 'failed restore point stops and asks; No does not install drivers' {
        $global:WinForgeTestConfirmAnswers = @($true, $false)
        Install-WinForgeDriverUpdates

        $global:WinForgeTestLog | Should -Contain 'drivers:restore-point'
        $global:WinForgeTestLog | Should -Contain 'confirm:Continuar sem o ponto de restauração?'
        $global:WinForgeTestLog | Should -Not -Contain 'drivers:installed'
    }
}
