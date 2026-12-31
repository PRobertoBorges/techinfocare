# SPDX-License-Identifier: GPL-3.0-only
# Copyright (C) 2026 Guilherme Henn
# Pester 5 tests for slow-boot reading (TechInfoCare 4, lote 17). Fictional event XML only.

BeforeAll {
    $root = Split-Path -Parent $PSScriptRoot
    $env:TECHINFOCARE_LANG = 'pt'
    $env:LOCALAPPDATA = Join-Path ([System.IO.Path]::GetTempPath()) "TechInfoCare-boot-tests-$PID"
    foreach ($name in @('Core', 'Console', 'Boot', 'Audit', 'Navigation')) {
        Import-Module -Name (Join-Path $root "modules/$name.psm1") -Force -DisableNameChecking -Global
    }
    $script:BootXml = '<Event><System><EventID>100</EventID></System><EventData><Data Name="BootTime">62000</Data><Data Name="MainPathBootTime">41000</Data><Data Name="BootPostBootTime">21000</Data></EventData></Event>'
    $script:DelayXml = '<Event><System><EventID>101</EventID></System><EventData><Data Name="Name">Teams.exe</Data><Data Name="TotalTime">18000</Data><Data Name="DegradationTime">12000</Data></EventData></Event>'
}

Describe 'Boot event parsing' {
    It 'parses event 100 times in seconds' {
        $boot = ConvertFrom-WinForgeBootEventXml -Xml $script:BootXml
        $boot.Kind | Should -Be 'Boot'
        $boot.BootSeconds | Should -Be 62
        $boot.MainPathSeconds | Should -Be 41
        $boot.PostBootSeconds | Should -Be 21
    }
    It 'parses a delay event with degradation' {
        $delay = ConvertFrom-WinForgeBootEventXml -Xml $script:DelayXml
        $delay.Name | Should -Be 'Teams.exe'
        $delay.Category | Should -Be 'Aplicativo'
        $delay.DegradationSeconds | Should -Be 12
    }
    It 'returns null for broken XML' {
        ConvertFrom-WinForgeBootEventXml -Xml 'nao e xml' | Should -BeNullOrEmpty
    }
}

Describe 'Boot assessment' {
    It 'bands by disk type' {
        $boots = @([PSCustomObject]@{ BootSeconds = 100 })
        (Get-WinForgeBootAssessment -Boots $boots -DiskType 'SSD').Verdict | Should -Be 'lento'
        (Get-WinForgeBootAssessment -Boots $boots -DiskType 'HDD').Verdict | Should -Be 'normal'
        (Get-WinForgeBootAssessment -Boots @([PSCustomObject]@{ BootSeconds = 30 }) -DiskType 'NVMe').Verdict | Should -Be 'rápido'
    }
    It 'detects worsening trend' {
        $boots = @(130, 125, 120, 80, 75, 70 | ForEach-Object { [PSCustomObject]@{ BootSeconds = $_ } })
        (Get-WinForgeBootAssessment -Boots $boots).Trend | Should -Be 'piorando'
    }
    It 'groups degraders and marks startup items' {
        $delays = @(
            [PSCustomObject]@{ Name = 'Teams.exe'; Category = 'Aplicativo'; DegradationSeconds = 12 },
            [PSCustomObject]@{ Name = 'Teams.exe'; Category = 'Aplicativo'; DegradationSeconds = 8 },
            [PSCustomObject]@{ Name = 'OutroServico'; Category = 'Serviço'; DegradationSeconds = 3 }
        )
        $grouped = @(Get-WinForgeBootDegraders -Delays $delays -StartupNames @('Microsoft Teams', 'C:\Apps\Teams.exe'))
        $grouped[0].Name | Should -Be 'Teams.exe'
        $grouped[0].AverageSeconds | Should -Be 10
        $grouped[0].InStartup | Should -BeTrue
        $grouped[1].InStartup | Should -BeFalse
    }
}

