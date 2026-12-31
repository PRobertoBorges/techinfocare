# SPDX-License-Identifier: GPL-3.0-only
# Copyright (C) 2026 Guilherme Henn
# Pester 5 tests for catalogs by profile (TechInfoCare 4, Fase 2, lote 8). Run on Linux with
# mocks/stubs: no Windows feature, tweak or program is really changed; only the core classification,
# the refusal/confirmation decisions, the approvable preset/import plan and the import validation run.

BeforeAll {
    $root = Split-Path -Parent $PSScriptRoot
    $script:Root = $root
    $script:TestData = Join-Path ([System.IO.Path]::GetTempPath()) "TechInfoCare-catalog-profile-tests-$PID"
    $env:LOCALAPPDATA = $script:TestData
    Remove-Item -Path Env:TECHINFOCARE_PROFILE -ErrorAction SilentlyContinue
    $env:TECHINFOCARE_LANG = 'pt'

    foreach ($name in @('Core', 'Console', 'Navigation', 'GuiHost', 'Agent', 'Menus', 'Catalog', 'WindowsFeatures', 'Tweaks', 'Software')) {
        Import-Module -Name (Join-Path $root "modules/$name.psm1") -Force -DisableNameChecking -Global
    }

    # Stubs controlled by the tests: confirmation answer, multi-select answer/options and the
    # Windows optional-feature cmdlets (absent on Linux) recording what would have run.
    $global:WinForgeTestConfirmAnswer = $false
    $global:WinForgeTestConfirmLog = @()
    function global:Confirm-WinForgeAction {
        param ([string]$Message, [string]$DefaultKey, [string]$YesLabel, [string]$NoLabel, [switch]$Danger)
        $global:WinForgeTestConfirmLog += "confirm:default=$DefaultKey`:$Message"
        return [bool]$global:WinForgeTestConfirmAnswer
    }
    $global:WinForgeTestPicked = $null
    $global:WinForgeTestOptions = @()
    $global:WinForgeTestNoSelectAll = $false
    function global:Read-WinForgeMultiSelect {
        param ([string]$Message, [object[]]$Options, [switch]$NoSelectAll, [switch]$AllowNone, [string]$ConfirmLabel, [string]$CancelLabel)
        $global:WinForgeTestOptions = @($Options)
        $global:WinForgeTestNoSelectAll = [bool]$NoSelectAll
        if ($null -eq $global:WinForgeTestPicked) { return $null }
        return @($global:WinForgeTestPicked)
    }
    function global:Wait-WinForgeKey { param ([string]$Message) }
    function global:Get-WinForgeSessionInfo { return [PSCustomObject]@{ UserMismatch = $false; IsLaptop = $false; User = 'teste' } }

    $global:WinForgeTestFeatureLog = @()
    function global:Enable-WindowsOptionalFeature {
        param ([switch]$Online, [string]$FeatureName, [switch]$NoRestart, [switch]$All)
        $global:WinForgeTestFeatureLog += "enable:$FeatureName"
        return [PSCustomObject]@{ RestartNeeded = $false }
    }
    function global:Disable-WindowsOptionalFeature {
        param ([switch]$Online, [string]$FeatureName, [switch]$NoRestart)
        $global:WinForgeTestFeatureLog += "disable:$FeatureName"
        return [PSCustomObject]@{ RestartNeeded = $false }
    }

    function script:Get-ProfileLog {
        $path = Join-Path (Get-WinForgeDataPath) 'logs/perfil.log'
        if (Test-Path -LiteralPath $path) { return [System.IO.File]::ReadAllText($path) }
        return ''
    }
    function script:Get-PlanLog {
        $path = Join-Path (Get-WinForgeDataPath) 'logs/plano.log'
        if (Test-Path -LiteralPath $path) { return [System.IO.File]::ReadAllText($path) }
        return ''
    }
}

AfterAll {
    Remove-Item -LiteralPath $script:TestData -Recurse -Force -ErrorAction SilentlyContinue
}

