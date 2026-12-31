# SPDX-License-Identifier: GPL-3.0-only
# Copyright (C) 2026 Guilherme Henn

#requires -Version 5.1

<#
.SYNOPSIS
    Monta o instalador .exe único do TechInfoCare a partir do ZIP do pacote.

.DESCRIPTION
    Para rodar no Windows (BRGS), sem baixar nada e sem ferramenta paga: compila um stub C# pequeno com o
    csc.exe do .NET Framework que já vem no Windows, embutindo o ZIP do pacote como recurso.

    O .exe gerado, ao abrir:
    - confere o SHA-256 do ZIP embutido contra o hash gravado na compilação (divergiu, para e avisa);
    - extrai para uma pasta temporária própria (%TEMP%\TechInfoCare-Setup-<aleatório>), recusando qualquer
      entrada do ZIP que tente sair dessa pasta;
    - chama o TechInfoCare-Setup.cmd extraído, repassando os argumentos, e espera terminar;
    - apaga a pasta temporária no fim e devolve o código de saída do instalador.
    Nada é baixado da internet. A elevação para Administrador continua sendo pedida pelo próprio Setup.

    Ordem da release: assinar scripts (Sign-TechInfoCare.ps1) -> montar ZIP (New-TechInfoCarePackage.ps1) ->
    montar este .exe -> assinar o .exe (Sign-TechInfoCare.ps1 -ExePath).

.PARAMETER ZipPath
    O ZIP do pacote (TechInfoCare-<versão>.zip). Padrão: o mais novo em dist\.

.PARAMETER Destination
    O .exe a gravar. Padrão: dist\TechInfoCare-<versão>-Setup.exe, ao lado do ZIP.

.PARAMETER CscPath
    O csc.exe a usar. Padrão: procura no .NET Framework 64 e 32 bits do Windows.

.EXAMPLE
    .\tools\New-TechInfoCareExe.ps1 -ZipPath .\dist\TechInfoCare-4.0.0.zip
#>
[CmdletBinding()]
param (
    [string]$ZipPath = "",
    [string]$Destination = "",
    [string]$CscPath = ""
)

$ErrorActionPreference = "Stop"
Set-StrictMode -Version Latest

