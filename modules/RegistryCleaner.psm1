# SPDX-License-Identifier: GPL-3.0-only
# Copyright (C) 2026 Guilherme Henn

# O desfazer das limpezas do registro que versões anteriores fizeram (o Limpar o registro saiu na 6.0: a Microsoft não dá
# suporte a limpadores de registro, e remover chaves órfãs não deixa o PC mais rápido, KB 2563254). O Histórico de mudanças
# continua devolvendo o que foi removido, do backup: um .reg das chaves inteiras e um .json dos valores soltos.


function Get-WinForgeRegistryBackupFolder {
    # A pasta em que as limpezas gravavam os backups. Só o desfazer a usa: ela não é mais criada.
    return (Join-Path (Get-WinForgeDataPath) "RegistryBackups")
}


function Get-WinForgeRegistryBackupRoots {
    <#
    As chaves de onde a limpeza tirava alguma coisa. O desfazer só devolve o que fica nelas: o backup mora em
    %LOCALAPPDATA%, onde qualquer programa da conta grava sem Administrador, e o desfazer pode rodar como Administrador. Um
    backup que mexe em outra chave não é usado.
    #>
    $current = "Microsoft\Windows\CurrentVersion"

    return @(
        "HKCU:\Software\$current\Uninstall", "HKLM:\SOFTWARE\$current\Uninstall", "HKLM:\SOFTWARE\WOW6432Node\$current\Uninstall",
        "HKCU:\Software\$current\Run", "HKLM:\SOFTWARE\$current\Run", "HKLM:\SOFTWARE\WOW6432Node\$current\Run",
        "HKCU:\Software\$current\App Paths", "HKLM:\SOFTWARE\$current\App Paths",
        "HKCU:\Software\Classes\Local Settings\Software\Microsoft\Windows\Shell\MuiCache",
        "HKLM:\SOFTWARE\$current\SharedDLLs", "HKLM:\SOFTWARE\WOW6432Node\$current\SharedDLLs",
        "HKLM:\SOFTWARE\Microsoft\Windows\Help", "HKLM:\SOFTWARE\Microsoft\Windows\HTML Help",
        "HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Fonts"
    )
}


function Test-WinForgeRegistryBackupFile {
    <#
    Um arquivo de backup só é usado pelo desfazer se estiver direto na pasta de backups do registro do WinForge, com a
    extensão esperada (.reg para chaves inteiras, .json para valores) e sem ser um atalho para outro arquivo. O caminho
    vem do Histórico de mudanças, que fica em %LOCALAPPDATA% e pode ser alterado por qualquer programa da conta.
    #>
    param (
        [AllowEmptyString()][string]$Path,

        [Parameter(Mandatory)]
        [ValidateSet(".reg", ".json")]
        [string]$Extension
    )

    if ([string]::IsNullOrWhiteSpace($Path)) { return $false }
    if ($Path -match '(^|[\\/])[.][.]([\\/]|$)') { return $false }

    try {
        $full = [IO.Path]::GetFullPath($Path)
        $folder = [IO.Path]::GetFullPath((Get-WinForgeRegistryBackupFolder)).TrimEnd([char[]]@([IO.Path]::DirectorySeparatorChar, [IO.Path]::AltDirectorySeparatorChar))
    }
    catch {
        return $false
    }

    if (-not [string]::Equals([IO.Path]::GetDirectoryName($full), $folder, [StringComparison]::OrdinalIgnoreCase)) { return $false }
    if (-not [string]::Equals([IO.Path]::GetExtension($full), $Extension, [StringComparison]::OrdinalIgnoreCase)) { return $false }

    $item = Get-Item -LiteralPath $full -Force -ErrorAction SilentlyContinue

    if ($null -eq $item -or $item.PSIsContainer) { return $false }
    if (($item.Attributes -band [IO.FileAttributes]::ReparsePoint) -ne 0) { return $false }

    return $true
}