Describe 'Catalog classification in the core' {
    It 'legacy/server features are Tecnico-only, virtualization is reinforced' {
        foreach ($id in @('SMB1Protocol', 'MicrosoftWindowsPowerShellV2Root', 'TelnetClient')) {
            $policy = Get-WinForgeCatalogItemPolicy -Kind Feature -Id $id
            $policy.Class | Should -Be 'SomenteTecnico'
            $policy.CasaAllowed | Should -BeFalse
            $policy.Warning | Should -Not -BeNullOrEmpty
        }
        foreach ($id in @('Microsoft-Hyper-V-All', 'Microsoft-Windows-Subsystem-Linux', 'VirtualMachinePlatform', 'HypervisorPlatform', 'Containers-DisposableClientVM', 'NetFx3')) {
            (Get-WinForgeCatalogItemPolicy -Kind Feature -Id $id).Class | Should -Be 'AvisoReforcado'
        }
        # Every catalog feature is classified, with a warning: none is silently Normal.
        foreach ($feature in @(Get-WinForgeFeatureCatalog)) {
            $policy = Get-WinForgeCatalogItemPolicy -Kind Feature -Id $feature.Name
            $policy.Class | Should -Not -Be 'Normal'
            $policy.Warning | Should -Not -BeNullOrEmpty
        }
    }

    It 'power, hibernation, GPU and stability tweaks carry a reinforced warning' {
        foreach ($id in @('fast-startup', 'high-performance', 'pcie-aspm', 'no-sleep-timeouts', 'hibernation', 'gpu-scheduling', 'storage-sense')) {
            $policy = Get-WinForgeCatalogItemPolicy -Kind Tweak -Id $id
            $policy.Class | Should -Be 'AvisoReforcado'
            $policy.Warning | Should -Not -BeNullOrEmpty
            Get-WinForgeTweakById -Id $id | Should -Not -BeNullOrEmpty
        }
        (Get-WinForgeCatalogItemPolicy -Kind Tweak -Id 'file-extensions').Class | Should -Be 'Normal'
    }

    It 'developer/server/admin programs are Tecnico-only, by id and by category' {
        foreach ($id in @('Git.Git', 'Microsoft.PowerShell', 'Microsoft.VisualStudioCode', 'Microsoft.PowerToys', 'voidtools.Everything')) {
            (Get-WinForgeCatalogItemPolicy -Kind Program -Id $id).Class | Should -Be 'SomenteTecnico'
        }
        (Get-WinForgeCatalogItemPolicy -Kind Program -Id 'Novo.Programa' -Category 'Para programadores').Class | Should -Be 'SomenteTecnico'
        (Get-WinForgeCatalogItemPolicy -Kind Program -Id '7zip.7zip' -Category 'Básico').Class | Should -Be 'Normal'
    }
}

