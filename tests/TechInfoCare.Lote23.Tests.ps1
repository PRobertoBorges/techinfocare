# SPDX-License-Identifier: GPL-3.0-only
# Copyright (C) 2026 Guilherme Henn
# Pester 5 tests for lote 23 (ajustes do teste real no BRGS, 31/12/2026): instalador sem
# parâmetro duplicado, monitor desmarcado, pasta de instalação escolhível, texto dos itens,
# canal do Office por GUID, plural do veredito e ativação honesta. Dados fictícios.

BeforeAll {
    $root = Split-Path -Parent $PSScriptRoot
    $script:Root = $root
    $env:LOCALAPPDATA = Join-Path ([System.IO.Path]::GetTempPath()) "TechInfoCare-lote23-tests-$PID"
    Remove-Item -Path Env:TECHINFOCARE_PROFILE -ErrorAction SilentlyContinue
    $env:TECHINFOCARE_LANG = 'pt'
    foreach ($name in @('Core', 'Console', 'Audit', 'Office', 'Install', 'SetupWindow', 'Checkup', 'Navigation')) {
        Import-Module -Name (Join-Path $root "modules/$name.psm1") -Force -DisableNameChecking -Global
    }
}

Describe 'Installer arguments are never duplicated' {
    It 'assembles the four monitor/schedule scenarios with each parameter once' {
        foreach ($monitor in @($false, $true)) {
            foreach ($schedule in @($false, $true)) {
                $arguments = Get-WinForgeSetupInstallArguments -Desktop $true -Monitor $monitor -Schedule $schedule
                @($arguments.Keys).Count | Should -Be 3
                $arguments.EnableMonitor | Should -Be $monitor
                $arguments.EnableScheduleDay | Should -Be $(if ($schedule) { 1 } else { 0 })
                $arguments.DesktopShortcut | Should -BeTrue
            }
        }
    }
    It 'setup script calls Install-WinForgePackage by splatting, with no repeated parameter name' {
        $source = [System.IO.File]::ReadAllText((Join-Path $script:Root 'TechInfoCare.Setup.ps1'))
        $source | Should -Not -Match '-EnableMonitor:[^\r\n]*-EnableMonitor:'
        $source | Should -Not -Match '-EnableScheduleDay[^\r\n]*-EnableScheduleDay'
        ([regex]::Matches($source, '@installArguments')).Count | Should -Be 2
    }
}

Describe 'Installer defaults and folder choice' {
    It 'fresh-install screen: monitor and schedule unchecked, desktop checked, folder picker with default' {
        $screen = Get-WinForgeSetupConfirmScreen -Mode Install -Build '4.0.0' -Root 'C:\Program Files\TechInfoCare'
        @($screen.Options | Where-Object { $_.Id -eq 'Monitor' })[0].Checked | Should -BeFalse
        @($screen.Options | Where-Object { $_.Id -eq 'Schedule' })[0].Checked | Should -BeFalse
        @($screen.Options | Where-Object { $_.Id -eq 'Desktop' })[0].Checked | Should -BeTrue
        $screen.FolderPicker.Path | Should -Be 'C:\Program Files\TechInfoCare'
        $screen.FolderPicker.BrowseText | Should -Match 'Procurar'
    }
    It 'update screen has no folder picker (installed folder stays)' {
        $screen = Get-WinForgeSetupConfirmScreen -Mode Update -Build '4.0.0' -Current '3.0.0' -Root 'D:\Apps\TechInfoCare'
        $screen.FolderPicker | Should -BeNullOrEmpty
    }
    It 'validates and resolves the chosen folder' {
        Resolve-WinForgeSetupInstallFolder -Path 'D:\Apps\TechInfoCare' | Should -Be 'D:\Apps\TechInfoCare'
        Resolve-WinForgeSetupInstallFolder -Path 'D:\Apps' -FromBrowse | Should -Be 'D:\Apps\TechInfoCare'
        Resolve-WinForgeSetupInstallFolder -Path 'D:\Apps\TechInfoCare' -FromBrowse | Should -Be 'D:\Apps\TechInfoCare'
        Resolve-WinForgeSetupInstallFolder -Path '\\servidor\apps\TechInfoCare' | Should -Be '\\servidor\apps\TechInfoCare'
        Resolve-WinForgeSetupInstallFolder -Path '' | Should -Be ''
        Resolve-WinForgeSetupInstallFolder -Path 'TechInfoCare' | Should -Be ''
        Resolve-WinForgeSetupInstallFolder -Path 'C:\' | Should -Be ''
        Resolve-WinForgeSetupInstallFolder -Path 'C:\Pasta|ruim' | Should -Be ''
    }
    It 'window has the native folder picker wired' {
        $xaml = [System.IO.File]::ReadAllText((Join-Path $script:Root 'gui/SetupWindow.xaml'))
        $xaml | Should -Match 'FolderBrowse'
        $xaml | Should -Match 'FolderPath'
        $window = [System.IO.File]::ReadAllText((Join-Path $script:Root 'modules/SetupWindow.psm1'))
        $window | Should -Match 'FolderBrowserDialog'
    }
}

Describe 'Items wording' {
    It 'checkup headline uses item/itens pedem sua atenção' {
        $source = [System.IO.File]::ReadAllText((Join-Path $script:Root 'modules/Checkup.psm1'))
        $source | Should -Match "item pede sua atenção"
        $source | Should -Match "itens pedem sua atenção"
        $source | Should -Not -Match 'pontos pedem você'
    }
}

