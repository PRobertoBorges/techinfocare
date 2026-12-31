# SPDX-License-Identifier: GPL-3.0-only
# Copyright (C) 2026 Guilherme Henn
# Pester 5 tests for the internet speed measurement math (TechInfoCare 4, lote 13).
# Fictional samples only; no network is touched.

BeforeAll {
    $root = Split-Path -Parent $PSScriptRoot
    $env:TECHINFOCARE_LANG = 'pt'
    foreach ($name in @('Core', 'Console', 'Network')) {
        Import-Module -Name (Join-Path $root "modules/$name.psm1") -Force -DisableNameChecking -Global
    }
}

Describe 'Jitter' {
    It 'averages the variation between neighbour samples' {
        Get-WinForgeJitterMs -Samples @(10, 12, 11, 20) | Should -Be 4
    }
    It 'is null with fewer than two samples' {
        Get-WinForgeJitterMs -Samples @(10) | Should -BeNullOrEmpty
        Get-WinForgeJitterMs -Samples @() | Should -BeNullOrEmpty
    }
}

Describe 'Steady download speed' {
    It 'ignores the connection warmup' {
        $samples = @(
            [PSCustomObject]@{ Seconds = 0.25; Bytes = 1000000 },
            [PSCustomObject]@{ Seconds = 1.25; Bytes = 13500000 }
        )
        Get-WinForgeSteadyMbps -Samples $samples | Should -Be 100
    }
}