Describe 'Casa profile: dangerous catalog items are refused in the core' {
    BeforeEach {
        [void](Initialize-WinForgeProfile -Profile Casa)
        $global:WinForgeTestFeatureLog = @()
        $global:WinForgeTestConfirmAnswer = $true
    }

    It 'enabling SMB1, PowerShell 2.0 or Telnet directly is refused and logged' {
        foreach ($id in @('SMB1Protocol', 'MicrosoftWindowsPowerShellV2Root', 'TelnetClient')) {
            { Set-WinForgeOptionalFeature -Name $id -Action Enable } | Should -Throw '*Perfil Casa*'
        }
        $global:WinForgeTestFeatureLog.Count | Should -Be 0
        Get-ProfileLog | Should -Match 'RECUSADO-CATALOGO perfil=Casa tipo=Feature item=SMB1Protocol'
    }

    It 'a feature outside the closed catalog (a web server) is refused' {
        { Set-WinForgeOptionalFeature -Name 'IIS-WebServerRole' -Action Enable } | Should -Throw '*fora do catálogo*'
        $global:WinForgeTestFeatureLog.Count | Should -Be 0
    }

    It 'console dispatch does not enable a forbidden feature' {
        $item = [PSCustomObject]@{ Id = 'software.features'; Label = 'Recursos'; Kind = 'Action'; Command = { Set-WinForgeOptionalFeature -Name 'SMB1Protocol' -Action Enable }; Shortcut = '' }
        Invoke-WinForgeNavItem -Item $item
        $global:WinForgeTestFeatureLog.Count | Should -Be 0
        Get-ProfileLog | Should -Match 'RECUSADO-CATALOGO perfil=Casa tipo=Feature item=SMB1Protocol'
    }

    It 'IPC window request for a mutation outside the allowlist is dropped' {
        $path = Get-WinForgeWindowRequestPath
        $now = (Get-Date).ToString('o', [System.Globalization.CultureInfo]::InvariantCulture)
        Write-WinForgeStateJson -Path $path -InputObject ([ordered]@{ Action = 'software.features'; At = $now; Root = ''; App = '' })
        (Receive-WinForgeWindowRequest).Action | Should -Be ''
    }

    It 'Casa is not offered the forbidden features to enable, but disabling stays offered' {
        $states = @{}
        foreach ($feature in @(Get-WinForgeFeatureCatalog)) { $states[$feature.Name] = 'Disabled' }
        $choices = @(Get-WinForgeFeatureChoices -States $states)
        @($choices | Where-Object { $_.Name -in @('SMB1Protocol', 'MicrosoftWindowsPowerShellV2Root', 'TelnetClient') }).Count | Should -Be 0
        @(Get-WinForgeFeatureHiddenLabels -States $states).Count | Should -Be 3

        $states['SMB1Protocol'] = 'Enabled'
        $choice = @(Get-WinForgeFeatureChoices -States $states | Where-Object { $_.Name -eq 'SMB1Protocol' }) | Select-Object -First 1
        $choice.Action | Should -Be 'Disable'
    }

    It 'disabling a dangerous feature is allowed in Casa' {
        $result = Set-WinForgeOptionalFeature -Name 'SMB1Protocol' -Action Disable
        $result.RestartNeeded | Should -BeFalse
        $global:WinForgeTestFeatureLog | Should -Contain 'disable:SMB1Protocol'
    }

    It 'reinforced feature asks with No as default and only runs on yes' {
        $global:WinForgeTestConfirmAnswer = $false
        $global:WinForgeTestConfirmLog = @()
        { Set-WinForgeOptionalFeature -Name 'Microsoft-Hyper-V-All' -Action Enable } | Should -Throw '*Cancelado*'
        $global:WinForgeTestFeatureLog.Count | Should -Be 0
        @($global:WinForgeTestConfirmLog | Where-Object { $_ -match 'default=N' }).Count | Should -BeGreaterThan 0

        $global:WinForgeTestConfirmAnswer = $true
        [void](Set-WinForgeOptionalFeature -Name 'Microsoft-Hyper-V-All' -Action Enable)
        $global:WinForgeTestFeatureLog | Should -Contain 'enable:Microsoft-Hyper-V-All'
        Get-ProfileLog | Should -Match 'CONFIRMADO-CATALOGO perfil=Casa tipo=Feature item=Microsoft-Hyper-V-All'
    }
}

Describe 'Tecnico and Servidor profiles' {
    BeforeEach {
        $global:WinForgeTestFeatureLog = @()
    }

    It 'Tecnico sees forbidden features with warning and registered confirmation' {
        [void](Initialize-WinForgeProfile -Profile Tecnico)
        $states = @{}
        foreach ($feature in @(Get-WinForgeFeatureCatalog)) { $states[$feature.Name] = 'Disabled' }
        $choices = @(Get-WinForgeFeatureChoices -States $states)
        $choices.Count | Should -Be 9
        $smb = @($choices | Where-Object { $_.Name -eq 'SMB1Protocol' }) | Select-Object -First 1
        $smb.Class | Should -Be 'SomenteTecnico'
        $smb.Warning | Should -Match 'WannaCry'

        $global:WinForgeTestConfirmAnswer = $false
        { Set-WinForgeOptionalFeature -Name 'SMB1Protocol' -Action Enable } | Should -Throw '*Cancelado*'
        $global:WinForgeTestFeatureLog.Count | Should -Be 0

        $global:WinForgeTestConfirmAnswer = $true
        [void](Set-WinForgeOptionalFeature -Name 'SMB1Protocol' -Action Enable)
        $global:WinForgeTestFeatureLog | Should -Contain 'enable:SMB1Protocol'
        Get-ProfileLog | Should -Match 'CONFIRMADO-CATALOGO perfil=Tecnico tipo=Feature item=SMB1Protocol'
    }

    It 'Servidor stays read-only for features, tweaks and catalog programs' {
        [void](Initialize-WinForgeProfile -Profile Servidor)
        { Set-WinForgeOptionalFeature -Name 'SMB1Protocol' -Action Disable } | Should -Throw '*Perfil Servidor*'
        { Assert-WinForgeCatalogItemAllowed -Kind Tweak -Id 'file-extensions' -Action 'Apply' } | Should -Throw '*Perfil Servidor*'
        @((Get-WinForgeCatalog).Essentials | Where-Object { $_.Class -eq 'SomenteTecnico' }).Count | Should -Be 0
        $global:WinForgeTestFeatureLog.Count | Should -Be 0
    }
}

