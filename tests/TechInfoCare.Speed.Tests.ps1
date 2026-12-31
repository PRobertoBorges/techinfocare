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

Describe 'Parallel speed plan (lote 26)' {
    It 'splits the data cap across streams and never exceeds the 25 MB request ceiling' {
        $plan = Get-WinForgeParallelSpeedPlan -MaxBytes 100000000 -Streams 6 -ChunkBytes 100000000
        $plan.Streams | Should -Be 6
        $plan.ChunkBytes | Should -Be 25000000
        ($plan.Quotas | Measure-Object -Sum).Sum | Should -Be 100000000
    }
    It 'clamps streams to at most six' {
        (Get-WinForgeParallelSpeedPlan -MaxBytes 6000000 -Streams 20).Streams | Should -Be 6
    }
}

Describe 'Parallel samples (lote 26)' {
    It 'sums the flows at each instant' {
        $flowA = @([PSCustomObject]@{ Seconds = 0.5; Bytes = 1000000 }, [PSCustomObject]@{ Seconds = 1.5; Bytes = 3000000 })
        $flowB = @([PSCustomObject]@{ Seconds = 1.0; Bytes = 2000000 }, [PSCustomObject]@{ Seconds = 2.0; Bytes = 4000000 })
        $merged = @(Merge-WinForgeFlowSamples -Flows @($flowA, $flowB))
        $merged[-1].Bytes | Should -Be 7000000
        $merged[1].Bytes | Should -Be 3000000
    }
    It 'discards the first second of warmup' {
        $samples = @(
            [PSCustomObject]@{ Seconds = 1.0; Bytes = 1000000 },
            [PSCustomObject]@{ Seconds = 3.0; Bytes = 26000000 }
        )
        Get-WinForgeParallelMbps -Samples $samples | Should -Be 100
    }
    It 'falls back to the whole measurement when the stable window is too short' {
        $samples = @([PSCustomObject]@{ Seconds = 0.5; Bytes = 6250000 })
        Get-WinForgeParallelMbps -Samples $samples | Should -Be 100
    }
    It 'reports a partial measurement when a flow failed' {
        $outcome = Get-WinForgeParallelOutcome -FlowBytes @(1000000, 2000000, 0) -FailedStreams 1
        $outcome.Bytes | Should -Be 3000000
        $outcome.Partial | Should -BeTrue
        (Get-WinForgeParallelOutcome -FlowBytes @(1000000) -FailedStreams 0).Partial | Should -BeFalse
    }
}

Describe 'Faulted task result (lote 26)' {
    It 'throws the real error instead of returning null' {
        $task = [System.Threading.Tasks.Task]::FromException([System.Exception]::new('falha simulada'))
        { Get-WinForgeTaskResult -Task $task } | Should -Throw '*falha simulada*'
    }
}
