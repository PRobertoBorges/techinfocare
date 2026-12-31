# SPDX-License-Identifier: GPL-3.0-only
# Copyright (C) 2026 Guilherme Henn
# Pester 5 tests for disk speed (TechInfoCare 4, lote 22). Pure math/verdict with fictional
# numbers plus one small real run in a temp folder proving write/read/delete.

BeforeAll {
    $root = Split-Path -Parent $PSScriptRoot
    $script:Root = $root
    $env:TECHINFOCARE_LANG = 'pt'
    foreach ($name in @('Core', 'Console', 'Diagnostics', 'Navigation')) {
        Import-Module -Name (Join-Path $root "modules/$name.psm1") -Force -DisableNameChecking -Global
    }
}

Describe 'Disk speed math and verdict' {
    It 'converts bytes and seconds to MB/s' {
        Get-WinForgeDiskSpeedMBps -Bytes 104857600 -Seconds 0.5 | Should -Be 200
        Get-WinForgeDiskSpeedMBps -Bytes 1048576 -Seconds 0 | Should -Be 0
    }
    It 'judges by wide bands per type' {
        (Get-WinForgeDiskSpeedVerdict -Type 'NVMe' -SeqReadMBps 3000).Level | Should -Be 'Ok'
        (Get-WinForgeDiskSpeedVerdict -Type 'NVMe' -SeqReadMBps 900).Level | Should -Be 'Warn'
        (Get-WinForgeDiskSpeedVerdict -Type 'NVMe' -SeqReadMBps 200).Level | Should -Be 'Bad'
        (Get-WinForgeDiskSpeedVerdict -Type 'SSD' -SeqReadMBps 500).Level | Should -Be 'Ok'
        (Get-WinForgeDiskSpeedVerdict -Type 'HDD' -SeqReadMBps 130).Level | Should -Be 'Ok'
        (Get-WinForgeDiskSpeedVerdict -Type 'HDD' -SeqReadMBps 30).Level | Should -Be 'Bad'
    }
    It 'is classified Mutation so Servidor refuses it' {
        Get-WinForgeNavAccess -Id 'diagnostics.disk-speed' | Should -Be 'Mutation'
        Get-WinForgeCommandAccess -Command 'Measure-WinForgeDiskSpeed' | Should -Be 'Mutation'
    }
}

Describe 'Disk speed real small run' {
    It 'writes, reads, measures random 4K and deletes the temp file' {
        $folder = Join-Path ([System.IO.Path]::GetTempPath()) "TechInfoCare-diskspeed-tests-$PID"
        try {
            $result = Invoke-WinForgeDiskSpeedTest -Folder $folder -SizeBytes 8388608 -RandomOps 50 -Quiet
            $result.SeqWriteMBps | Should -BeGreaterThan 0
            $result.SeqReadMBps | Should -BeGreaterThan 0
            $result.RandReadIops | Should -BeGreaterThan 0
            $result.RandWriteIops | Should -BeGreaterThan 0
            @(Get-ChildItem -LiteralPath $folder -Force).Count | Should -Be 0
        }
        finally {
            Remove-Item -LiteralPath $folder -Recurse -Force -ErrorAction SilentlyContinue
        }
    }
}