Describe 'Program catalog by profile' {
    It 'Casa catalog has no developer/server/admin tools; Tecnico has them with warning' {
        [void](Initialize-WinForgeProfile -Profile Casa)
        $casa = @((Get-WinForgeCatalog).Essentials)
        $all = @((Get-WinForgeCatalog -IncludeRestricted).Essentials)
        $all.Count | Should -BeGreaterThan $casa.Count
        @($casa | Where-Object { $_.Class -eq 'SomenteTecnico' }).Count | Should -Be 0
        @($casa | Where-Object { $_.Id -in @('Git.Git', 'Microsoft.PowerToys', 'voidtools.Everything') }).Count | Should -Be 0
        @(Get-WinForgeEssentialSoftwareCatalog).Count | Should -Be $casa.Count

        [void](Initialize-WinForgeProfile -Profile Tecnico)
        $tecnico = @((Get-WinForgeCatalog).Essentials)
        $tecnico.Count | Should -Be $all.Count
        $git = @($tecnico | Where-Object { $_.Id -eq 'Git.Git' }) | Select-Object -First 1
        $git.Class | Should -Be 'SomenteTecnico'
        $git.Warning | Should -Not -BeNullOrEmpty
    }

    It 'installing a restricted catalog program in Casa is refused before winget' {
        [void](Initialize-WinForgeProfile -Profile Casa)
        $package = [PSCustomObject]@{ Id = 'Git.Git'; Nome = 'Git'; Categoria = 'Para programadores' }
        { Invoke-WinForgeWingetInstallList -Packages @($package) -FromCatalog } | Should -Throw '*Perfil Casa*'
        Get-ProfileLog | Should -Match 'RECUSADO-CATALOGO perfil=Casa tipo=Program item=Git.Git'
    }
}

Describe 'Reinforced tweaks: warning and safe defaults' {
    BeforeEach {
        [void](Initialize-WinForgeProfile -Profile Casa)
        $global:WinForgeTestPicked = $null
        $global:WinForgeTestOptions = @()
    }

    It 'selection lists energy/GPU items unmarked, with the warning, and no select-all' {
        $tweaks = @('file-extensions', 'high-performance', 'gpu-scheduling', 'hibernation') | ForEach-Object { Get-WinForgeTweakById -Id $_ }
        [void](Read-WinForgeTweakSelection -Tweaks $tweaks)
        $options = @($global:WinForgeTestOptions)
        $global:WinForgeTestNoSelectAll | Should -BeTrue
        @($options | Where-Object { $_.Key -eq 'file-extensions' })[0].Selected | Should -BeTrue
        foreach ($id in @('high-performance', 'gpu-scheduling', 'hibernation')) {
            $option = @($options | Where-Object { $_.Key -eq $id }) | Select-Object -First 1
            $option.Selected | Should -BeFalse
            $option.Description | Should -Match ([regex]::Escape((Get-WinForgeCatalogItemPolicy -Kind Tweak -Id $id).Warning))
        }
    }

    It 'applying a reinforced tweak directly asks with No as default' {
        $global:WinForgeTestConfirmAnswer = $false
        $global:WinForgeTestConfirmLog = @()
        $tweak = Get-WinForgeTweakById -Id 'gpu-scheduling'
        { Invoke-WinForgeTweakApply -Tweak $tweak -Status 'Padrão' } | Should -Throw '*Cancelado*'
        @($global:WinForgeTestConfirmLog | Where-Object { $_ -match 'default=N' }).Count | Should -BeGreaterThan 0
    }

    It 'the tweak switch never skips the question for a reinforced item' {
        $source = [System.IO.File]::ReadAllText((Join-Path $script:Root 'modules/Tweaks.psm1'))
        $source | Should -Match 'catalogRisk = \(\$catalogPolicy\.Class -ne "Normal"\)'
        $source | Should -Match 'skipQuestion = \(.*-not \$catalogRisk\)'
    }
}