function Get-TechInfoCareExeStubSource {
    # O fonte do stub, com o hash do ZIP e a versão gravados. Função pura: os testes conferem sem compilar.
    param (
        [Parameter(Mandatory)][string]$ZipSha256,
        [Parameter(Mandatory)][string]$Version
    )

    if ($ZipSha256 -notmatch '^[0-9a-fA-F]{64}$') { throw "SHA-256 inválido: $ZipSha256" }
    if ($Version -notmatch '^[0-9]+\.[0-9]+\.[0-9]+$') { throw "Versão inválida: $Version" }

    $source = @'
using System;
using System.Diagnostics;
using System.IO;
using System.IO.Compression;
using System.Reflection;
using System.Security.Cryptography;
using System.Text;

// TechInfoCare, da 2HBorges - instalador de arquivo único.
// Embute o ZIP do pacote, confere o hash, extrai para pasta temporária própria,
// chama o TechInfoCare-Setup.cmd e apaga o temporário no fim. Nada baixa da internet.
internal static class Program
{
    private const string ExpectedZipSha256 = "__ZIP_SHA256__";
    private const string Version = "__VERSION__";

    private static int Main(string[] args)
    {
        Console.OutputEncoding = Encoding.UTF8;
        Console.Title = "Instalar o TechInfoCare " + Version;
        string tempRoot = Path.Combine(Path.GetTempPath(), "TechInfoCare-Setup-" + Guid.NewGuid().ToString("N"));
        try
        {
            byte[] zipBytes;
            using (Stream resource = Assembly.GetExecutingAssembly().GetManifestResourceStream("TechInfoCare.zip"))
            {
                if (resource == null) { return Fail("O pacote embutido não foi encontrado neste arquivo. Baixe o instalador de novo da página oficial."); }
                using (MemoryStream memory = new MemoryStream())
                {
                    resource.CopyTo(memory);
                    zipBytes = memory.ToArray();
                }
            }

            string actual;
            using (SHA256 sha = SHA256.Create())
            {
                actual = BitConverter.ToString(sha.ComputeHash(zipBytes)).Replace("-", "").ToLowerInvariant();
            }
            if (!string.Equals(actual, ExpectedZipSha256, StringComparison.OrdinalIgnoreCase))
            {
                return Fail("O pacote embutido não confere com o hash esperado. O arquivo pode estar corrompido ou alterado; baixe de novo da página oficial. Nada foi instalado.");
            }

            Directory.CreateDirectory(tempRoot);
            string rootFull = Path.GetFullPath(tempRoot) + Path.DirectorySeparatorChar;
            using (MemoryStream memory = new MemoryStream(zipBytes))
            using (ZipArchive archive = new ZipArchive(memory, ZipArchiveMode.Read))
            {
                foreach (ZipArchiveEntry entry in archive.Entries)
                {
                    string target = Path.GetFullPath(Path.Combine(tempRoot, entry.FullName.Replace('/', Path.DirectorySeparatorChar)));
                    if (!target.StartsWith(rootFull, StringComparison.OrdinalIgnoreCase))
                    {
                        return Fail("O pacote contém um caminho fora da pasta de instalação temporária. Nada foi instalado.");
                    }
                    if (string.IsNullOrEmpty(entry.Name)) { Directory.CreateDirectory(target); continue; }
                    Directory.CreateDirectory(Path.GetDirectoryName(target));
                    entry.ExtractToFile(target, true);
                }
            }

            string setupCmd = Path.Combine(tempRoot, "TechInfoCare", "TechInfoCare-Setup.cmd");
            if (!File.Exists(setupCmd)) { setupCmd = Path.Combine(tempRoot, "TechInfoCare-Setup.cmd"); }
            if (!File.Exists(setupCmd)) { return Fail("O instalador não foi encontrado dentro do pacote. Nada foi instalado."); }

            Console.WriteLine("TechInfoCare " + Version + ", da 2HBorges");
            Console.WriteLine("Abrindo o instalador...");
            ProcessStartInfo start = new ProcessStartInfo();
            start.FileName = Environment.GetEnvironmentVariable("ComSpec") ?? "cmd.exe";
            start.Arguments = "/c \"\"" + setupCmd + "\"" + JoinArguments(args) + "\"";
            start.UseShellExecute = false;
            using (Process process = Process.Start(start))
            {
                process.WaitForExit();
                return process.ExitCode;
            }
        }
        catch (Exception error)
        {
            return Fail("Não foi possível abrir o instalador: " + error.Message);
        }
        finally
        {
            for (int attempt = 0; attempt < 5; attempt++)
            {
                try
                {
                    if (Directory.Exists(tempRoot)) { Directory.Delete(tempRoot, true); }
                    break;
                }
                catch { System.Threading.Thread.Sleep(400); }
            }
        }
    }

    private static string JoinArguments(string[] args)
    {
        StringBuilder builder = new StringBuilder();
        foreach (string arg in args)
        {
            builder.Append(' ');
            if (arg.IndexOfAny(new char[] { ' ', '"' }) >= 0)
            {
                builder.Append('"').Append(arg.Replace("\"", "\\\"")).Append('"');
            }
            else { builder.Append(arg); }
        }
        return builder.ToString();
    }

    private static int Fail(string message)
    {
        Console.Error.WriteLine(message);
        Console.Error.WriteLine("Pressione Enter para fechar.");
        try { Console.ReadLine(); } catch { }
        return 1;
    }
}
'@

    return $source.Replace("__ZIP_SHA256__", $ZipSha256.ToLowerInvariant()).Replace("__VERSION__", $Version)
}

function Find-TechInfoCareCsc {
    # O csc.exe do .NET Framework que já vem no Windows. Sem baixar nada.
    param ([string]$CscPath = "")

    if (-not [string]::IsNullOrWhiteSpace($CscPath)) {
        if (-not (Test-Path -LiteralPath $CscPath -PathType Leaf)) { throw "csc.exe não encontrado em $CscPath." }
        return [System.IO.Path]::GetFullPath($CscPath)
    }

    $windows = $env:SystemRoot
    if ([string]::IsNullOrWhiteSpace($windows)) { $windows = "C:\Windows" }
    foreach ($candidate in @(
            (Join-Path $windows "Microsoft.NET\Framework64\v4.0.30319\csc.exe"),
            (Join-Path $windows "Microsoft.NET\Framework\v4.0.30319\csc.exe"))) {
        if (Test-Path -LiteralPath $candidate -PathType Leaf) { return $candidate }
    }

    throw "Não achei o csc.exe do .NET Framework neste Windows. O .exe é montado no Windows (BRGS), com o que já vem nele."
}