Describe 'Boot dirty startup paths (lote 30)' {
    It 'normalizes quoted commands with arguments' {
        ConvertTo-WinForgeBootNameKey -Text '"C:\Program Files\Microsoft Teams\current\Teams.exe" --processStart "Teams.exe"' | Should -Be 'teams'
        ConvertTo-WinForgeBootNameKey -Text 'C:\Program Files (x86)\Google\Chrome\Application\chrome.exe --no-startup-window' | Should -Be 'chrome'
    }
    It 'normalizes variables, missing drive and relative paths' {
        ConvertTo-WinForgeBootNameKey -Text '%LOCALAPPDATA%\Microsoft\OneDrive\OneDrive.exe /background' | Should -Be 'onedrive'
        ConvertTo-WinForgeBootNameKey -Text '\SystemRoot\System32\drivers\SomeDriver.sys' | Should -Be 'somedriver'
        ConvertTo-WinForgeBootNameKey -Text 'Apps\Spotify.exe' | Should -Be 'spotify'
        ConvertTo-WinForgeBootNameKey -Text 'rundll32.exe shell32.dll,Control_RunDLL' | Should -Be 'rundll32'
    }
    It 'survives invalid and control characters without throwing' {
        { ConvertTo-WinForgeBootNameKey -Text '"C:\Apps\foo<bar>|baz?.exe" /x' } | Should -Not -Throw
        ConvertTo-WinForgeBootNameKey -Text "C:\Apps\Tea`0ms.exe" | Should -Be 'teams'
        ConvertTo-WinForgeBootNameKey -Text '"""' | Should -Be ''
        ConvertTo-WinForgeBootNameKey -Text '' | Should -Be ''
        ConvertTo-WinForgeBootNameKey -Text $null | Should -Be ''
    }
    It 'keeps plain labels readable' {
        ConvertTo-WinForgeBootNameKey -Text 'Microsoft Teams' | Should -Be 'microsoft teams'
        ConvertTo-WinForgeBootBaseName -Text '"C:\Program Files\AMD\CNext\CNext\cncmd.exe" startwithdelay' | Should -Be 'cncmd.exe'
    }
    It 'crosses degraders with dirty startup commands and ignores unusable names' {
        $delays = @(
            [PSCustomObject]@{ Name = 'Teams.exe'; Category = 'Aplicativo'; DegradationSeconds = 12 },
            [PSCustomObject]@{ Name = '"""'; Category = 'Aplicativo'; DegradationSeconds = 5 },
            [PSCustomObject]@{ Name = 'OneDrive.exe'; Category = 'Aplicativo'; DegradationSeconds = 4 }
        )
        $startup = @(
            '"C:\Users\Alguem\AppData\Local\Microsoft\Teams\current\Teams.exe" --processStart "Teams.exe"',
            '%LOCALAPPDATA%\Microsoft\OneDrive\OneDrive.exe /background',
            '"C:\Apps\foo<bar>.exe"'
        )
        $grouped = @(Get-WinForgeBootDegraders -Delays $delays -StartupNames $startup)
        $grouped.Count | Should -Be 2
        ($grouped | Where-Object { $_.Name -eq 'Teams.exe' }).InStartup | Should -BeTrue
        ($grouped | Where-Object { $_.Name -eq 'OneDrive.exe' }).InStartup | Should -BeTrue
    }
    It 'parses a delay event whose only name is a dirty path' {
        $xml = '<Event><System><EventID>102</EventID></System><EventData><Data Name="Path">\SystemRoot\System32\drivers\foo&lt;bar&gt;.sys</Data><Data Name="DegradationTime">3000</Data></EventData></Event>'
        $delay = ConvertFrom-WinForgeBootEventXml -Xml $xml
        $delay.Name | Should -Be 'foobar.sys'
        $delay.Category | Should -Be 'Driver'
    }
}

Describe 'Boot in audit and navigation' {
    It 'flags slow boot only in the complete scope' {
        $data = @{ OsCaption = 'Windows 11'; OsBuild = '26100'; BootAverageSeconds = 300 }
        $complete = @(Get-WinForgeAuditFindings -Data $data -Scope 'Completa' | Where-Object { $_.Id -eq 'sistema.inicializacao' })
        $complete[0].Risk | Should -Be 'Alto'
        @(Get-WinForgeAuditFindings -Data $data -Scope 'Resumida' | Where-Object { $_.Id -eq 'sistema.inicializacao' }).Count | Should -Be 0
        $data.BootAverageSeconds = 150
        @(Get-WinForgeAuditFindings -Data $data -Scope 'Completa' | Where-Object { $_.Id -eq 'sistema.inicializacao' })[0].Risk | Should -Be 'Medio'
    }
    It 'classifies the boot item as Read' {
        Get-WinForgeNavAccess -Id 'diagnostics.boot' | Should -Be 'Read'
        Get-WinForgeCommandAccess -Command 'Show-WinForgeBootPerformance' | Should -Be 'Read'
    }
}
