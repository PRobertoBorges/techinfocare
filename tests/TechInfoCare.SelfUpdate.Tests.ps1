# SPDX-License-Identifier: GPL-3.0-only
# Copyright (C) 2026 Guilherme Henn
# Pester 5 tests for self-update decisions (TechInfoCare 4, lote 20). Fictional releases; no network.

BeforeAll {
    $root = Split-Path -Parent $PSScriptRoot
    $script:Root = $root
    $env:TECHINFOCARE_LANG = 'pt'
    foreach ($name in @('Core', 'Console', 'SelfUpdate', 'Navigation')) {
        Import-Module -Name (Join-Path $root "modules/$name.psm1") -Force -DisableNameChecking -Global
    }
    $script:Release = [PSCustomObject]@{
        tag_name = 'v4.1.0'; name = 'TechInfoCare 4.1.0'; body = 'Notas ficticias.'
        html_url = 'https://github.com/PRobertoBorges/techinfocare/releases/tag/v4.1.0'
        assets = @(
            [PSCustomObject]@{ name = 'TechInfoCare-4.1.0.zip'; browser_download_url = 'https://github.com/PRobertoBorges/techinfocare/releases/download/v4.1.0/TechInfoCare-4.1.0.zip' },
            [PSCustomObject]@{ name = 'SHA256SUMS.txt'; browser_download_url = 'https://github.com/PRobertoBorges/techinfocare/releases/download/v4.1.0/SHA256SUMS.txt' }
        )
    }
}

Describe 'Version comparison' {
    It 'orders semantic versions with v prefix and pre-release' {
        Compare-WinForgeVersion -A 'v4.1.0' -B '4.0.0' | Should -Be 1
        Compare-WinForgeVersion -A '4.0.0' -B '4.0.0' | Should -Be 0
        Compare-WinForgeVersion -A '4.0.0-dev' -B '4.0.0' | Should -Be -1
        Compare-WinForgeVersion -A '3.9.9' -B '4.0' | Should -Be -1
    }
}

Describe 'Release parsing and install locks' {
    It 'finds zip and sums assets' {
        $info = ConvertFrom-WinForgeRelease -Release $script:Release
        $info.Version | Should -Be '4.1.0'
        $info.Zip.Name | Should -Be 'TechInfoCare-4.1.0.zip'
        (Test-WinForgeUpdateInstallable -ReleaseInfo $info).Ok | Should -BeTrue
    }
    It 'refuses without published hash file' {
        $release = $script:Release.PSObject.Copy()
        $release.assets = @($script:Release.assets[0])
        $info = ConvertFrom-WinForgeRelease -Release $release
        (Test-WinForgeUpdateInstallable -ReleaseInfo $info).Ok | Should -BeFalse
    }
    It 'refuses download URL outside GitHub HTTPS' {
        Test-WinForgeGitHubUrl -Url 'https://example.com/TechInfoCare.zip' | Should -BeFalse
        Test-WinForgeGitHubUrl -Url 'http://github.com/x.zip' | Should -BeFalse
        Test-WinForgeGitHubUrl -Url 'https://github.com/PRobertoBorges/techinfocare/releases/download/v1/x.zip' | Should -BeTrue
    }
    It 'reads the expected hash from SHA256SUMS text' {
        $hash = 'a' * 64
        Get-WinForgeExpectedHash -SumsText "$hash  TechInfoCare-4.1.0.zip`n" -FileName 'TechInfoCare-4.1.0.zip' | Should -Be $hash
        Get-WinForgeExpectedHash -SumsText "$hash  outro.zip" -FileName 'TechInfoCare-4.1.0.zip' | Should -Be ''
    }
}

Describe 'Profile classification' {
    It 'app.update is Mutation' {
        Get-WinForgeNavAccess -Id 'app.update' | Should -Be 'Mutation'
    }
}
