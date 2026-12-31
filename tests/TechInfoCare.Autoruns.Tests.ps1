# SPDX-License-Identifier: GPL-3.0-only
# Copyright (C) 2026 Guilherme Henn
# Pester 5 tests for auditable autoruns (TechInfoCare 4, lote 21). Fictional entries only.

BeforeAll {
    $root = Split-Path -Parent $PSScriptRoot
    $script:Root = $root
    $env:TECHINFOCARE_LANG = 'pt'
    foreach ($name in @('Core', 'Console', 'Autoruns', 'Audit', 'Navigation')) {
        Import-Module -Name (Join-Path $root "modules/$name.psm1") -Force -DisableNameChecking -Global
    }
}

Describe 'Autorun risk classification' {
    It 'flags unsigned in a writable folder as high' {
        $e = [PSCustomObject]@{ Name='X'; Source='Run'; Command='C:\Users\a\AppData\Local\Temp\x.exe'; ExePath='C:\Users\a\AppData\Local\Temp\x.exe'; Exists=$true; Signature='NotSigned' }
        (Get-WinForgeAutorunRisk -Entry $e).Risk | Should -Be 'Alto'
    }
    It 'flags missing file as medium' {
        $e = [PSCustomObject]@{ Name='X'; Source='Run'; Command='"C:\Program Files\X\x.exe"'; ExePath='C:\Program Files\X\x.exe'; Exists=$false; Signature='Unknown' }
        (Get-WinForgeAutorunRisk -Entry $e).Risk | Should -Be 'Medio'
    }
    It 'flags encoded PowerShell as high' {
        $cmd = 'powershell -enc ' + ('A' * 60)
        Test-WinForgeAutorunEncodedCommand -Command $cmd | Should -BeTrue
        $e = [PSCustomObject]@{ Name='X'; Source='Run'; Command=$cmd; ExePath='C:\Windows\System32\WindowsPowerShell\v1.0\powershell.exe'; Exists=$true; Signature='Valid' }
        (Get-WinForgeAutorunRisk -Entry $e).Risk | Should -Be 'Alto'
    }
    It 'signed in Program Files is ok' {
        $e = [PSCustomObject]@{ Name='X'; Source='Run'; Command='"C:\Program Files\X\x.exe" /min'; ExePath='C:\Program Files\X\x.exe'; Exists=$true; Signature='Valid' }
        (Get-WinForgeAutorunRisk -Entry $e).Risk | Should -Be 'Ok'
    }
    It 'parses the executable from the command line' {
        Get-WinForgeAutorunExePath -Command '"C:\Program Files\X Y\x.exe" /min' | Should -Be 'C:\Program Files\X Y\x.exe'
        Get-WinForgeAutorunExePath -Command 'C:\Tools\x.exe -silent' | Should -Be 'C:\Tools\x.exe'
    }
}

Describe 'Autoruns in navigation and audit' {
    It 'is classified Read' {
        Get-WinForgeNavAccess -Id 'diagnostics.autoruns' | Should -Be 'Read'
        Get-WinForgeCommandAccess -Command 'Show-WinForgeAutoruns' | Should -Be 'Read'
    }
    It 'audit complete flags high-risk autoruns by counts only' {
        $data = @{ OsCaption='Windows 11'; OsBuild='1'; AutorunHighRiskCount=2; AutorunMissingCount=1 }
        $f = @(Get-WinForgeAuditFindings -Data $data -Scope Completa | Where-Object { $_.Id -eq 'sistema.autoruns' })
        $f.Count | Should -Be 1
        $f[0].Risk | Should -Be 'Alto'
        $f[0].Evidence | Should -Not -Match 'C:\\'
    }
    It 'audit summary scope has no autorun finding' {
        $data = @{ OsCaption='Windows 11'; OsBuild='1'; AutorunHighRiskCount=2; AutorunMissingCount=1 }
        @(Get-WinForgeAuditFindings -Data $data -Scope Resumida | Where-Object { $_.Id -eq 'sistema.autoruns' }).Count | Should -Be 0
    }
}
