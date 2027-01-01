# SPDX-License-Identifier: GPL-3.0-only
# Copyright (C) 2026 Guilherme Henn

#requires -Version 5.1

<#
.SYNOPSIS
    Monta o pacote de distribuição do TechInfoCare: ZIP reproduzível, MANIFEST.sha256 e SHA256SUMS.

.DESCRIPTION
    - Leva só os arquivos que o TechInfoCare instala, troca e desinstala (Get-WinForgePackageFiles, do Install.psm1):
      os da raiz (TechInfoCare*.cmd, TechInfoCare.*.ps1, README*.md, CHANGELOG.md, LICENSE e, numa cópia assinada, o
      TechInfoCare.cer público) e as pastas modules, gui, lang, assets e brand, dentro de uma pasta TechInfoCare.
      Ficam de fora .git, tools, tests e docs: o ZIP é do produto. O fonte completo sob GPL acompanha o produto nos
      próprios scripts (eles são o fonte) com a LICENSE, e o repositório inteiro fica acessível pelo endereço dos
      READMEs.
    - MANIFEST.sha256 (dentro do ZIP): o SHA-256 de cada arquivo do produto como ele está no ZIP (com o CHANGELOG
      curto). É ele que a instalação confere inteiro antes de copiar e que a abertura confere nos arquivos críticos.
      Ele é gerado aqui, depois da assinatura dos scripts, para cobrir os scripts já assinados.
    - SHA256SUMS.txt (dentro do ZIP): o SHA-256 de todos os arquivos do ZIP, incluindo o do MANIFEST.sha256, para
      conferência externa do manifesto sem abrir o produto.
    - Ao lado do ZIP, na mesma pasta: uma cópia do MANIFEST.sha256 e um SHA256SUMS.txt externo com o hash do ZIP e o
      do manifesto. É esse hash do ZIP que vai publicado junto do download.
    - Reproduzível: entradas em ordem fixa e data fixa (-EntryTimestamp), sem depender da data dos arquivos no disco.
      Mesmos arquivos de entrada, mesmo ZIP, mesmo SHA-256.
    - Com o git, só vai o que está nele: um arquivo que não é do repositório numa dessas pastas (um .bak, a sobra de
      um teste) para a montagem. As exceções são os gerados TechInfoCare.cer (o certificado público exportado pela
      assinatura) e MANIFEST.sha256/SHA256SUMS.txt antigos, que são refeitos aqui. Um ZIP que não terminou sai.
    - Nome padrão do pacote: dist\TechInfoCare-4.0.0.zip.

    Para uma versão assinada, rode antes o tools\Sign-TechInfoCare.ps1 no PC do certificado: as assinaturas ficam
    dentro dos scripts, e este empacotamento gera o manifesto sobre eles já assinados. Passo a passo em
    docs\confianca-e-assinatura.md.

.PARAMETER Destination
    O ZIP a gravar. Padrão: dist\TechInfoCare-<versão>.zip, na pasta do repositório (fora do git, pelo .gitignore).

.PARAMETER EntryTimestamp
    A data gravada em cada entrada do ZIP, para o pacote ser reproduzível. Padrão fixo; não use a data de hoje.

.EXAMPLE
    .\tools\New-TechInfoCarePackage.ps1
#>
[CmdletBinding()]
param (
    [string]$Destination,

    [string]$EntryTimestamp = "2026-12-30T00:00:00Z"
)

$ErrorActionPreference = "Stop"
Set-StrictMode -Version Latest

$root = Split-Path -Parent $PSScriptRoot

# O que é do TechInfoCare numa pasta vem do mesmo lugar que o instalador usa: o zip leva exatamente o que ele troca.
Import-Module (Join-Path $root "modules/Core.psm1") -Force -DisableNameChecking -WarningAction SilentlyContinue
Import-Module (Join-Path $root "modules/Install.psm1") -Force -DisableNameChecking -WarningAction SilentlyContinue