function New-TechInfoCareExe {
    param (
        [Parameter(Mandatory)][string]$ZipPath,
        [string]$Destination = "",
        [string]$CscPath = ""
    )

    $root = Split-Path -Parent $PSScriptRoot
    $zipFull = [System.IO.Path]::GetFullPath($ZipPath)
    if (-not (Test-Path -LiteralPath $zipFull -PathType Leaf)) { throw "ZIP não encontrado: $zipFull" }

    $version = ""
    if ([System.IO.Path]::GetFileName($zipFull) -match '^TechInfoCare-([0-9]+\.[0-9]+\.[0-9]+)') { $version = $Matches[1] }
    else {
        Import-Module (Join-Path $root "modules/Core.psm1") -Force -DisableNameChecking -WarningAction SilentlyContinue
        $version = Get-WinForgeBuild
    }

    if ([string]::IsNullOrWhiteSpace($Destination)) {
        $Destination = Join-Path (Split-Path -Parent $zipFull) "TechInfoCare-$version-Setup.exe"
    }
    $destinationFull = [System.IO.Path]::GetFullPath($Destination)
    $csc = Find-TechInfoCareCsc -CscPath $CscPath
    $zipHash = (Get-FileHash -LiteralPath $zipFull -Algorithm SHA256).Hash.ToLowerInvariant()

    $work = Join-Path ([System.IO.Path]::GetTempPath()) ("TechInfoCare-exe-" + [Guid]::NewGuid().ToString("N"))
    [void](New-Item -ItemType Directory -Path $work)
    try {
        $sourcePath = Join-Path $work "TechInfoCareSetup.cs"
        [System.IO.File]::WriteAllText($sourcePath, (Get-TechInfoCareExeStubSource -ZipSha256 $zipHash -Version $version), (New-Object System.Text.UTF8Encoding $true))

        $frameworkDir = Split-Path -Parent $csc
        $compression = Join-Path $frameworkDir "System.IO.Compression.dll"
        $compressionFileSystem = Join-Path $frameworkDir "System.IO.Compression.FileSystem.dll"
        foreach ($dll in @($compression, $compressionFileSystem)) {
            if (-not (Test-Path -LiteralPath $dll -PathType Leaf)) { throw "Falta $dll ao lado do csc.exe; sem ela o stub não extrai o ZIP." }
        }

        $arguments = @(
            "/nologo", "/target:exe", "/platform:anycpu", "/optimize+",
            "/out:$destinationFull",
            "/resource:$zipFull,TechInfoCare.zip",
            "/reference:$compression",
            "/reference:$compressionFileSystem"
        )
        $icon = Join-Path $root "assets/TechInfoCare.ico"
        if (Test-Path -LiteralPath $icon -PathType Leaf) { $arguments += "/win32icon:$icon" }
        $arguments += $sourcePath

        & $csc @arguments
        if ($LASTEXITCODE -ne 0 -or -not (Test-Path -LiteralPath $destinationFull -PathType Leaf)) {
            throw "A compilação do instalador .exe falhou (csc.exe devolveu $LASTEXITCODE)."
        }
    }
    finally {
        Remove-Item -LiteralPath $work -Recurse -Force -ErrorAction SilentlyContinue
    }

    $exeHash = (Get-FileHash -LiteralPath $destinationFull -Algorithm SHA256).Hash.ToLowerInvariant()
    Write-Host "Instalador montado: $destinationFull" -ForegroundColor Green
    Write-Host "SHA-256 do ZIP embutido: $zipHash"
    Write-Host "SHA-256 do .exe (antes de assinar): $exeHash"
    Write-Host "Assine o .exe: .\tools\Sign-TechInfoCare.ps1 -ExePath `"$destinationFull`"" -ForegroundColor Cyan

    return [PSCustomObject]@{ ExePath = $destinationFull; Version = $version; ZipSha256 = $zipHash; ExeSha256 = $exeHash }
}

# Só roda como programa; nos testes o arquivo é carregado com ponto (.) e nada compila sozinho.
if ($MyInvocation.InvocationName -ne ".") {
    $root = Split-Path -Parent $PSScriptRoot
    if ([string]::IsNullOrWhiteSpace($ZipPath)) {
        $dist = Join-Path $root "dist"
        $newest = @(Get-ChildItem -LiteralPath $dist -Filter "TechInfoCare-*.zip" -File -ErrorAction SilentlyContinue |
            Sort-Object LastWriteTime -Descending | Select-Object -First 1)
        if ($newest.Count -eq 0) { throw "Nenhum ZIP em $dist. Monte o pacote antes: .\tools\New-TechInfoCarePackage.ps1" }
        $ZipPath = $newest[0].FullName
    }
    New-TechInfoCareExe -ZipPath $ZipPath -Destination $Destination -CscPath $CscPath
}
