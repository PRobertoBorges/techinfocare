# SPDX-License-Identifier: GPL-3.0-only
# Copyright (C) 2026 Guilherme Henn
# Pester 5 tests for launch and trust (TechInfoCare 4, Fase 2, lote 5; audit item 6). Run on Linux:
# no real certificate, no Windows action; the signature status is injected where the decision is tested.

BeforeAll {
    $root = Split-Path -Parent $PSScriptRoot
    $script:TestData = Join-Path ([System.IO.Path]::GetTempPath()) "TechInfoCare-trust-tests-$PID"
    $env:LOCALAPPDATA = $script:TestData
    $env:TECHINFOCARE_LANG = 'pt'
    Remove-Item -Path Env:TECHINFOCARE_REQUIRE_SIGNED -ErrorAction SilentlyContinue
    Remove-Item -Path Env:TECHINFOCARE_SKIP_INTEGRITY -ErrorAction SilentlyContinue

    foreach ($name in @('Core', 'Install')) {
        Import-Module -Name (Join-Path $root "modules/$name.psm1") -Force -DisableNameChecking -Global
    }

    function Reset-TrustGate {
        InModuleScope Core { $script:WinForgeTrustChecked = $false }
    }

    function New-FakePackage {
        param ([Parameter(Mandatory)][string]$Folder)

        foreach ($relative in @('TechInfoCare.Gui.ps1', 'TechInfoCare.Console.ps1', 'TechInfoCare.cmd', 'modules/Modules.psd1', 'modules/Core.psm1', 'gui/MainWindow.xaml', 'README.md')) {
            $path = $Folder
            foreach ($part in ($relative -split '/')) { $path = Join-Path $path $part }
            [void](New-Item -ItemType Directory -Path (Split-Path -Parent $path) -Force)
            [System.IO.File]::WriteAllText($path, "conteudo de $relative`r`n", [System.Text.Encoding]::UTF8)
        }

        $files = @('TechInfoCare.Gui.ps1', 'TechInfoCare.Console.ps1', 'TechInfoCare.cmd', 'modules/Modules.psd1', 'modules/Core.psm1', 'gui/MainWindow.xaml', 'README.md')
        $manifest = New-WinForgePackageManifestText -Root $Folder -Files $files
        [System.IO.File]::WriteAllText((Join-Path $Folder 'MANIFEST.sha256'), $manifest, [System.Text.Encoding]::ASCII)
        return $files
    }
}

AfterAll {
    Remove-Item -LiteralPath $script:TestData -Recurse -Force -ErrorAction SilentlyContinue
    Remove-Item -Path Env:TECHINFOCARE_REQUIRE_SIGNED -ErrorAction SilentlyContinue
}

Describe 'Launch policy helper' {
    It 'valid signature launches AllSigned, without Bypass' {
        $policy = Get-WinForgeLaunchPolicy -ScriptPath (Join-Path $root 'TechInfoCare.Gui.ps1') -SignatureStatus 'Valid'
        $policy.Policy | Should -Be 'AllSigned'
        $policy.Signed | Should -BeTrue

        $arguments = Get-WinForgeLaunchArguments -ScriptPath 'C:\TechInfoCare\TechInfoCare.Gui.ps1' -STA -SignatureStatus 'Valid'
        $arguments | Should -Match '-ExecutionPolicy AllSigned'
        $arguments | Should -Not -Match 'Bypass'
        $arguments | Should -Not -Match 'WindowStyle Hidden'
    }

    It 'unsigned launches Bypass only in this process, documented in the reason' {
        $policy = Get-WinForgeLaunchPolicy -ScriptPath (Join-Path $root 'TechInfoCare.Gui.ps1') -SignatureStatus 'NotSigned'
        $policy.Policy | Should -Be 'Bypass'
        $policy.Signed | Should -BeFalse
        $policy.Reason | Should -Match 'so neste processo'

        $arguments = Get-WinForgeLaunchArguments -ScriptPath 'C:\TechInfoCare\TechInfoCare.Agent.ps1' -STA -Hidden -SignatureStatus 'NotSigned'
        $arguments | Should -Match '-ExecutionPolicy Bypass -STA -WindowStyle Hidden'
    }

    It 'no launcher unlocks a whole folder, and Bypass is not hardcoded outside the helper' {
        foreach ($cmd in @(Get-ChildItem -LiteralPath $root -Filter 'TechInfoCare*.cmd' -File)) {
            $text = [System.IO.File]::ReadAllText($cmd.FullName)
            $text | Should -Not -Match 'Unblock-File'
            $text | Should -Not -Match '-ExecutionPolicy Bypass'
            $text | Should -Match 'TECHINFOCARE_POLICY'
            $text | Should -Match 'AllSigned'
        }

        $hardcoded = @(foreach ($file in @(Get-ChildItem -LiteralPath (Join-Path $root 'modules') -Filter '*.psm1' -File) + @(Get-ChildItem -LiteralPath $root -Filter 'TechInfoCare.*.ps1' -File)) {
                foreach ($line in @([System.IO.File]::ReadAllLines($file.FullName))) {
                    if ($line -match 'ExecutionPolicy Bypass' -and $line.TrimStart() -notmatch '^#') { "$($file.Name): $line" }
                }
            })
        $hardcoded.Count | Should -Be 0 -Because ($hardcoded -join ' | ')

        # The one remaining Unblock-File is per installed file, after the manifest checks out (Install.psm1).
        $install = [System.IO.File]::ReadAllText((Join-Path $root 'modules/Install.psm1'))
        ([regex]::Matches($install, 'Unblock-File')).Count | Should -Be 1
        $install | Should -Match 'if \(\$manifestVerified\)'
    }
}