Describe 'Office channel by GUID' {
    It 'maps the known channel GUIDs to friendly names' {
        Get-WinForgeOfficeChannelName -AudienceId 'http://officecdn.microsoft.com/pr/492350f6-3a01-4f97-b9c0-c7c6ddf67d60' | Should -Match 'Current Channel'
        Get-WinForgeOfficeChannelName -AudienceId '55336b82-a18d-4dd6-b5f6-9e5095c314a6' | Should -Match 'Monthly Enterprise'
        Get-WinForgeOfficeChannelName -AudienceId '7ffbc6bf-bc32-4f92-8982-f9dd17fd3114' | Should -Match 'Semi-Annual Enterprise'
        Get-WinForgeOfficeChannelName -AudienceId 'b8f9b850-328d-4355-9145-c59439a0c4cf' | Should -Match 'Semi-Annual Preview'
        Get-WinForgeOfficeChannelName -AudienceId '5440fd1f-7ecb-4221-8110-145efaa6372f' | Should -Match 'Beta'
        Get-WinForgeOfficeChannelName -AudienceId '64256afe-f5d9-4f86-8936-8840a6a4f5be' | Should -Match 'Preview'
    }
    It 'unknown GUID shows the code with an explanation, never a guessed name' {
        $name = Get-WinForgeOfficeChannelName -AudienceId '11111111-2222-3333-4444-555555555555'
        $name | Should -Match 'não reconhecido'
        $name | Should -Match '11111111-2222-3333-4444-555555555555'
    }
    It 'AudienceId names still work' {
        Get-WinForgeOfficeChannelName -AudienceId 'Production::CC' | Should -Match 'Current Channel'
    }
}

Describe 'Office verdict plural and honest activation' {
    It 'one problem reads 1 ponto de atenção, two read 2 pontos' {
        $one = Get-WinForgeOfficeAssessment -Data @{ Installed = $true; Kind = 'ClickToRun'; Version = '16.0.1'; Platform = 'x64'; UpdatesEnabled = $false; Licensed = $true }
        $one.Verdict | Should -Match '1 ponto de atenção'
        $one.Verdict | Should -Not -Match '\(s\)'
        $two = Get-WinForgeOfficeAssessment -Data @{ Installed = $true; Kind = 'ClickToRun'; Version = '16.0.1'; Platform = 'x64'; UpdatesEnabled = $false; Licensed = $false }
        $two.Verdict | Should -Match '2 pontos de atenção'
    }
    It 'subscription evidence counts as activated even without SPP' {
        (Get-WinForgeOfficeLicenseState -SppStatuses @(0) -SubscriptionLicenseCount 2).Licensed | Should -BeTrue
        (Get-WinForgeOfficeLicenseState -SppStatuses @() -LicensingRegistryPresent $true).Licensed | Should -BeTrue
        (Get-WinForgeOfficeLicenseState -SppStatuses @(1)).Licensed | Should -BeTrue
    }
    It 'inconclusive never affirms not activated' {
        (Get-WinForgeOfficeLicenseState -SppStatuses @()).Licensed | Should -BeNullOrEmpty
        (Get-WinForgeOfficeLicenseState -SppStatuses @(0)).Licensed | Should -BeFalse
        $result = Get-WinForgeOfficeAssessment -Data @{ Installed = $true; Kind = 'ClickToRun'; Version = '16.0.1'; Platform = 'x64'; UpdatesEnabled = $true; Licensed = $false }
        $activation = @($result.Lines | Where-Object { $_.Label -eq 'Ativação' })[0]
        $activation.Value | Should -Match 'não foi possível confirmar'
        $activation.Value | Should -Not -Match 'não ativado'
        $activation.Level | Should -Be 'Warn'
    }
    It 'subscription activation is named on screen' {
        $result = Get-WinForgeOfficeAssessment -Data @{ Installed = $true; Kind = 'ClickToRun'; Version = '16.0.1'; Platform = 'x64'; UpdatesEnabled = $true; Licensed = $true; LicenseSource = 'Assinatura' }
        @($result.Lines | Where-Object { $_.Label -eq 'Ativação' })[0].Value | Should -Match 'assinatura Microsoft 365'
    }
}

Describe 'Summary card height grows with the window (lote 23)' {
    BeforeAll {
        Import-Module -Name (Join-Path $script:Root 'modules/GuiDesign.psm1') -Force -DisableNameChecking -Global
    }
    It 'maximized window: cap is generous and proportional, not the fixed 232' {
        $layout = Get-WinForgeSummaryLayout -ViewHeight 1000 -HeroTop 80 -SummaryTop 220 -SummaryHeight 300 -DetailsHeight 60 -Usual 232
        $layout.SummaryMaxHeight | Should -BeGreaterThan 300
        $layout.SummaryMaxHeight | Should -BeLessOrEqual 620
    }
    It 'small window: room still wins and details keep their space' {
        $layout = Get-WinForgeSummaryLayout -ViewHeight 520 -HeroTop 80 -SummaryTop 220 -SummaryHeight 300 -DetailsHeight 60 -Usual 232
        $layout.SummaryMaxHeight | Should -Be (520 - 220 - 60 - 37)
    }
    It 'details open: smaller share, remainder stays with details' {
        $layout = Get-WinForgeSummaryLayout -ViewHeight 1000 -HeroTop 80 -SummaryTop 220 -SummaryHeight 600 -DetailsHeight 300 -Usual 132
        $layout.SummaryMaxHeight | Should -BeLessOrEqual 450
    }
    It 'expanded summary still takes all the room' {
        $layout = Get-WinForgeSummaryLayout -ViewHeight 1000 -HeroTop 80 -SummaryTop 220 -SummaryHeight 600 -DetailsHeight 60 -Usual 232 -Expanded
        $layout.SummaryMaxHeight | Should -Be (1000 - 220 - 60 - 37)
    }
}