Describe 'Preset and import become an approvable plan' {
    BeforeEach {
        [void](Initialize-WinForgeProfile -Profile Casa)
        $global:WinForgeTestPicked = $null
        $global:WinForgeTestOptions = @()
    }

    It 'building a plan applies nothing; dangerous items start unmarked, refused are listed' {
        $tweaks = @('file-extensions', 'high-performance', 'fast-startup') | ForEach-Object { Get-WinForgeTweakById -Id $_ }
        $refused = @([PSCustomObject]@{ Id = 'nao-existe'; Name = 'nao-existe'; Reason = 'ajuste desconhecido' })
        $plan = New-WinForgeTweakPlan -Source 'preset:gaming' -Tweaks $tweaks -Refused $refused

        @($plan.Items | Where-Object { $_.Id -eq 'file-extensions' })[0].Selected | Should -BeTrue
        @($plan.Items | Where-Object { $_.Id -eq 'high-performance' })[0].Selected | Should -BeFalse
        @($plan.Items | Where-Object { $_.Id -eq 'fast-startup' })[0].Selected | Should -BeFalse
        @($plan.Items | Where-Object { $_.Warning }).Count | Should -Be 2
        @($plan.Refused).Count | Should -Be 1
    }

    It 'approval shows risk and undo per item and records approved and unmarked' {
        $tweaks = @('file-extensions', 'high-performance') | ForEach-Object { Get-WinForgeTweakById -Id $_ }
        $plan = New-WinForgeTweakPlan -Source 'preset:gaming' -Tweaks $tweaks
        $global:WinForgeTestPicked = @('file-extensions')

        $approved = @(Read-WinForgeTweakPlanApproval -Plan $plan -Message 'Plano')
        $approved | Should -Be @('file-extensions')
        $global:WinForgeTestNoSelectAll | Should -BeTrue
        foreach ($option in @($global:WinForgeTestOptions)) {
            $option.Description | Should -Match 'Risco:'
            $option.Description | Should -Match 'Desfazer:'
        }
        Get-PlanLog | Should -Match 'APROVADO perfil=Casa plano=preset:gaming itens=file-extensions desmarcados=high-performance'
    }

    It 'without approval nothing is approved and the refusal is recorded' {
        $tweaks = @('file-extensions') | ForEach-Object { Get-WinForgeTweakById -Id $_ }
        $plan = New-WinForgeTweakPlan -Source 'importacao' -Tweaks $tweaks
        $global:WinForgeTestPicked = $null

        Read-WinForgeTweakPlanApproval -Plan $plan -Message 'Plano' | Should -BeNullOrEmpty
        Get-PlanLog | Should -Match 'NAO-APROVADO perfil=Casa plano=importacao'
    }

    It 'preset and import flows go through the plan approval, never apply directly' {
        $source = [System.IO.File]::ReadAllText((Join-Path $script:Root 'modules/Tweaks.psm1'))
        @([regex]::Matches($source, 'Read-WinForgeTweakPlanApproval -Plan \$plan')).Count | Should -Be 2
        $source | Should -Match 'preset:\$\(\$chosen\.Id\)'
        $source | Should -Match 'Source "importacao"'
    }

    It 'importing shows the plan and, without approval, applies nothing' {
        $file = Join-Path $script:TestData 'ajustes.json'
        [void](New-Item -ItemType Directory -Path $script:TestData -Force)
        $document = [ordered]@{ Format = 'WinForge.Tweaks'; Version = 1; Applied = @('file-extensions', 'high-performance', 'ajuste-que-nao-existe') }
        [System.IO.File]::WriteAllText($file, ($document | ConvertTo-Json), [System.Text.Encoding]::UTF8)

        $global:WinForgeTestPicked = $null
        $result = Invoke-WinForgeTweakImportFile -Path $file
        $result.Kind | Should -Be 'Skipped'
        $result.Detail | Should -Match 'nada foi importado'
        Get-PlanLog | Should -Match 'NAO-APROVADO perfil=Casa plano=importacao recusados=ajuste-que-nao-existe'
    }

    It 'approved import records the result item by item, including unmarked and refused' {
        $file = Join-Path $script:TestData 'ajustes-aprovado.json'
        [void](New-Item -ItemType Directory -Path $script:TestData -Force)
        $document = [ordered]@{ Format = 'WinForge.Tweaks'; Version = 1; Applied = @('file-extensions', 'high-performance', 'ajuste-que-nao-existe') }
        [System.IO.File]::WriteAllText($file, ($document | ConvertTo-Json), [System.Text.Encoding]::UTF8)

        # Only the normal item is approved; the energy item stays unmarked and the unknown refused.
        # On Linux the registry write itself fails per item, which is exactly the recorded result.
        $global:WinForgeTestPicked = @('file-extensions')
        [void](Invoke-WinForgeTweakImportFile -Path $file)

        $log = Get-PlanLog
        $log | Should -Match 'RESULTADO perfil=Casa plano=importacao item=file-extensions resultado='
        $log | Should -Match 'RESULTADO perfil=Casa plano=importacao item=high-performance resultado=Desmarcado'
        $log | Should -Match 'RESULTADO perfil=Casa plano=importacao item=ajuste-que-nao-existe resultado=Recusado'
    }
}