Describe 'Package manifest integrity' {
    BeforeEach {
        $script:Package = Join-Path $script:TestData "pacote-$([guid]::NewGuid().ToString('N').Substring(0, 8))"
        [void](New-FakePackage -Folder $script:Package)
    }

    It 'generated manifest verifies intact, full and critical-only' {
        $full = Test-WinForgePackageIntegrity -Root $script:Package
        $full.Status | Should -Be 'Ok'
        $full.Checked | Should -Be 7

        $critical = Test-WinForgePackageIntegrity -Root $script:Package -CriticalOnly
        $critical.Status | Should -Be 'Ok'
        $critical.Checked | Should -Be 6
    }

    It 'tampered file is detected' {
        [System.IO.File]::AppendAllText((Join-Path $script:Package 'modules/Core.psm1'), 'adulterado')
        $result = Test-WinForgePackageIntegrity -Root $script:Package -CriticalOnly
        $result.Status | Should -Be 'Failed'
        $result.Mismatched | Should -Contain 'modules/Core.psm1'
        $result.Detail | Should -Match 'alterado'
    }

    It 'missing file is detected' {
        Remove-Item -LiteralPath (Join-Path $script:Package 'gui/MainWindow.xaml') -Force
        $result = Test-WinForgePackageIntegrity -Root $script:Package -CriticalOnly
        $result.Status | Should -Be 'Failed'
        $result.Missing | Should -Contain 'gui/MainWindow.xaml'
        $result.Detail | Should -Match 'faltando'
    }

    It 'critical-only ignores a non-critical change, full check does not' {
        [System.IO.File]::AppendAllText((Join-Path $script:Package 'README.md'), 'mudou')
        (Test-WinForgePackageIntegrity -Root $script:Package -CriticalOnly).Status | Should -Be 'Ok'
        (Test-WinForgePackageIntegrity -Root $script:Package).Status | Should -Be 'Failed'
    }

    It 'no manifest is its own status (development clone), not a failure' {
        Remove-Item -LiteralPath (Join-Path $script:Package 'MANIFEST.sha256') -Force
        (Test-WinForgePackageIntegrity -Root $script:Package).Status | Should -Be 'MissingManifest'
    }

    It 'install refuses a tampered copy before touching the target' {
        [System.IO.File]::AppendAllText((Join-Path $script:Package 'modules/Core.psm1'), 'adulterado')
        $target = Join-Path $script:TestData "destino-$([guid]::NewGuid().ToString('N').Substring(0, 8))"
        $backup = Join-Path $script:TestData "copia-$([guid]::NewGuid().ToString('N').Substring(0, 8))"

        $result = Install-WinForgeFiles -Source $script:Package -Target $target -BackupFolder $backup
        $result.Ok | Should -BeFalse
        $result.Error | Should -Match 'integridade'
        (Test-Path -LiteralPath $target) | Should -BeFalse
    }
}