$build = Get-WinForgeBuild
if ([string]::IsNullOrWhiteSpace($Destination)) { $Destination = Join-Path (Join-Path $root "dist") "TechInfoCare-$build.zip" }
$Destination = [System.IO.Path]::GetFullPath($Destination)
$entryTime = [System.DateTimeOffset]::Parse($EntryTimestamp, [System.Globalization.CultureInfo]::InvariantCulture)

# Arquivos que o Windows cria sozinho numa pasta (miniaturas, aparência da pasta) e os de conferência de uma
# montagem antiga, refeitos abaixo com o conteúdo do zip.
$skip = @("Thumbs.db", "desktop.ini", "SHA256SUMS.txt", "MANIFEST.sha256")
$files = @(Get-WinForgePackageFiles -Root $root | Where-Object { $skip -notcontains [System.IO.Path]::GetFileName($_) } | Sort-Object)

if ($files.Count -eq 0 -or $files -notcontains "CHANGELOG.md") { throw "A pasta $root não tem os arquivos do TechInfoCare." }

# Só o que está no git vai no zip, fora o certificado público gerado pela assinatura. Sem o git (o código baixado
# como zip, sem a pasta .git), não há com o que conferir.
$git = Get-Command -Name git -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
$tracked = @()

if ($null -ne $git) {
    # Fora de repositório o git escreve no stderr e, com ErrorActionPreference Stop, o PowerShell 5.1
    # transforma isso em erro fatal. Sem .git é caso normal (fonte baixada como zip): só avisar depois.
    $previousPreference = $ErrorActionPreference
    $ErrorActionPreference = "Continue"
    try {
        $inside = (& $git.Source -C $root rev-parse --is-inside-work-tree 2>$null)
        if ($LASTEXITCODE -eq 0 -and [string]$inside -eq "true") { $tracked = @(& $git.Source -C $root -c core.quotepath=off ls-files 2>$null) }
    }
    finally { $ErrorActionPreference = $previousPreference }
}