function Test-WinForgeRegistryKeyInBackupRoots {
    # Se a chave é uma das raízes da limpeza ou fica dentro de uma (-Exact: só as próprias raízes, que é de onde saem
    # os valores).
    param (
        [Parameter(Mandatory)][string]$Key,
        [switch]$Exact
    )

    foreach ($root in @(Get-WinForgeRegistryBackupRoots)) {
        if ([string]::Equals($Key, $root, [StringComparison]::OrdinalIgnoreCase)) { return $true }
        if (-not $Exact -and $Key.StartsWith($root + "\", [StringComparison]::OrdinalIgnoreCase)) { return $true }
    }

    return $false
}


function Test-WinForgeRegistryBackupKeys {
    <#
    Confere, antes de importar um .reg de backup, que ele só grava nas chaves da limpeza (Get-WinForgeRegistryBackupRoots)
    e não apaga nada (linhas "[-HKEY...]"). Assim um .reg preparado por outro programa e posto na pasta de backups não
    vira um jeito de gravar qualquer coisa no registro com Administrador.
    #>
    param (
        [Parameter(Mandatory)][string]$Path
    )

    try {
        $text = [IO.File]::ReadAllText($Path)
    }
    catch {
        return $false
    }

    $found = 0

    foreach ($line in ($text -split "`r?`n")) {
        $trimmed = $line.Trim()

        if (-not $trimmed.StartsWith("[", [StringComparison]::Ordinal)) { continue }

        $match = [regex]::Match($trimmed, '^\[(-?)(HKEY_LOCAL_MACHINE|HKEY_CURRENT_USER)\\(.+)\]$', [System.Text.RegularExpressions.RegexOptions]::IgnoreCase)

        if (-not $match.Success -or $match.Groups[1].Value -eq "-") { return $false }

        $hive = $(if ($match.Groups[2].Value -ieq "HKEY_LOCAL_MACHINE") { "HKLM:" } else { "HKCU:" })

        if (-not (Test-WinForgeRegistryKeyInBackupRoots -Key "$hive\$($match.Groups[3].Value)")) { return $false }

        $found++
    }

    return ($found -gt 0)
}


function Test-WinForgeRegistryValuePresent {
    # Se o valor existe hoje. Chave ausente ou ilegível = não existe (recriar vai dizer se dá para gravar ali).
    param (
        [Parameter(Mandatory)][string]$Key,
        [Parameter(Mandatory)][AllowEmptyString()][string]$Name
    )

    try {
        $item = Get-Item -LiteralPath $Key -ErrorAction Stop
    }
    catch {
        return $false
    }

    return (@($item.GetValueNames()) -contains $Name)
}


function Set-WinForgeRegistryValueRecord {
    # Recria um valor do backup, com o mesmo tipo e o mesmo dado.
    param (
        [Parameter(Mandatory)][string]$Key,
        [Parameter(Mandatory)][AllowEmptyString()][string]$Name,
        [Parameter(Mandatory)][string]$Kind,
        $Data
    )

    $invariant = [System.Globalization.CultureInfo]::InvariantCulture

    $value = switch ($Kind) {
        "String" { [string]$Data }
        "ExpandString" { [string]$Data }
        "DWord" { [int]::Parse([string]$Data, $invariant) }
        "QWord" { [int64]::Parse([string]$Data, $invariant) }
        "Binary" { , [Convert]::FromBase64String([string]$Data) }
        "MultiString" { , [string[]]@($Data) }
        default { throw (Get-WinForgeText 'tipo de valor desconhecido: {0}' "$Kind") }
    }

    if (-not (Test-Path -LiteralPath $Key)) {
        [void](New-Item -Path $Key -Force -ErrorAction Stop)
    }

    [void](New-ItemProperty -LiteralPath $Key -Name $Name -Value $value -PropertyType $Kind -Force -ErrorAction Stop)
}


function Restore-WinForgeRegistryValues {
    <#
    Desfaz a remoção de valores a partir do JSON do backup: recria só os que não existem hoje. Um valor que voltou a
    existir (o programa foi reinstalado e o gravou de novo) fica como está; devolver o dado antigo desfaria uma mudança
    que não foi do WinForge. Só valores das chaves da limpeza são recriados. Devolve Restored, Kept e Failed (os nomes
    que não voltaram); lança erro se o arquivo não puder ser lido.
    #>
    param (
        [Parameter(Mandatory)][string]$Path
    )

    $document = ConvertFrom-WinForgeStateText -Path $Path

    if ($null -eq $document) {
        throw (Get-WinForgeText 'não foi possível ler o backup dos valores do registro')
    }

    $restored = 0
    $kept = 0
    $failed = @()

    foreach ($entry in @(Get-WinForgeJsonValue -Object $document -Name "Values" -Default @())) {
        if ($null -eq $entry) { continue }

        $key = [string](Get-WinForgeJsonValue -Object $entry -Name "Key" -Default "")
        $name = [string](Get-WinForgeJsonValue -Object $entry -Name "Name" -Default "")
        $kind = [string](Get-WinForgeJsonValue -Object $entry -Name "Kind" -Default "")
        $data = Get-WinForgeJsonValue -Object $entry -Name "Data" -Default $null

        if (-not (Test-WinForgeRegistryKeyInBackupRoots -Key $key -Exact) -or $kind -notin @("String", "ExpandString", "DWord", "QWord", "Binary", "MultiString")) {
            $failed += $name
            continue
        }

        try {
            if (Test-WinForgeRegistryValuePresent -Key $key -Name $name) {
                $kept++
                continue
            }

            Set-WinForgeRegistryValueRecord -Key $key -Name $name -Kind $kind -Data $data
            $restored++
        }
        catch {
            $failed += $name
        }
    }

    return [PSCustomObject]@{ Restored = $restored; Kept = $kept; Failed = @($failed) }
}


function Import-WinForgeRegistryBackup {
    <#
    Devolve ao registro um .reg de backup da limpeza (reg import) e devolve o resultado do reg. Como Administrador, o que é
    conferido e importado é uma cópia numa pasta que só os Administradores alteram: o arquivo original fica em
    %LOCALAPPDATA%, e outro programa da conta poderia trocá-lo entre a conferência das chaves e a leitura do reg, para gravar
    qualquer chave com os direitos do WinForge. Lança erro quando a cópia não pode ser feita ou mexe em outras chaves.
    #>
    param ([Parameter(Mandatory)][string]$Path)

    # Sem Administrador, o reg só alcança o que qualquer programa da conta já alcança.
    if (-not (Test-WinForgeAdministrator)) { return (Invoke-WinForgeCapture -FilePath "reg" -Arguments @("import", $Path)) }

    $folder = New-WinForgePrivateFolder -Prefix "WinForge-registro"

    try {
        $copy = Join-Path $folder "backup.reg"
        Copy-Item -LiteralPath $Path -Destination $copy -Force -ErrorAction Stop

        if (-not (Test-WinForgeRegistryBackupKeys -Path $copy)) { throw (Get-WinForgeText 'o backup do registro mexe em chaves que a limpeza não toca e não foi usado') }

        return (Invoke-WinForgeCapture -FilePath "reg" -Arguments @("import", $copy))
    }
    finally {
        Remove-WinForgeFolder -Path $folder -Quiet
    }
}


Export-ModuleMember -Function *
