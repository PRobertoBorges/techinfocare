# SPDX-License-Identifier: GPL-3.0-only
# Copyright (C) 2026 Guilherme Henn

# Histórico de mudanças: o diário do que o TechInfoCare mudou no PC, com o desfazer de cada mudança que dá para desfazer.
#
# Cada ação que muda o Windows anota uma linha (o que foi feito, quando e, quando existe, como desfazer) com
# Add-WinForgeChange, que fica no Core: assim qualquer módulo anota sem depender deste. Aqui ficam o desfazer de cada
# tipo de mudança e a tela do histórico. O diário fica em %LOCALAPPDATA%\TechInfoCare\changes.json (as 200 mais recentes).
#
# O desfazer das limpezas do registro que versões anteriores fizeram fica aqui também (o módulo RegistryCleaner saiu no
# TechInfoCare 4, Fase 2, lote 1): o Histórico continua devolvendo o que foi removido, do backup (.reg das chaves
# inteiras e .json dos valores soltos), com as mesmas conferências de pasta e de chaves.


# ---------------------------------------------------------------------------
# Desfazer
# ---------------------------------------------------------------------------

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
    Um arquivo de backup só é usado pelo desfazer se estiver direto na pasta de backups do registro do TechInfoCare, com a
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
    que não foi do TechInfoCare. Só valores das chaves da limpeza são recriados. Devolve Restored, Kept e Failed (os nomes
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
    qualquer chave com os direitos do TechInfoCare. Lança erro quando a cópia não pode ser feita ou mexe em outras chaves.
    #>
    param ([Parameter(Mandatory)][string]$Path)

    # Sem Administrador, o reg só alcança o que qualquer programa da conta já alcança.
    if (-not (Test-WinForgeAdministrator)) { return (Invoke-WinForgeCapture -FilePath "reg" -Arguments @("import", $Path)) }

    $folder = New-WinForgePrivateFolder -Prefix "TechInfoCare-registro"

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


function Test-WinForgeStartupUndoItem {
    <#
    Se um item guardado no diário pode ser ligado ou desligado pelo desfazer: tarefas agendadas só se forem uma das que
    a tela Gerenciar inicialização mostra hoje (de outros fabricantes, que rodam ao entrar no Windows ou ao ligar o PC);
    os demais só se o liga/desliga for numa das chaves StartupApproved que o Windows usa para isso.
    #>
    param (
        [Parameter(Mandatory)]$Item,

        # As tarefas de inicialização já lidas (Get-WinForgeStartupTasks percorre o Agendador inteiro e leva segundos):
        # quem confere vários itens lê uma vez só.
        $Tasks = $null
    )

    $name = [string](Get-WinForgeJsonValue -Object $Item -Name "Name" -Default "")
    $source = [string](Get-WinForgeJsonValue -Object $Item -Name "Source" -Default "")

    if ([string]::IsNullOrWhiteSpace($name)) { return $false }

    if ($source -eq "Tarefa agendada") {
        $taskPath = [string](Get-WinForgeJsonValue -Object $Item -Name "TaskPath" -Default "")
        $taskName = [string](Get-WinForgeJsonValue -Object $Item -Name "TaskName" -Default "")

        if ([string]::IsNullOrWhiteSpace($taskName) -or $taskPath -like "\Microsoft\*") { return $false }

        if ($null -eq $Tasks) { $Tasks = @(Get-WinForgeStartupTasks) }

        return (@($Tasks | Where-Object { [string]$_.TaskPath -eq $taskPath -and [string]$_.TaskName -eq $taskName }).Count -gt 0)
    }

    # Aplicativo da Store: o liga/desliga é o State da tarefa de inicialização dele, numa chave SystemAppData da conta.
    if ($source -eq "Aplicativo da Store") {
        return (Test-WinForgeStartupAppPath -Path ([string](Get-WinForgeJsonValue -Object $Item -Name "ApprovedPath" -Default "")))
    }

    $approvedRoot = "Microsoft\Windows\CurrentVersion\Explorer\StartupApproved"
    $known = @(
        "HKCU:\Software\$approvedRoot\Run",
        "HKCU:\Software\$approvedRoot\StartupFolder",
        "HKLM:\SOFTWARE\$approvedRoot\Run",
        "HKLM:\SOFTWARE\$approvedRoot\Run32",
        "HKLM:\SOFTWARE\$approvedRoot\StartupFolder"
    )

    return ($known -contains [string](Get-WinForgeJsonValue -Object $Item -Name "ApprovedPath" -Default ""))
}


function Undo-WinForgeChange {
    # Desfaz uma mudança anotada e devolve um WinForge.Result (Etapa = o nome da mudança). Não marca como desfeita: quem
    # chama marca só o que deu certo.
    param (
        [Parameter(Mandatory)]$Change
    )

    $undo = $Change.Undo
    $kind = [string](Get-WinForgeJsonValue -Object $undo -Name "Kind" -Default "")

    # O diário fica em %LOCALAPPDATA%, onde qualquer programa da conta grava sem Administrador, e o desfazer pode rodar
    # como Administrador: o que vem dele é conferido antes de virar uma mudança no Windows (só os backups da pasta do
    # TechInfoCare, só os itens de inicialização que o TechInfoCare gerencia, só os recursos do catálogo).
    # Recursos do Windows e o DNS dos adaptadores só voltam com Administrador: sem ele, o motivo é dito com as palavras do
    # TechInfoCare (e não com o texto cru do Windows), e a mudança continua na lista para depois.
    if ($kind -in @("feature", "dns") -and -not (Test-WinForgeAdministrator)) {
        return (New-WinForgeResult -Kind Failed -Detail (Get-WinForgeText 'pede Administrador: abra o TechInfoCare como Administrador e desfaça de novo'))
    }

    switch ($kind) {
        "registry" {
            $file = [string](Get-WinForgeJsonValue -Object $undo -Name "File" -Default "")
            $values = [string](Get-WinForgeJsonValue -Object $undo -Name "Values" -Default "")

            if ([string]::IsNullOrWhiteSpace($file) -and [string]::IsNullOrWhiteSpace($values)) {
                return (New-WinForgeResult -Kind Failed -Detail (Get-WinForgeText 'o backup do registro não foi encontrado'))
            }

            foreach ($backup in @(@{ Path = $file; Extension = ".reg" }, @{ Path = $values; Extension = ".json" })) {
                # Um arquivo que não existe mais não é lido (vira um problema logo abaixo, só na parte dele).
                if ([string]::IsNullOrWhiteSpace($backup.Path) -or -not (Test-Path -LiteralPath $backup.Path)) { continue }

                # Um caminho fora da pasta de backups do TechInfoCare recusa o desfazer inteiro: o diário pode ter sido mexido.
                if (-not (Test-WinForgeRegistryBackupFile -Path $backup.Path -Extension $backup.Extension)) {
                    return (New-WinForgeResult -Kind Failed -Detail (Get-WinForgeText 'o backup do registro não está na pasta de backups do TechInfoCare e não foi usado'))
                }
            }

            if ($file -and (Test-Path -LiteralPath $file -PathType Leaf) -and -not (Test-WinForgeRegistryBackupKeys -Path $file)) {
                return (New-WinForgeResult -Kind Failed -Detail (Get-WinForgeText 'o backup do registro mexe em chaves que a limpeza não toca e não foi usado'))
            }

            # As duas partes rodam sempre, cada uma por si: um arquivo que sumiu ou estragou (um corte de energia no meio
            # da gravação) não impede a outra parte de voltar. Com qualquer falha, o desfazer não é dado como feito e
            # continua na lista: repetir é seguro (o .reg volta igual e só os valores que ainda faltam são recriados).
            $kept = 0
            $done = 0
            $problems = @()
            $gone = @()
            $admin = Test-WinForgeAdministrator

            if ($values) {
                if (-not (Test-Path -LiteralPath $values -PathType Leaf)) {
                    $gone += "values"
                }
                else {
                    try {
                        $restore = Restore-WinForgeRegistryValues -Path $values
                        $kept = [int]$restore.Kept
                        $done++

                        if (@($restore.Failed).Count -gt 0) {
                            $total = @($restore.Failed).Count + [int]$restore.Restored + $kept
                            $problems += (Get-WinForgeText '{0} de {1} valores não voltaram ({2})' "$(@($restore.Failed).Count)" "$total" "$(Join-WinForgeList -Items @($restore.Failed))")
                        }
                    }
                    catch {
                        $problems += (Get-WinForgeText 'o backup dos valores não pôde ser lido ({0})' "$(Get-WinForgeErrorReason -ErrorRecord $_)")
                    }
                }
            }

            if ($file) {
                if (-not (Test-Path -LiteralPath $file -PathType Leaf)) {
                    $gone += "keys"
                }
                else {
                    try {
                        $run = Import-WinForgeRegistryBackup -Path $file

                        if ($run.ExitCode -ne 0) {
                            $problems += $(if ($admin) { (Get-WinForgeText 'o reg import terminou com o código {0}' "$($run.ExitCode)") } else { (Get-WinForgeText 'as chaves do backup não voltaram') })
                        }
                        else {
                            $done++
                        }
                    }
                    catch {
                        $problems += Get-WinForgeErrorReason -ErrorRecord $_
                    }
                }
            }

            # Um backup que não existe mais não volta tentando de novo: sem nenhuma parte restaurada, é falha; com a outra
            # parte de volta, a mudança é dada como desfeita, com o aviso do que não tinha como voltar.
            $goneText = $(
                if ($gone.Count -eq 0) { "" }
                elseif ($gone.Count -eq 2) { (Get-WinForgeText 'o backup do registro não existe mais') }
                elseif ($gone[0] -eq "values") { (Get-WinForgeText 'o backup dos valores não existe mais') }
                else { (Get-WinForgeText 'o backup das chaves não existe mais') }
            )

            if ($problems.Count -gt 0 -or $done -eq 0) {
                $all = @($problems) + @($(if ($goneText) { $goneText }))
                $detail = (Join-WinForgeList -Items $all) + $(if ($problems.Count -gt 0 -and -not $admin) { (Get-WinForgeText '; abra o TechInfoCare como Administrador e tente de novo') } else { "" })
                return (New-WinForgeResult -Kind $(if ($done -gt 0) { "Warning" } else { "Failed" }) -Detail $detail)
            }

            # Um valor que já existe de novo (o programa voltou a gravá-lo) fica como está, com o dado de hoje.
            $detail = $(if ($kept -gt 0) { (Get-WinForgeText 'entradas do registro devolvidas; {0} como está' "$(Format-WinForgeCount -Count $kept -One (Get-WinForgeText 'valor já existia de novo e ficou') -Many (Get-WinForgeText 'valores já existiam de novo e ficaram'))") } else { (Get-WinForgeText 'entradas do registro devolvidas') })
            if ($goneText) { $detail += $(if ($gone[0] -eq "values") { (Get-WinForgeText '; {0}, então os valores não têm como voltar' "$goneText") } else { (Get-WinForgeText '; {0}, então as chaves não têm como voltar' "$goneText") }) }

            return (New-WinForgeResult -Kind Ok -Detail $detail)
        }
        "startup" {
            $failed = 0
            $reason = ""
            $items = @(Get-WinForgeJsonValue -Object $undo -Name "Items" -Default @())
            $tasks = $null
            $tasksProblem = ""

            foreach ($item in $items) {
                try {
                    $isTask = ([string](Get-WinForgeJsonValue -Object $item -Name "Source" -Default "") -eq "Tarefa agendada")

                    if ($null -eq $tasks -and $isTask) {
                        $tasks = @(Get-WinForgeStartupTasks)
                        $tasksProblem = Get-WinForgeStartupTasksProblem
                    }

                    if (-not (Test-WinForgeStartupUndoItem -Item $item -Tasks $tasks)) {
                        # Sem a leitura do Agendador, a tarefa não é "desconhecida": o motivo é o Agendador.
                        if ($isTask -and $tasksProblem) { throw (Get-WinForgeText 'as tarefas agendadas não puderam ser lidas: {0}' "$tasksProblem") }
                        throw (Get-WinForgeText 'item de inicialização desconhecido')
                    }

                    Set-WinForgeStartupItemEnabled -Item $item -Enabled ([bool](Get-WinForgeJsonValue -Object $item -Name "Enabled" -Default $true))
                }
                catch {
                    $failed++

                    # O primeiro motivo vai junto (por exemplo, o item de todos os usuários que exige Administrador): sem
                    # ele, a pessoa não sabe o que fazer para desfazer.
                    if (-not $reason) { $reason = Get-WinForgeErrorReason -ErrorRecord $_ }
                }
            }

            if ($failed -gt 0) {
                $what = $(if ($items.Count -eq 1) { (Get-WinForgeText 'o item não voltou ao estado anterior') } elseif ($failed -eq 1) { (Get-WinForgeText '1 de {0} itens não voltou ao estado anterior' "$($items.Count)") } else { (Get-WinForgeText '{0} de {1} itens não voltaram ao estado anterior' "$failed" "$($items.Count)") })
                return (New-WinForgeResult -Kind $(if ($failed -lt $items.Count) { "Warning" } else { "Failed" }) -Detail $(if ($reason) { "${what}: $reason" } else { $what }))
            }

            return (New-WinForgeResult -Kind Ok -Detail (Get-WinForgeText 'inicialização como estava antes'))
        }
        "tweak" {
            $tweak = Get-WinForgeTweakById -Id ([string](Get-WinForgeJsonValue -Object $undo -Name "Id" -Default ""))

            if ($null -eq $tweak) {
                return (New-WinForgeResult -Kind Failed -Detail (Get-WinForgeText 'ajuste desconhecido'))
            }

            # Com os valores originais guardados, o desfazer sempre os devolve: "não aplicado" pode ser parcial (uma atualização
            # do Windows voltou só um dos valores do ajuste), e "já estava desfeito" deixaria o resto como o TechInfoCare pôs.
            $backup = Read-WinForgeTweakBackup -Status
            $saved = ($backup.Status -ne "Unreadable" -and $backup.Backup.Contains([string]$tweak.Id))

            if (-not $saved -and (Get-WinForgeTweakStatus -Tweak $tweak) -ne "Aplicado") {
                return (New-WinForgeResult -Kind Ok -Detail (Get-WinForgeText 'o ajuste já estava desfeito'))
            }

            try {
                $report = Invoke-WinForgeTweakRevert -Tweak $tweak -Detailed
            }
            catch {
                # Uma configuração que o Windows protege (UCPD): a mesma explicação de Ajustes do Windows, com onde desfazer.
                $help = Get-WinForgeTweakProtectedHelp -Tweak $tweak -Undo

                if ($null -ne $help -and (Test-WinForgeAccessDenied -Exception $_.Exception)) {
                    Write-WinForgeStatus -Type Warning -Message (Get-WinForgeTweakProtectedText -Help $help)
                    return (New-WinForgeResult -Kind Failed -Detail (Get-WinForgeText 'o Windows protege esta configuração e não deixa o TechInfoCare desfazê-la'))
                }

                throw
            }

            # Como em Ajustes do Windows: o que só aparece com o Explorador reiniciado pede o reinício dele (a tela do
            # histórico oferece, uma vez, no fim), e o que só vale depois de reiniciar o PC põe o pedido na faixa.
            $changed = ([int]$report.Restored -gt 0)
            $data = @{
                RestartExplorer = ([bool]$tweak.RestartExplorer -and $changed)
                RebootRequired  = ([bool](Get-WinForgeTweakField -Entry $tweak -Name "NeedsReboot" -Default $false) -and $changed)
            }

            return (New-WinForgeResult -Kind Ok -Detail $(if ($report.HadBackup) { (Get-WinForgeText 'ajuste desfeito') } else { (Get-WinForgeText 'ajuste desfeito com os padrões do Windows (os valores de antes não estavam guardados)') }) -Data $data)
        }
        "tweak-off" {
            # A chave retirou um ajuste que não era do TechInfoCare: ele volta ao que era. Só os valores do catálogo voltam, e o
            # estado anotado é conferido (Restore-WinForgeTweakState).
            $tweak = Get-WinForgeTweakById -Id ([string](Get-WinForgeJsonValue -Object $undo -Name "Id" -Default ""))

            if ($null -eq $tweak) {
                return (New-WinForgeResult -Kind Failed -Detail (Get-WinForgeText 'ajuste desconhecido'))
            }

            if ((Get-WinForgeTweakStatus -Tweak $tweak) -eq "Aplicado") {
                return (New-WinForgeResult -Kind Ok -Detail (Get-WinForgeText 'o ajuste já estava como antes'))
            }

            try {
                Restore-WinForgeTweakState -Tweak $tweak -Before (Get-WinForgeJsonValue -Object $undo -Name "Before")
            }
            catch {
                $help = Get-WinForgeTweakProtectedHelp -Tweak $tweak

                if ($null -ne $help -and (Test-WinForgeAccessDenied -Exception $_.Exception)) {
                    Write-WinForgeStatus -Type Warning -Message (Get-WinForgeTweakProtectedText -Help $help)
                    return (New-WinForgeResult -Kind Failed -Detail (Get-WinForgeText 'o Windows protege esta configuração e não deixa o TechInfoCare mudá-la'))
                }

                throw
            }

            $data = @{ RestartExplorer = [bool]$tweak.RestartExplorer; RebootRequired = [bool](Get-WinForgeTweakField -Entry $tweak -Name "NeedsReboot" -Default $false) }

            return (New-WinForgeResult -Kind Ok -Detail (Get-WinForgeText 'ajuste de volta, como estava antes') -Data $data)
        }
        "dns" {
            $read = Read-WinForgeDnsBackup -Status

            # Um backup que existe, mas não abriu agora (em uso, sem permissão), não é "nada a desfazer": fica para depois.
            if ($read.Status -eq "Unreadable") {
                return (New-WinForgeResult -Kind Failed -Detail (Get-WinForgeText 'o backup do DNS de antes não pôde ser lido agora; tente de novo em instantes'))
            }

            $backup = @($read.Entries)

            # O backup de uma versão anterior (na pasta de dados, onde qualquer programa da conta escreve) não é usado,
            # como em Rede > Desfazer a troca de DNS: a mudança fica na lista, e a frase diz o que fazer.
            if ($backup.Count -eq 0 -and (Test-WinForgeLegacyDnsBackup)) {
                return (New-WinForgeResult -Kind Failed -Detail (Get-WinForgeText 'o DNS de antes foi guardado por uma versão anterior do TechInfoCare e, por segurança, não é usado; para voltar ao DNS do roteador, escolha Automático em Rede > Trocar o servidor DNS'))
            }

            if ($backup.Count -eq 0) {
                return (New-WinForgeResult -Kind Ok -Detail (Get-WinForgeText 'o DNS já estava como antes'))
            }

            # Com -Status: sem a lista dos adaptadores (o prazo, ou um erro do WMI), todos pareceriam desligados.
            $adaptersRead = Get-WinForgeDnsAdapters -Status
            $adapters = @($adaptersRead.Adapters)

            if (-not $adaptersRead.Read) {
                return (New-WinForgeResult -Kind Failed -Detail (Get-WinForgeText 'o Windows não respondeu à consulta dos adaptadores de rede; tente de novo em alguns minutos'))
            }

            $undo = Restore-WinForgeDnsFromBackup -Backup $backup -Adapters $adapters
            $unknown = @(Get-WinForgeJsonValue -Object $undo -Name "Unknown" -Default @())

            if ($undo.Failed.Count -gt 0 -or $undo.Missing.Count -gt 0 -or $unknown.Count -gt 0) {
                return (New-WinForgeResult -Kind $(if ($undo.Restored -gt 0) { "Warning" } else { "Failed" }) -Detail (Get-WinForgeText 'nem todos os adaptadores voltaram ao DNS de antes; use Rede > Desfazer a troca de DNS'))
            }

            Remove-WinForgeDnsBackup
            Clear-WinForgeDnsCache

            # O backup guarda o DNS de antes da primeira troca: todas as trocas anotadas foram desfeitas de uma vez (como
            # em Rede > Desfazer a troca de DNS), e nenhuma fica na lista prometendo voltar a um DNS intermediário.
            Set-WinForgeChangesUndone -Kind "dns" -Key "Kind" -Value "dns"

            return (New-WinForgeResult -Kind Ok -Detail (Get-WinForgeText 'DNS de antes da primeira troca restaurado'))
        }
        "feature" {
            $name = [string](Get-WinForgeJsonValue -Object $undo -Name "Name" -Default "")
            $action = [string](Get-WinForgeJsonValue -Object $undo -Name "Action" -Default "")

            if ($action -notin @("Enable", "Disable")) {
                return (New-WinForgeResult -Kind Failed -Detail (Get-WinForgeText 'mudança de recurso desconhecida'))
            }

            # Só os recursos que a tela Recursos do Windows oferece: o nome vem do diário e não pode ligar qualquer recurso.
            if (@(Get-WinForgeFeatureCatalog | Where-Object { [string]$_.Name -eq $name }).Count -eq 0) {
                return (New-WinForgeResult -Kind Failed -Detail (Get-WinForgeText 'recurso desconhecido'))
            }

            $applied = Set-WinForgeOptionalFeature -Name $name -Action $action

            return (New-WinForgeResult -Kind Ok -Detail $(if ($action -eq "Enable") { (Get-WinForgeText 'recurso ligado de novo') } else { (Get-WinForgeText 'recurso desligado de novo') }) -Data @{ RebootRequired = [bool]$applied.RestartNeeded })
        }
        "keyboard-hotkeys" {
            # As teclas do idioma (Ajustes do Windows): os valores de antes voltam, se a escolha de agora ainda é a que o
            # TechInfoCare gravou.
            return (Undo-WinForgeChoiceChange -Kind $kind -Undo $undo)
        }
        "winget-pin" {
            # Os marcadores do winget ficam no perfil da conta: elevado com outra conta, o desfazer mexeria nos dela.
            if (-not (Test-WinForgeWinget)) {
                return (New-WinForgeResult -Kind Failed -Detail (Get-WinForgeWingetMissingDetail))
            }

            if (Test-WinForgeUserContextMismatch) {
                return (New-WinForgeResult -Kind Failed -Detail (Get-WinForgeText 'o TechInfoCare está elevado com outra conta; desfaça com a conta de quem usa o PC'))
            }

            $items = @(Get-WinForgeJsonValue -Object $undo -Name "Items" -Default @() | Where-Object { $null -ne $_ })

            if ($items.Count -eq 0) {
                return (New-WinForgeResult -Kind Failed -Detail (Get-WinForgeText 'esta mudança não tem como ser desfeita'))
            }

            $failed = 0
            $reason = ""

            foreach ($item in $items) {
                # O que vem do diário é conferido antes de ir para o winget: um ID que não é de pacote, um tipo de
                # marcador desconhecido ou uma faixa de versões estranha não viram uma linha de comando.
                $id = [string](Get-WinForgeJsonValue -Object $item -Name "Id" -Default "")
                $pin = [string](Get-WinForgeJsonValue -Object $item -Name "Pin" -Default "")
                $source = [string](Get-WinForgeJsonValue -Object $item -Name "Source" -Default "")
                $gated = [string](Get-WinForgeJsonValue -Object $item -Name "Gated" -Default "")

                if (-not (Test-WinForgeWingetPinId -Id $id) -or $pin -notin @("None", "Pinning", "Blocking", "Gating")) {
                    $failed++
                    if (-not $reason) { $reason = (Get-WinForgeText 'programa desconhecido') }
                    continue
                }

                $run = $(if ($pin -eq "None") { Invoke-WinForgeWingetPin -Operation Remove -Id $id } else { Invoke-WinForgeWingetPin -Operation Add -Id $id -Source $source -Pin $pin -Gated $gated })

                if ($run.Kind -ne "Ok") {
                    $failed++
                    if (-not $reason) { $reason = ([string]$run.Detail).TrimEnd('.') }
                }
            }

            if ($failed -gt 0) {
                $what = $(if ($items.Count -eq 1) { (Get-WinForgeText 'o programa não voltou ao estado anterior') } elseif ($failed -eq 1) { (Get-WinForgeText '1 de {0} programas não voltou ao estado anterior' "$($items.Count)") } else { (Get-WinForgeText '{0} de {1} programas não voltaram ao estado anterior' "$failed" "$($items.Count)") })
                return (New-WinForgeResult -Kind $(if ($failed -lt $items.Count) { "Warning" } else { "Failed" }) -Detail $(if ($reason) { "${what}: $reason" } else { $what }))
            }

            return (New-WinForgeResult -Kind Ok -Detail (Get-WinForgeText 'programas marcados como estavam antes'))
        }
    }

    return (New-WinForgeResult -Kind Failed -Detail (Get-WinForgeText 'esta mudança não tem como ser desfeita'))
}


# ---------------------------------------------------------------------------
# Tela
# ---------------------------------------------------------------------------

function Show-WinForgeChangeHistory {
    $title = (Get-WinForgeText 'Histórico de mudanças')

    Enter-WinForgeAction -Title $title

    $final = New-WinForgeResult -Kind Ok -Title $title

    try {
        $read = Get-WinForgeChanges -Status
        $changes = @($read.Changes)

        # Um diário que existe, mas não abriu agora (preso por outro programa, sem permissão), não é "nada mudou": a
        # pessoa perderia de vista o que tem desfazer.
        if ($read.Status -eq "Unreadable") {
            Write-WinForgeStatus -Type Error -Message (Get-WinForgeText 'Não foi possível ler o Histórico de mudanças agora (arquivo em uso ou sem permissão): tente de novo em instantes.')
            Exit-WinForgeAction -Result (New-WinForgeResult -Kind Failed -Detail (Get-WinForgeText 'não foi possível ler o histórico agora; tente de novo em instantes') -Title $title)
            return
        }

        # Só olhar o histórico não tem veredito: a tela termina sem a faixa de resultado (sem "Tudo certo" nem "Nada a
        # fazer"); a faixa fica para o que foi desfeito.
        if ($changes.Count -eq 0) {
            Write-WinForgeStatus -Type Info -Message (Get-WinForgeText 'O TechInfoCare ainda não mudou nada neste PC (ou o histórico foi apagado).')
            Exit-WinForgeAction
            return
        }

        # O desfazer vale para todas as mudanças guardadas: uma mudança antiga continua com o seu desfazer (a lista de
        # marcar mostra a data de cada uma). A lista de cima traz só as outras (sem volta por aqui, ou já desfeitas), para
        # nenhuma mudança aparecer duas vezes na tela.
        $undoable = @($changes | Where-Object { Test-WinForgeChangeUndoable -Change $_ })
        $others = @($changes | Where-Object { -not (Test-WinForgeChangeUndoable -Change $_) })
        $shown = @($others | Select-Object -First 30)

        if ($shown.Count -gt 0) {
            Write-WinForgeSection -Title $(if ($undoable.Count -gt 0) { (Get-WinForgeText 'Mudanças sem desfazer por aqui') } else { (Get-WinForgeText 'Últimas mudanças') })

            foreach ($change in $shown) {
                $suffix = $(if ($change.Undone) { (Get-WinForgeText ' (desfeita)') } else { "" })
                Write-WinForgeKeyValue -Label (Format-WinForgeDateTime -When $change.At -Pattern 'dd/MM HH:mm') -Value "$(Get-WinForgeText ([string]$change.Action)): $($change.Text)$suffix" -LabelWidth 12
            }

            if ($others.Count -gt $shown.Count) {
                Write-WinForgeStatus -Type Info -Message (Get-WinForgeText 'E mais {0}.' "$(Format-WinForgeCount -Count ($others.Count - $shown.Count) -One (Get-WinForgeText 'mudança mais antiga') -Many (Get-WinForgeText 'mudanças mais antigas'))")
            }

            Write-Host ""
        }

        if (Test-WinForgeServerProfile) {
            # Perfil Servidor só lê o histórico: desfazer é mutação e não é oferecido.
            if ($undoable.Count -gt 0) {
                Write-WinForgeStatus -Type Info -Message (Get-WinForgeText 'Perfil Servidor: o histórico é só para leitura; desfazer fica para os perfis Casa e Técnico.')
            }
            Exit-WinForgeAction
            return
        }

        if ($undoable.Count -eq 0) {
            # Limpezas e desinstalações não têm volta.
            Write-WinForgeStatus -Type Info -Message (Get-WinForgeText 'Nenhuma das mudanças anotadas pode ser desfeita por aqui; os ajustes saem em Ajustes do Windows > Desfazer ajustes do TechInfoCare.')
            Exit-WinForgeAction
            return
        }

        $options = @(
            foreach ($change in $undoable) {
                @{ Key = $change.Id; Label = "$(Get-WinForgeText ([string]$change.Action)): $($change.Text)"; Description = (Format-WinForgeDateTime -When $change.At); Selected = $false }
            }
        )

        # Direto na lista: desfazer não apaga nada (volta ao que era), então marcar e confirmar basta, sem um Sim/Não a
        # mais. Cancelar (ou não marcar nada) é só ter olhado: a tela termina sem faixa de resultado.
        # Sem "marcar todos": desfazer tudo de uma vez, sem outra pergunta, inclui recursos do Windows e programas.
        $picked = Read-WinForgeMultiSelect -Message (Get-WinForgeText 'O que desfazer?') -Options $options -NoSelectAll -ConfirmLabel (Get-WinForgeText 'Desfazer')

        if ($null -eq $picked -or @($picked).Count -eq 0) {
            Write-WinForgeStatus -Type Info -Message (Get-WinForgeText 'Nada foi desfeito.')
            Exit-WinForgeAction
            return
        }

        $chosen = @($undoable | Where-Object { @($picked) -contains $_.Id })

        # Segunda confirmação (lote 7): marcar na lista escolhe, esta pergunta confirma sabendo que o estado
        # atual é substituído pelo de antes e que nem todo desfazer tem volta. Padrão Não.
        $undoQuestion = $(if ($chosen.Count -eq 1) { (Get-WinForgeText 'Desfazer a mudança marcada? O estado atual volta ao de antes dela, e nem todo desfazer pode ser refeito.') } else { (Get-WinForgeText 'Desfazer as {0} mudanças marcadas? O estado atual volta ao de antes delas, e nem todo desfazer pode ser refeito.' "$($chosen.Count)") })
        if (-not (Confirm-WinForgeHighImpact -Id "history.undo" -Message $undoQuestion -YesLabel (Get-WinForgeText 'Desfazer') -NoLabel (Get-WinForgeText 'Manter como está'))) {
            Write-WinForgeStatus -Type Info -Message (Get-WinForgeText 'Nada foi desfeito.')
            Exit-WinForgeAction
            return
        }

        $results = @()
        $reboot = $false

        $mark = {
            param ($Done)

            Set-WinForgeChangeUndone -Id $Done.Id
            [void](Add-WinForgeChange -Action (Get-WinForgeText 'Desfeito') -Text "$($Done.Action): $($Done.Text)")
        }

        foreach ($change in $chosen) {
            # Um desfazer anterior desta mesma lista pode já ter coberto esta mudança: o DNS volta ao de antes da primeira
            # troca, e todas as trocas saem da lista juntas. Ela não é desfeita de novo, nem contada, nem anotada outra vez.
            if (@(Get-WinForgeChanges | Where-Object { $null -ne $_ -and [string]$_.Id -eq [string]$change.Id -and $_.Undone }).Count -gt 0) { continue }

            # Desfazer e marcar como desfeita não são cortados no meio; o Parar vale entre uma mudança e outra. Um recurso do
            # Windows leva minutos para ligar ou desligar: nele, o Parar vale na hora, como na ação que o muda.
            $slow = ([string](Get-WinForgeJsonValue -Object $change.Undo -Name "Kind" -Default "") -eq "feature")
            $result = $null
            $marked = $false
            if (-not $slow) { Suspend-WinForgeStop }

            try {
                try {
                    $result = Undo-WinForgeChange -Change $change
                }
                catch {
                    $result = New-WinForgeResult -Kind Failed -Detail (Get-WinForgeErrorReason -ErrorRecord $_)
                }

                if ($slow) { Suspend-WinForgeStop }

                # O nome da ação foi gravado no idioma da época: em português, a tabela de agora o traduz.
                $result.Etapa = (Get-WinForgeContextText 'mudança' '{0} de {1}' "$(Get-WinForgeText ([string]$change.Action))" "$(Format-WinForgeDateTime -When $change.At -Pattern 'dd/MM HH:mm')")

                if ($result.Kind -eq "Failed") {
                    Write-WinForgeStatus -Type Error -Message "$($result.Etapa): $($result.Detail)."
                }
                elseif ($result.Kind -eq "Warning") {
                    # Deu certo só em parte (um item da inicialização, um adaptador): a mudança continua na lista para
                    # tentar de novo, o que é seguro (o que já voltou fica como está).
                    Write-WinForgeStatus -Type Warning -Message (Get-WinForgeText '{0}: {1}; a mudança continua na lista para tentar de novo.' "$($result.Etapa)" "$($result.Detail)")
                }
                else {
                    & $mark $change
                    $marked = $true
                    Write-WinForgeStatus -Type Success -Message "$($result.Etapa): $($result.Detail)."
                }

                if (Test-WinForgeResultFlag -Result $result -Name "RebootRequired") { $reboot = $true }

                $results += $result
            }
            finally {
                # Um Parar logo depois de o Windows terminar o recurso.
                if ($slow -and -not $marked -and $null -ne $result -and $result.Kind -eq "Ok") { & $mark $change }
                Resume-WinForgeStop
            }
        }

        $failed = @($results | Where-Object { $_.Kind -eq "Failed" })
        # Desfeitas só em parte: não contam como desfeitas (continuam na lista), mas também não são falha completa.
        $partial = @($results | Where-Object { $_.Kind -eq "Warning" })
        $data = @{ RebootRequired = $reboot }

        if ($failed.Count -eq 0 -and $partial.Count -eq 0) {
            $final = New-WinForgeResult -Kind Ok -Detail (Format-WinForgeCount -Count $results.Count -One (Get-WinForgeText 'mudança desfeita') -Many (Get-WinForgeText 'mudanças desfeitas')) -Title $title -Data $data
        }
        elseif ($failed.Count -eq $results.Count) {
            $final = New-WinForgeResult -Kind Failed -Detail $(if ($results.Count -eq 1) { $failed[0].Detail } else { (Get-WinForgeText 'nenhuma mudança foi desfeita') }) -Title $title
        }
        elseif ($results.Count -eq 1) {
            $final = New-WinForgeResult -Kind Warning -Detail (Get-WinForgeText '{0}; a mudança continua na lista para tentar de novo' "$($partial[0].Detail)") -Title $title -Data $data
        }
        else {
            $final = New-WinForgeResult -Kind Warning -Detail (Get-WinForgeText '{0} de {1} não foram desfeitas por completo' "$($failed.Count + $partial.Count)" "$($results.Count)") -Title $title -Data $data
        }

        # Um ajuste desfeito que só aparece com o Explorador reiniciado (a barra de tarefas, o menu do clique direito): uma
        # pergunta só, no fim, como em Ajustes do Windows. Um Explorador que não reinicia é uma ressalva: o ajuste já voltou.
        $explorer = @($results | Where-Object { Test-WinForgeResultFlag -Result $_ -Name "RestartExplorer" })

        if ($explorer.Count -gt 0) {
            Write-Host ""
            $question = $(if ($explorer.Count -eq 1) { (Get-WinForgeText 'Reiniciar o Explorador de Arquivos agora para ver a mudança?') } else { (Get-WinForgeText 'Reiniciar o Explorador de Arquivos agora para ver as mudanças?') })
            $restart = Request-WinForgeExplorerRestart -Question $question -Many:($explorer.Count -gt 1)

            if ($restart -eq "Failed" -and $final.Kind -eq "Ok") {
                $final = New-WinForgeResult -Kind Warning -Detail (Get-WinForgeText 'o Explorador não reiniciou') -Title $title -Data $data
            }
        }
    }
    catch {
        Write-WinForgeStatus -Type Error -Message (Get-WinForgeText 'Não foi possível ler o histórico: {0}' "$($_.Exception.Message)")
        $final = New-WinForgeResult -Kind Failed -Detail $_.Exception.Message -Title $title
    }

    Exit-WinForgeAction -Result $final
}


Export-ModuleMember -Function *
