# SPDX-License-Identifier: GPL-3.0-only
# Copyright (C) 2026 Guilherme Henn

#requires -Version 5.1

<#
.SYNOPSIS
    Termina uma atualização do WinForge que parou no meio da troca dos arquivos.

.DESCRIPTION
    Não é para abrir à mão. Durante a troca (Install-WinForgeFiles, no Install.psm1), a pasta tem o WinForge.troca.json,
    que diz de onde vêm os arquivos novos; ele sai quando ela termina ou volta atrás. Se o PC desliga no meio, ele fica, e
    a pasta tem arquivos das duas versões: o WinForge.Gui.ps1 e o WinForge.Console.ps1 chamam este script antes de carregar
    os módulos. Ele usa o Get-WinForgeStartupText de quem o chama.

    Devolve State e Text (a mensagem para a pessoa, ou ""):
    - Started: o instalador da versão nova está terminando a troca e abre o WinForge de novo; quem chamou fecha;
    - Busy: a troca está acontecendo agora; quem chamou fecha;
    - Pending: dá para terminar, mas não daqui (o aviso do Windows recusado, ou -Quiet); quem chamou fecha;
    - Continue: não dá para terminar sozinho (ou não há o que terminar); o WinForge abre como está.

.PARAMETER Reopen
    O que o instalador abre no fim: a janela (Gui) ou o menu de texto (Console).

.PARAMETER Quiet
    Só confere, sem começar nada (a manutenção agendada, a verificação rápida).
#>
[CmdletBinding()]
param (
    [ValidateSet("Gui", "Console")]
    [string]$Reopen = "Gui",

    [switch]$Quiet
)

$answer = { param ([string]$State, [string]$Text = "") [PSCustomObject]@{ State = $State; Text = $Text } }
$marker = [System.IO.Path]::Combine($PSScriptRoot, "WinForge.troca.json")

if (-not [System.IO.File]::Exists($marker)) { return (& $answer "Continue") }

# O instalador segura o arquivo aberto enquanto troca: se ninguém o segura, a troca parou.
try {
    $stream = [System.IO.File]::Open($marker, [System.IO.FileMode]::Open, [System.IO.FileAccess]::Read, [System.IO.FileShare]::None)
    $reader = New-Object System.IO.StreamReader($stream)
    try { $lines = @($reader.ReadToEnd() -split "\r?\n" | Where-Object { $_ }) } finally { $reader.Dispose() }
}
catch [System.IO.FileNotFoundException] {
    return (& $answer "Continue")
}
catch [System.IO.IOException] {
    return (& $answer "Busy" (Get-WinForgeStartupText 'O WinForge está sendo atualizado agora. Espere terminar; se ele não abrir sozinho, abra de novo.'))
}
catch {
    Write-Verbose "Troca dos arquivos: $($_.Exception.Message)"
    return (& $answer "Continue")
}

$swap = $null
try { $swap = $lines[0] | ConvertFrom-Json } catch { Write-Verbose "Troca dos arquivos: $($_.Exception.Message)" }

# O arquivo é gravado inteiro antes do primeiro arquivo trocado: sem ele legível, a troca nem começou.
if ($null -eq $swap -or -not $swap.Source) {
    try { [System.IO.File]::Delete($marker) } catch { Write-Verbose "Troca dos arquivos: $($_.Exception.Message)" }
    return (& $answer "Continue")
}

# A versão nova só roda de onde o próprio WinForge a prepara: a pasta que só o Administrador altera, ou, para um WinForge
# fora de Arquivos de Programas, a pasta de dados da conta. As linhas depois da primeira são as tentativas de terminar.
$setup = ""
$protected = $false

try {
    $programFiles = [Environment]::GetFolderPath("ProgramFiles")
    $source = [System.IO.Path]::GetFullPath([string]$swap.Source)
    $local = [System.IO.Path]::Combine([Environment]::GetFolderPath("LocalApplicationData"), "WinForge", "update", "pacote") + [System.IO.Path]::DirectorySeparatorChar
    $slash = [regex]::Escape([string][System.IO.Path]::DirectorySeparatorChar)
    $ignoreCase = [StringComparison]::OrdinalIgnoreCase

    $protected = ($source -match ("^" + [regex]::Escape($programFiles) + $slash + "WinForge-update-[0-9a-f]{32}" + $slash))
    $known = ($protected -or ($source.StartsWith($local, $ignoreCase) -and -not $PSScriptRoot.StartsWith($programFiles + [System.IO.Path]::DirectorySeparatorChar, $ignoreCase)))

    if ($known -and $lines.Count -le 2 -and [System.IO.File]::Exists([System.IO.Path]::Combine($source, "WinForge.Setup.ps1"))) {
        $setup = [System.IO.Path]::Combine($source, "WinForge.Setup.ps1")
    }
}
catch {
    Write-Verbose "Troca dos arquivos: $($_.Exception.Message)"
}

if (-not $setup) {
    # Uma vez só: apagado o arquivo, o WinForge abre como está. Sem poder apagá-lo (sem Administrador, na pasta instalada),
    # quem avisa é a execução elevada, que vem em seguida.
    if ($Quiet) { return (& $answer "Continue") }

    try { [System.IO.File]::Delete($marker) } catch { return (& $answer "Continue") }

    return (& $answer "Continue" (Get-WinForgeStartupText 'Uma atualização do WinForge parou no meio, e alguns arquivos podem ser de versões diferentes. Baixe o WinForge de novo e abra o WinForge-Setup.cmd da pasta nova.'))
}

$pending = (Get-WinForgeStartupText 'Uma atualização do WinForge parou no meio. Abra o WinForge de novo e aceite o aviso do Windows para terminá-la.')
if ($Quiet) { return (& $answer "Pending" $pending) }

# Uma barra no fim (o WinForge na raiz de uma unidade) engoliria a aspa.
$target = $PSScriptRoot -replace '(\\+)$', '$1$1'

$launch = @{
    FilePath         = [System.IO.Path]::Combine($PSHOME, "powershell.exe")
    ArgumentList     = "-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File `"$setup`" -Update -Target `"$target`" -WaitProcessId $PID -Reopen $Reopen"
    WindowStyle      = "Hidden"
    WorkingDirectory = $(if ($protected) { $programFiles } else { [System.IO.Path]::GetDirectoryName($setup) })
    ErrorAction      = "Stop"
}

if ($protected) {
    $identity = New-Object Security.Principal.WindowsPrincipal ([Security.Principal.WindowsIdentity]::GetCurrent())
    if (-not $identity.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) { $launch["Verb"] = "RunAs" }
}

try {
    Start-Process @launch
    return (& $answer "Started")
}
catch {
    return (& $answer "Pending" $pending)
}