if ($tracked.Count -gt 0) {
    $outside = @($files | Where-Object { $_ -ne "TechInfoCare.cer" -and $tracked -notcontains $_.Replace('\', '/') })
    if ($outside.Count -gt 0) { throw "Arquivos que não estão no git, nas pastas do pacote (apague-os ou ponha no git antes de montar): $($outside -join ', ')" }
}
else {
    Write-Warning "Sem o git, os arquivos do pacote não foram conferidos contra o repositório."
}

function Get-WinForgePackageChangelog {
    # O CHANGELOG do zip: até a quinta versão ("## 6.0 — ..."), e depois o link para as anteriores. Com cinco ou menos,
    # inteiro.
    param ([Parameter(Mandatory)][string]$Text)

    $heads = @([regex]::Matches($Text, '(?m)^## [0-9]'))

    if ($heads.Count -le 5) { return $Text }

    $footer = "As versões anteriores estão no histórico completo do CHANGELOG.md deste repositório.`r`n"

    return ($Text.Substring(0, $heads[5].Index).TrimEnd("`r", "`n") + "`r`n`r`n---`r`n`r`n" + $footer)
}

$utf8 = New-Object System.Text.UTF8Encoding $false
$sha = [System.Security.Cryptography.SHA256]::Create()
$folder = Split-Path -Parent $Destination

if (-not (Test-Path -LiteralPath $folder)) { [void](New-Item -ItemType Directory -Path $folder) }
if (Test-Path -LiteralPath $Destination) { Remove-Item -LiteralPath $Destination -Force }

# Os bytes de cada arquivo como vão no zip, e o hash deles: o manifesto e o SHA256SUMS nascem daqui, não do disco.
$contents = New-Object System.Collections.Generic.List[object]

foreach ($relative in $files) {
    $path = Join-Path $root $relative
    $bytes = [System.IO.File]::ReadAllBytes($path)
    # No zip e no manifesto, a barra é sempre "/": com "\", alguns programas de descompactar criariam nomes com a
    # barra no meio, e o manifesto confere igual em qualquer sistema.
    $name = $relative.Replace('\', '/')

    if ($name -eq "CHANGELOG.md") { $bytes = $utf8.GetBytes((Get-WinForgePackageChangelog -Text $utf8.GetString($bytes))) }

    $hash = ([System.BitConverter]::ToString($sha.ComputeHash($bytes)) -replace '-', '').ToLowerInvariant()
    $contents.Add([PSCustomObject]@{ Name = $name; Bytes = $bytes; Sha256 = $hash })
}

$manifestText = (($contents | ForEach-Object { "$($_.Sha256)  $($_.Name)" }) -join "`r`n") + "`r`n"
$manifestBytes = [System.Text.Encoding]::ASCII.GetBytes($manifestText)
$manifestHash = ([System.BitConverter]::ToString($sha.ComputeHash($manifestBytes)) -replace '-', '').ToLowerInvariant()

$sums = New-Object System.Collections.Generic.List[string]
foreach ($item in $contents) { $sums.Add("$($item.Sha256)  $($item.Name)") }
$sums.Add("$manifestHash  MANIFEST.sha256")
$sumsText = (($sums | Sort-Object { $_.Substring(66) }) -join "`r`n") + "`r`n"

Add-Type -AssemblyName System.IO.Compression
Add-Type -AssemblyName System.IO.Compression.FileSystem

$zip = [System.IO.Compression.ZipFile]::Open($Destination, [System.IO.Compression.ZipArchiveMode]::Create)
$built = $false

try {
    $entries = @($contents.ToArray()) + @(
        [PSCustomObject]@{ Name = "MANIFEST.sha256"; Bytes = $manifestBytes; Sha256 = $manifestHash },
        [PSCustomObject]@{ Name = "SHA256SUMS.txt"; Bytes = [System.Text.Encoding]::ASCII.GetBytes($sumsText); Sha256 = "" }
    ) | Sort-Object -Property Name

    foreach ($item in $entries) {
        $entry = $zip.CreateEntry("TechInfoCare/$($item.Name)", [System.IO.Compression.CompressionLevel]::Optimal)
        $entry.LastWriteTime = $entryTime
        $stream = $entry.Open()
        try { $stream.Write($item.Bytes, 0, $item.Bytes.Length) } finally { $stream.Dispose() }
    }

    $built = $true
}
finally {
    $zip.Dispose()
    $sha.Dispose()

    # Um zip pela metade não pode ficar no lugar do publicado.
    if (-not $built) { Remove-Item -LiteralPath $Destination -Force -ErrorAction SilentlyContinue }
}

$hash = (Get-FileHash -LiteralPath $Destination -Algorithm SHA256).Hash.ToLowerInvariant()
$fileCount = $contents.Count + 2

# Ao lado do zip: o manifesto e o SHA256SUMS externo (hash do zip e do manifesto), para publicar e conferir sem
# abrir o pacote.
$manifestPath = Join-Path $folder "MANIFEST.sha256"
$sumsPath = Join-Path $folder "SHA256SUMS.txt"
[System.IO.File]::WriteAllBytes($manifestPath, $manifestBytes)
$externalSums = "$hash  $(Split-Path -Leaf $Destination)`r`n$manifestHash  MANIFEST.sha256`r`n"
[System.IO.File]::WriteAllText($sumsPath, $externalSums, [System.Text.Encoding]::ASCII)

Write-Host ("TechInfoCare {0}: {1} arquivos em {2}" -f $build, $fileCount, $Destination) -ForegroundColor Green
Write-Host ("SHA-256 do zip: {0}" -f $hash) -ForegroundColor Cyan
Write-Host ("SHA-256 do MANIFEST.sha256: {0}" -f $manifestHash) -ForegroundColor Cyan
Write-Host ("Conferência externa ao lado do zip: {0} e {1}" -f $sumsPath, $manifestPath) -ForegroundColor Cyan

[PSCustomObject]@{ Path = $Destination; Files = $fileCount; Sha256 = $hash; Build = $build; ManifestPath = $manifestPath; ManifestSha256 = $manifestHash; SumsPath = $sumsPath }
