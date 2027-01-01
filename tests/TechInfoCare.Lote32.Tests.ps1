# SPDX-License-Identifier: GPL-3.0-only
# Copyright (C) 2026 Guilherme Henn
# Pester 5 tests for lote 32 (raiz propria nao confiavel). Run on Linux: nada assina de verdade.

BeforeAll {
    $root = Split-Path -Parent $PSScriptRoot
    $path = Join-Path $root "tools/Sign-TechInfoCare.ps1"
    $tokens = $null; $errors = $null
    $ast = [System.Management.Automation.Language.Parser]::ParseFile($path, [ref]$tokens, [ref]$errors)
    $fn = $ast.Find({ param($n) $n -is [System.Management.Automation.Language.FunctionDefinitionAst] -and $n.Name -eq "Test-TechInfoCareSignatureCheck" }, $true)
    . ([scriptblock]::Create($fn.Extent.Text))
    $script:Thumb = "B5E2737BD535B430793E9AF22CEC452111616601"
    function New-Check($status, $thumb, $timestamp) {
        [PSCustomObject]@{
            Status = $status
            StatusMessage = "mensagem $status"
            SignerCertificate = if ($thumb) { [PSCustomObject]@{ Thumbprint = $thumb } } else { $null }
            TimeStamperCertificate = if ($timestamp) { [PSCustomObject]@{ Subject = "CN=carimbo" } } else { $null }
        }
    }
}

Describe "Conferencia de assinatura com raiz propria (lote 32)" {
    It "Valid com assinante esperado e carimbo passa" {
        $v = Test-TechInfoCareSignatureCheck -Check (New-Check "Valid" $script:Thumb $true) -ExpectedThumbprint $script:Thumb
        $v.Accepted | Should -BeTrue
        $v.RootUntrusted | Should -BeFalse
    }
    It "UnknownError e UntrustedRoot com assinante esperado e carimbo passam avisando a raiz" {
        foreach ($status in @("UnknownError", "UntrustedRoot")) {
            $v = Test-TechInfoCareSignatureCheck -Check (New-Check $status $script:Thumb.ToLowerInvariant() $true) -ExpectedThumbprint $script:Thumb
            $v.Accepted | Should -BeTrue
            $v.RootUntrusted | Should -BeTrue
            $v.Reason | Should -Match "raiz própria"
        }
    }
    It "outro assinante barra mesmo com Valid ou raiz nao confiavel" {
        foreach ($status in @("Valid", "UnknownError", "UntrustedRoot")) {
            $v = Test-TechInfoCareSignatureCheck -Check (New-Check $status ("A" * 40) $true) -ExpectedThumbprint $script:Thumb
            $v.Accepted | Should -BeFalse
        }
    }
    It "sem carimbo barra mesmo com assinante esperado" {
        foreach ($status in @("Valid", "UnknownError")) {
            $v = Test-TechInfoCareSignatureCheck -Check (New-Check $status $script:Thumb $false) -ExpectedThumbprint $script:Thumb
            $v.Accepted | Should -BeFalse
            $v.Reason | Should -Match "carimbo"
        }
    }
    It "outros status barram" {
        foreach ($status in @("HashMismatch", "NotSigned", "NotTrusted", "Incompatible")) {
            $v = Test-TechInfoCareSignatureCheck -Check (New-Check $status $script:Thumb $true) -ExpectedThumbprint $script:Thumb
            $v.Accepted | Should -BeFalse
        }
    }
    It "sem assinante barra" {
        $v = Test-TechInfoCareSignatureCheck -Check (New-Check "UnknownError" $null $true) -ExpectedThumbprint $script:Thumb
        $v.Accepted | Should -BeFalse
    }
}

Describe "Empacotamento fora de repositorio git (lote 32)" {
    It "git sem .git nao vira erro fatal no PowerShell 5.1" {
        $pkg = [System.IO.File]::ReadAllText((Join-Path (Split-Path -Parent $PSScriptRoot) "tools/New-TechInfoCarePackage.ps1"))
        $pkg | Should -Match '\$ErrorActionPreference = "Continue"'
        $pkg | Should -Match 'finally \{ \$ErrorActionPreference = \$previousPreference \}'
    }
}
