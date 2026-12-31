# SPDX-License-Identifier: GPL-3.0-only
# Copyright (C) 2026 Guilherme Henn
# Pester 5 tests for lote 28 (exe unico, assinatura do exe). Run on Linux: nada compila nem assina de verdade.

BeforeAll {
    $root = Split-Path -Parent $PSScriptRoot
    . (Join-Path $root "tools/New-TechInfoCareExe.ps1")
    $script:Hash = "a" * 64
}

Describe "Instalador .exe unico (lote 28)" {
    It "stub grava hash e versao e confere antes de extrair" {
        $source = Get-TechInfoCareExeStubSource -ZipSha256 $script:Hash.ToUpperInvariant() -Version "4.0.0"
        $source | Should -Match ([regex]::Escape($script:Hash))
        $source | Should -Match 'Version = "4\.0\.0"'
        $source | Should -Match "GetManifestResourceStream"
        $source.IndexOf("ComputeHash") | Should -BeLessThan $source.IndexOf("ExtractToFile")
    }

    It "stub recusa caminho fora da pasta temporaria e apaga no fim" {
        $source = Get-TechInfoCareExeStubSource -ZipSha256 $script:Hash -Version "4.0.0"
        $source | Should -Match "StartsWith\(rootFull"
        $source | Should -Match "Directory\.Delete\(tempRoot, true\)"
        $source | Should -Match "TechInfoCare-Setup\.cmd"
        $source | Should -Not -Match "https?://"
    }

    It "hash ou versao invalidos nao geram stub" {
        { Get-TechInfoCareExeStubSource -ZipSha256 "abc" -Version "4.0.0" } | Should -Throw
        { Get-TechInfoCareExeStubSource -ZipSha256 $script:Hash -Version "4.0" } | Should -Throw
    }

    It "csc inexistente falha com mensagem clara, sem baixar nada" {
        { Find-TechInfoCareCsc -CscPath (Join-Path ([System.IO.Path]::GetTempPath()) "csc-que-nao-existe.exe") } | Should -Throw "*csc.exe*"
    }

    It "assinatura cobre o .exe pelo parametro ExePath" {
        $sign = [System.IO.File]::ReadAllText((Join-Path (Split-Path -Parent $PSScriptRoot) "tools/Sign-TechInfoCare.ps1"))
        $sign | Should -Match '\[string\]\$ExePath'
        $sign | Should -Match 'GetExtension\(\$exeFull\) -ine "\.exe"'
        $sign | Should -Match '\$files \+= Get-Item -LiteralPath \$exeFull'
    }
}