Describe 'Imported JSON is data, not instruction' {
    BeforeAll {
        [void](New-Item -ItemType Directory -Path $script:TestData -Force)
        function script:Write-ImportFile {
            param ([string]$Name, [string]$Content)
            $path = Join-Path $script:TestData $Name
            [System.IO.File]::WriteAllText($path, $Content, [System.Text.Encoding]::UTF8)
            return $path
        }
    }

    It 'malformed JSON is refused with a clear message' {
        $path = Write-ImportFile -Name 'malformado.json' -Content '{ isto nao e json'
        { Read-WinForgeTweakExport -Path $path } | Should -Throw '*não é um JSON válido*Nada foi importado*'
    }

    It 'wrong format, version and schema are refused' {
        { Read-WinForgeTweakExport -Path (Write-ImportFile -Name 'formato.json' -Content '{"Format":"Outro","Version":1,"Applied":[]}') } | Should -Throw '*Nada foi importado*'
        { Read-WinForgeTweakExport -Path (Write-ImportFile -Name 'versao.json' -Content '{"Format":"WinForge.Tweaks","Version":2,"Applied":[]}') } | Should -Throw '*versão*Nada foi importado*'
        { Read-WinForgeTweakExport -Path (Write-ImportFile -Name 'lista.json' -Content '{"Format":"WinForge.Tweaks","Version":1,"Applied":"file-extensions"}') } | Should -Throw '*fora do formato*Nada foi importado*'
        { Read-WinForgeTweakExport -Path (Write-ImportFile -Name 'tipo.json' -Content '{"Format":"WinForge.Tweaks","Version":1,"Applied":[123]}') } | Should -Throw '*fora do formato*Nada foi importado*'
        { Read-WinForgeTweakExport -Path (Write-ImportFile -Name 'valor.json' -Content '{"Format":"WinForge.Tweaks","Version":1,"Applied":["Bad Id!"]}') } | Should -Throw '*fora do formato*Nada foi importado*'
        { Read-WinForgeTweakExport -Path (Write-ImportFile -Name 'raiz.json' -Content '["file-extensions"]') } | Should -Throw '*Nada foi importado*'
    }

    It 'too many items and an oversized file are refused' {
        $many = [ordered]@{ Format = 'WinForge.Tweaks'; Version = 1; Applied = @(1..201 | ForEach-Object { "ajuste-$_" }) }
        { Read-WinForgeTweakExport -Path (Write-ImportFile -Name 'muitos.json' -Content ($many | ConvertTo-Json)) } | Should -Throw '*itens demais*Nada foi importado*'

        $big = Write-ImportFile -Name 'grande.json' -Content ('{"Format":"WinForge.Tweaks","Version":1,"Applied":[],"Computer":"' + ('x' * 300000) + '"}')
        { Read-WinForgeTweakExport -Path $big } | Should -Throw '*grande demais*Nada foi importado*'
    }

    It 'a valid export separates known from unknown items' {
        $path = Write-ImportFile -Name 'valido.json' -Content '{"Format":"WinForge.Tweaks","Version":1,"Computer":"PC-SALA","Applied":["file-extensions","ajuste-que-nao-existe","file-extensions"]}'
        $export = Read-WinForgeTweakExport -Path $path
        @($export.Ids) | Should -Be @('file-extensions')
        @($export.Unknown) | Should -Be @('ajuste-que-nao-existe')
        $export.Computer | Should -Be 'PC-SALA'
    }
}