Describe 'RequireSigned and the unsigned notice' {
    BeforeEach {
        Reset-TrustGate
        Remove-Item -Path Env:TECHINFOCARE_REQUIRE_SIGNED -ErrorAction SilentlyContinue
    }

    It 'RequireSigned refuses an unsigned copy with a clear message' {
        { Assert-WinForgeTrust -Root $script:TestData -ScriptPath (Join-Path $root 'TechInfoCare.Gui.ps1') -RequireSigned -SignatureStatus 'NotSigned' } |
            Should -Throw '*RequireSigned*assinatura digital válida*'
    }

    It 'RequireSigned by environment refuses too, and a valid signature passes' {
        $env:TECHINFOCARE_REQUIRE_SIGNED = '1'
        { Assert-WinForgeTrust -Root $script:TestData -ScriptPath (Join-Path $root 'TechInfoCare.Gui.ps1') -SignatureStatus 'HashMismatch' } |
            Should -Throw '*RequireSigned*'

        Reset-TrustGate
        { Assert-WinForgeTrust -Root $script:TestData -ScriptPath (Join-Path $root 'TechInfoCare.Gui.ps1') -SignatureStatus 'Valid' } |
            Should -Not -Throw
    }

    It 'unsigned notice shows once per version and then stays quiet' {
        $data = Join-Path $script:TestData "aviso-$([guid]::NewGuid().ToString('N').Substring(0, 8))"
        $first = Get-WinForgeUnsignedNotice -ScriptPath (Join-Path $root 'TechInfoCare.Gui.ps1') -Surface Gui -SignatureStatus 'NotSigned' -DataPath $data -ProfileName 'Casa'
        $first | Should -Match 'não tem assinatura digital'
        (Get-WinForgeUnsignedNotice -ScriptPath (Join-Path $root 'TechInfoCare.Gui.ps1') -Surface Gui -SignatureStatus 'NotSigned' -DataPath $data -ProfileName 'Casa') |
            Should -BeNullOrEmpty
        (Get-WinForgeUnsignedNotice -ScriptPath (Join-Path $root 'TechInfoCare.Gui.ps1') -Surface Gui -SignatureStatus 'Valid' -DataPath $data -ProfileName 'Casa') |
            Should -BeNullOrEmpty
    }

    It 'Servidor profile writes no marker: console text, window log only' {
        $data = Join-Path $script:TestData "aviso-servidor-$([guid]::NewGuid().ToString('N').Substring(0, 8))"
        (Get-WinForgeUnsignedNotice -ScriptPath (Join-Path $root 'TechInfoCare.Console.ps1') -Surface Console -SignatureStatus 'NotSigned' -DataPath $data -ProfileName 'Servidor') |
            Should -Match 'não tem assinatura digital'
        (Get-WinForgeUnsignedNotice -ScriptPath (Join-Path $root 'TechInfoCare.Gui.ps1') -Surface Gui -SignatureStatus 'NotSigned' -DataPath $data -ProfileName 'Servidor') |
            Should -BeNullOrEmpty
        (Test-Path -LiteralPath $data) | Should -BeFalse
    }
}

Describe 'Reproducible package' {
    It 'zip carries the manifest, SHA256SUMS covers it, and rebuilding gives the same hash' {
        $folder = Join-Path $script:TestData "dist-$([guid]::NewGuid().ToString('N').Substring(0, 8))"
        $first = & (Join-Path $root 'tools/New-TechInfoCarePackage.ps1') -Destination (Join-Path $folder 'um.zip') 6> $null
        $second = & (Join-Path $root 'tools/New-TechInfoCarePackage.ps1') -Destination (Join-Path $folder 'dois.zip') 6> $null

        $first.Sha256 | Should -Be $second.Sha256
        (Test-Path -LiteralPath $first.ManifestPath -PathType Leaf) | Should -BeTrue
        (Test-Path -LiteralPath $first.SumsPath -PathType Leaf) | Should -BeTrue
        ([System.IO.File]::ReadAllText($first.SumsPath)) | Should -Match $first.ManifestSha256

        Add-Type -AssemblyName System.IO.Compression.FileSystem
        $zip = [System.IO.Compression.ZipFile]::OpenRead($first.Path)
        try {
            $names = @($zip.Entries | ForEach-Object { $_.FullName })
            $names | Should -Contain 'TechInfoCare/MANIFEST.sha256'
            $names | Should -Contain 'TechInfoCare/SHA256SUMS.txt'
            $names | Should -Contain 'TechInfoCare/LICENSE'
            @($names | Where-Object { $_ -match 'TechInfoCare/(tests|tools|docs|\.git)/' }).Count | Should -Be 0

            $sumsEntry = $zip.Entries | Where-Object { $_.FullName -eq 'TechInfoCare/SHA256SUMS.txt' } | Select-Object -First 1
            $reader = New-Object System.IO.StreamReader($sumsEntry.Open())
            try { $sums = $reader.ReadToEnd() } finally { $reader.Dispose() }
            $sums | Should -Match "$($first.ManifestSha256)  MANIFEST\.sha256"
        }
        finally { $zip.Dispose() }
    }
}
