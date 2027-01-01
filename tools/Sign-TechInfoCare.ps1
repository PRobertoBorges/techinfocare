# SPDX-License-Identifier: GPL-3.0-only
# Copyright (C) 2026 Guilherme Henn

#requires -Version 5.1

<#
.SYNOPSIS
    Assina digitalmente (Authenticode) os scripts do TechInfoCare com o certificado de assinatura de código do PC.

.DESCRIPTION
    Para rodar no PC onde está o certificado (a chave privada fica só lá). Sem parâmetro, lista os certificados de
    assinatura de código da conta (Cert:\CurrentUser\My), pede a escolha pelo número e a confirmação antes de assinar.
    Com -CertificateThumbprint, usa direto o certificado desse thumbprint (ainda confirma, salvo -Yes).

    - Assina só os scripts do produto: TechInfoCare.*.ps1 da raiz, modules\*.psm1/*.psd1 e gui\*.ps1. É o conjunto que
      o -ExecutionPolicy AllSigned confere na abertura. Ferramentas, testes e documentos ficam de fora.
    - SHA-256 e carimbo de tempo de servidor público gratuito (padrão: http://timestamp.digicert.com; alternativa
      pública: http://timestamp.sectigo.com). O carimbo faz a assinatura continuar válida depois de o certificado
      vencer. Sem carimbo, o script avisa e falha: assinatura sem carimbo não serve para distribuir.
    - Depois de assinar, confere cada arquivo com Get-AuthenticodeSignature: passa com Status Valid, ou com
      UnknownError/UntrustedRoot quando o assinante é exatamente o certificado usado e há carimbo — é o caso da
      raiz própria (autoassinada) ainda não instalada como confiável nesta máquina: a assinatura é
      criptograficamente válida, mas confiar nela é decisão de quem instala, e o .cer acompanha a release para
      isso. Qualquer outro status, outro assinante ou falta de carimbo lista os arquivos e encerra com erro.
    - Exporta só o certificado público (.cer) para TechInfoCare.cer na raiz, para instalar como confiável nas outras
      máquinas e para ir no pacote. Nunca exporta, copia ou mostra a chave privada, e nenhuma senha entra neste
      script: se o certificado pedir PIN ou senha, quem pede é o Windows, na tela dele.
    - O MANIFEST.sha256 não é assinado aqui (ele não é script): ele é gerado depois, no empacotamento
      (tools\New-TechInfoCarePackage.ps1), sobre os scripts já assinados, e o hash dele vai no SHA256SUMS.txt.

    O que a assinatura resolve e o que não resolve (SmartScreen, reputação, GPO) está em docs\confianca-e-assinatura.md,
    com o passo a passo completo. Assinar de novo por cima de uma assinatura anterior troca a assinatura.

.PARAMETER Root
    A pasta do TechInfoCare a assinar. Padrão: a pasta do repositório (a de cima de tools).

.PARAMETER CertificateThumbprint
    O thumbprint do certificado de assinatura de código, sem espaços. Sem ele, o script lista e pergunta.

.PARAMETER TimestampServer
    O servidor público de carimbo de tempo. Padrão: http://timestamp.digicert.com

.PARAMETER ExePath
    O instalador .exe único (tools\New-TechInfoCareExe.ps1) para assinar junto, com a mesma conferência.
    Sem ele, assina só os scripts. Com ele e sem scripts na pasta, assina só o .exe.

.PARAMETER Yes
    Não pede a confirmação final. Use só depois de conferir o certificado mostrado numa rodada anterior.

.EXAMPLE
    .\tools\Sign-TechInfoCare.ps1

.EXAMPLE
    .\tools\Sign-TechInfoCare.ps1 -WhatIf
#>
[CmdletBinding(SupportsShouldProcess)]
param (
    [string]$Root = "",

    [string]$CertificateThumbprint = "",

    [string]$TimestampServer = "http://timestamp.digicert.com",

    [string]$ExePath = "",

    [switch]$Yes
)


function Test-TechInfoCareSignatureCheck {
    param(
        [Parameter(Mandatory)]$Check,
        [Parameter(Mandatory)][string]$ExpectedThumbprint
    )
    $status = [string]$Check.Status
    $signer = ""
    if ($null -ne $Check.SignerCertificate) { $signer = ([string]$Check.SignerCertificate.Thumbprint -replace '\s', '').ToUpperInvariant() }
    $expected = ($ExpectedThumbprint -replace '\s', '').ToUpperInvariant()
    $hasTimestamp = $null -ne $Check.TimeStamperCertificate
    if ($signer -ne $expected) {
        return [PSCustomObject]@{ Accepted = $false; RootUntrusted = $false; Reason = "assinante diferente do certificado usado ($signer)" }
    }
    if (-not $hasTimestamp) {
        return [PSCustomObject]@{ Accepted = $false; RootUntrusted = $false; Reason = "assinado sem carimbo de tempo" }
    }
    if ($status -eq "Valid") {
        return [PSCustomObject]@{ Accepted = $true; RootUntrusted = $false; Reason = "Valid com carimbo" }
    }
    if ($status -in @("UnknownError", "UntrustedRoot")) {
        return [PSCustomObject]@{ Accepted = $true; RootUntrusted = $true; Reason = "${status}: raiz própria ainda não confiável nesta máquina; assinatura válida do certificado esperado, com carimbo" }
    }
    return [PSCustomObject]@{ Accepted = $false; RootUntrusted = $false; Reason = "${status}: $($Check.StatusMessage)" }
}

$ErrorActionPreference = "Stop"
Set-StrictMode -Version Latest

if ([string]::IsNullOrWhiteSpace($Root)) { $Root = Split-Path -Parent $PSScriptRoot }
$Root = [System.IO.Path]::GetFullPath($Root)

if (-not (Test-Path -LiteralPath (Join-Path $Root "TechInfoCare.Gui.ps1") -PathType Leaf)) {
    throw "A pasta $Root não parece ser a do TechInfoCare (falta o TechInfoCare.Gui.ps1)."
}

# Os certificados de assinatura de código da conta. A chave privada não sai daqui: o objeto do certificado é usado
# pelo Windows para assinar, e só a parte pública é exportada no fim.
$certificates = @(Get-ChildItem -Path Cert:\CurrentUser\My -CodeSigningCert -ErrorAction Stop |
    Where-Object { $_.HasPrivateKey } |
    Sort-Object -Property NotAfter -Descending)

if ($certificates.Count -eq 0) {
    throw "Nenhum certificado de assinatura de código com chave privada em Cert:\CurrentUser\My. Rode este script no PC e na conta onde o certificado está instalado."
}

$certificate = $null

if (-not [string]::IsNullOrWhiteSpace($CertificateThumbprint)) {
    $wanted = ($CertificateThumbprint -replace '\s', '').ToUpperInvariant()
    $certificate = @($certificates | Where-Object { $_.Thumbprint.ToUpperInvariant() -eq $wanted }) | Select-Object -First 1
    if ($null -eq $certificate) { throw "Não achei certificado de assinatura de código com o thumbprint $wanted em Cert:\CurrentUser\My." }
}
elseif ($certificates.Count -eq 1) {
    $certificate = $certificates[0]
}
else {
    Write-Host "Certificados de assinatura de código nesta conta:"
    for ($i = 0; $i -lt $certificates.Count; $i++) {
        $item = $certificates[$i]
        Write-Host ("  {0}. {1}" -f ($i + 1), $item.Subject)
        Write-Host ("     Thumbprint: {0}  Vence em: {1}" -f $item.Thumbprint, $item.NotAfter.ToString("dd/MM/yyyy"))
    }

    $choice = Read-Host "Digite o número do certificado"
    $index = 0
    if (-not [int]::TryParse($choice, [ref]$index) -or $index -lt 1 -or $index -gt $certificates.Count) {
        throw "Escolha inválida: '$choice'. Nada foi assinado."
    }
    $certificate = $certificates[$index - 1]
}

if ($certificate.NotAfter -lt (Get-Date)) {
    throw "O certificado $($certificate.Subject) venceu em $($certificate.NotAfter.ToString('dd/MM/yyyy')). Nada foi assinado."
}

# Só os scripts do produto, na ordem da pasta: raiz, módulos e janela.
$files = @()
$files += @(Get-ChildItem -LiteralPath $Root -Filter "TechInfoCare.*.ps1" -File | Sort-Object Name)
$files += @(Get-ChildItem -LiteralPath (Join-Path $Root "modules") -File | Where-Object { $_.Extension -in @(".psm1", ".psd1") } | Sort-Object Name)
$files += @(Get-ChildItem -LiteralPath (Join-Path $Root "gui") -Filter "*.ps1" -File | Sort-Object Name)

$exeFull = ""
if (-not [string]::IsNullOrWhiteSpace($ExePath)) {
    $exeFull = [System.IO.Path]::GetFullPath($ExePath)
    if (-not (Test-Path -LiteralPath $exeFull -PathType Leaf)) { throw "Instalador .exe não encontrado: $exeFull" }
    if ([System.IO.Path]::GetExtension($exeFull) -ine ".exe") { throw "ExePath precisa ser um arquivo .exe: $exeFull" }
    $files += Get-Item -LiteralPath $exeFull
}

if ($files.Count -eq 0) { throw "Nenhum script do produto encontrado em $Root." }

Write-Host ""
Write-Host "Certificado: $($certificate.Subject)"
Write-Host "Thumbprint : $($certificate.Thumbprint)"
Write-Host "Vence em   : $($certificate.NotAfter.ToString('dd/MM/yyyy'))"
Write-Host "Pasta      : $Root"
Write-Host "Arquivos   : $($files.Count) (scripts da raiz, modules e gui$(if ($exeFull) { ' + instalador .exe' }))"
Write-Host "Carimbo    : $TimestampServer"
Write-Host ""

if (-not $Yes -and -not $WhatIfPreference) {
    $answer = Read-Host "Assinar estes $($files.Count) arquivos com este certificado? Digite S para assinar"
    if ($answer.Trim().ToUpperInvariant() -ne "S") { throw "Cancelado. Nada foi assinado." }
}

$failures = New-Object System.Collections.Generic.List[string]
$script:rootUntrustedCount = 0

foreach ($file in $files) {
    $relative = if ($file.FullName.StartsWith($Root + [System.IO.Path]::DirectorySeparatorChar)) { $file.FullName.Substring($Root.Length + 1) } else { $file.FullName }

    if (-not $PSCmdlet.ShouldProcess($relative, "Assinar (Authenticode SHA-256 com carimbo de tempo)")) { continue }

    try {
        $result = Set-AuthenticodeSignature -FilePath $file.FullName -Certificate $certificate -TimestampServer $TimestampServer -HashAlgorithm SHA256 -ErrorAction Stop
    }
    catch {
        $failures.Add("$relative (erro ao assinar: $($_.Exception.Message))")
        Write-Host "[FALHA] $relative" -ForegroundColor Red
        continue
    }

    # Conferência pós-assinatura, lendo de volta. Raiz própria não confiável aqui (UnknownError/UntrustedRoot)
    # passa só com o assinante exato e carimbo; confiança continua sendo decisão de quem instala, via .cer.
    $check = Get-AuthenticodeSignature -LiteralPath $file.FullName
    $verdict = Test-TechInfoCareSignatureCheck -Check $check -ExpectedThumbprint $certificate.Thumbprint
    if ($verdict.Accepted -and $verdict.RootUntrusted) {
        $script:rootUntrustedCount++
        Write-Host "[OK] $relative (raiz própria ainda não confiável nesta máquina)" -ForegroundColor Yellow
    }
    elseif ($verdict.Accepted) {
        Write-Host "[OK] $relative" -ForegroundColor Green
    }
    else {
        $failures.Add("$relative ($($verdict.Reason))")
        Write-Host "[FALHA] $relative ($($verdict.Reason))" -ForegroundColor Red
    }
}

if ($WhatIfPreference) {
    Write-Host "WhatIf: nada foi assinado nem exportado." -ForegroundColor Cyan
    return
}

if ($failures.Count -gt 0) {
    Write-Host ""
    Write-Host "A assinatura NÃO terminou bem em $($failures.Count) arquivo(s):" -ForegroundColor Red
    foreach ($failure in $failures) { Write-Host "  - $failure" -ForegroundColor Red }
    throw "Assinatura incompleta. Não monte o pacote desta pasta até todos os scripts conferirem com o certificado esperado e carimbo."
}

# Só a parte pública: o .cer vai no pacote e é o que se instala como confiável nas outras máquinas.
$cerPath = Join-Path $Root "TechInfoCare.cer"
[void](Export-Certificate -Cert $certificate -FilePath $cerPath -Type CERT -Force -ErrorAction Stop)

Write-Host ""
Write-Host "Assinados e conferidos: $($files.Count) arquivos." -ForegroundColor Green
Write-Host "Certificado público exportado: $cerPath (só a parte pública; a chave privada não sai deste PC)."
if ($script:rootUntrustedCount -gt 0) {
    Write-Host "Aviso honesto: $($script:rootUntrustedCount) arquivo(s) assinados com raiz própria ainda não confiável nesta máquina. A assinatura é válida e tem carimbo, mas confiar nela é decisão de quem instala: o TechInfoCare.cer acompanha a release para instalar como confiável." -ForegroundColor Yellow
}
Write-Host "Agora monte o pacote: .\tools\New-TechInfoCarePackage.ps1 (ele gera o MANIFEST.sha256 sobre os scripts assinados e o SHA256SUMS.txt)." -ForegroundColor Cyan

[PSCustomObject]@{ Root = $Root; Files = $files.Count; ExePath = $exeFull; Thumbprint = $certificate.Thumbprint; Subject = $certificate.Subject; CerPath = $cerPath }
