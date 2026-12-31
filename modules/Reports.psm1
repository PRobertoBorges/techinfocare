# SPDX-License-Identifier: GPL-3.0-only
# Copyright (C) 2026 Guilherme Henn

# Relatórios HTML e texto do estado do PC.



# ---------------------------------------------------------------------------
# Privacidade do relatório e do pacote de suporte (TechInfoCare 4, Fase 2, lote 9)
# ---------------------------------------------------------------------------
# Relatório e pacote são feitos para mandar a outra pessoa: por padrão, o que identifica a pessoa, o PC ou a rede
# sai mascarado. Incluir uma categoria é escolha explícita, categoria a categoria, registrada em
# logs\privacidade.log (só os nomes das categorias, nunca os valores). Senha e chave não são categoria: nunca
# entram, nem no relatório local completo. No perfil Servidor a escolha nem é oferecida: tudo mascarado.

function Get-WinForgeReportPrivacyCategories {
    # As categorias que a pessoa pode incluir de propósito. Fora da lista, nada pessoal entra.
    return @(
        @{ Key = "Identidade"; Label = (Get-WinForgeText 'Nome do usuário e do PC'); Description = (Get-WinForgeText 'Quem usa e como o computador se chama') },
        @{ Key = "Caminhos"; Label = (Get-WinForgeText 'Caminhos de pastas'); Description = (Get-WinForgeText 'Pastas do usuário e de rede, como aparecem nos logs') },
        @{ Key = "Rede"; Label = (Get-WinForgeText 'Rede (IP, MAC e nome do Wi-Fi)'); Description = (Get-WinForgeText 'Endereços da rede e o nome da rede Wi-Fi') },
        @{ Key = "Seriais"; Label = (Get-WinForgeText 'Números de série'); Description = (Get-WinForgeText 'Serial do equipamento e dos discos, quando aparece') },
        @{ Key = "Contato"; Label = (Get-WinForgeText 'E-mails'); Description = (Get-WinForgeText 'Endereços de e-mail que apareçam no texto') }
    )
}


function ConvertTo-WinForgePrivacyChoice {
    # Normaliza a escolha: só categorias conhecidas contam; o resto é ignorado (nunca vira inclusão).
    param ([AllowEmptyCollection()][string[]]$Include = @())

    $known = @((Get-WinForgeReportPrivacyCategories) | ForEach-Object { $_.Key })
    $choice = @{}
    foreach ($key in $known) { $choice[$key] = $false }
    foreach ($item in @($Include)) {
        $match = @($known | Where-Object { $_ -ieq ([string]$item).Trim() }) | Select-Object -First 1
        if ($match) { $choice[$match] = $true }
    }
    return $choice
}


function Resolve-WinForgeReportPrivacy {
    <#
    A decisão final de privacidade, num lugar só: Casa/Tecnico incluem só o que foi escolhido (ou tudo, no
    relatório local completo pedido de propósito); Servidor força tudo mascarado, mesmo com -LocalComplete ou
    categorias pedidas — servidor gera relatório somente leitura com mascaramento reforçado.
    #>
    param (
        [AllowEmptyCollection()][string[]]$Include = @(),
        [switch]$LocalComplete
    )

    $profile = Get-WinForgeProfile
    $categories = Get-WinForgeReportPrivacyCategories

    if ($profile -eq "Servidor") {
        return [PSCustomObject]@{
            Profile  = $profile
            Include  = @()
            Choice   = (ConvertTo-WinForgePrivacyChoice -Include @())
            Forced   = $true
            Complete = $false
        }
    }

    $wanted = $(if ($LocalComplete) { @($categories | ForEach-Object { $_.Key }) } else { @($Include) })
    $choice = ConvertTo-WinForgePrivacyChoice -Include $wanted
    $included = @($categories | Where-Object { $choice[$_.Key] } | ForEach-Object { $_.Key })

    return [PSCustomObject]@{
        Profile  = $profile
        Include  = $included
        Choice   = $choice
        Forced   = $false
        Complete = [bool]($included.Count -eq $categories.Count)
    }
}


function Write-WinForgePrivacyLog {
    # Registra a escolha (categorias incluídas, perfil, artefato) em logs\privacidade.log. Nunca grava valor pessoal.
    param (
        [Parameter(Mandatory)][string]$Artifact,
        [Parameter(Mandatory)]$Privacy
    )

    try {
        $directory = Join-Path (Get-WinForgeDataPath) "logs"
        if (-not (Test-Path -LiteralPath $directory)) { [void](New-Item -Path $directory -ItemType Directory -Force) }
        $included = $(if (@($Privacy.Include).Count -gt 0) { @($Privacy.Include) -join "," } else { "nenhuma" })
        $line = "$((Get-Date).ToString('yyyy-MM-dd HH:mm:ss', [System.Globalization.CultureInfo]::InvariantCulture)) artefato=$Artifact perfil=$($Privacy.Profile) incluidas=$included forcado=$([bool]$Privacy.Forced) completo=$([bool]$Privacy.Complete)"
        Add-Content -LiteralPath (Join-Path $directory "privacidade.log") -Value $line -Encoding UTF8
    }
    catch {
        Write-Verbose "Privacidade: log não gravado: $($_.Exception.Message)"
    }
}


function Protect-WinForgeReportText {
    <#
    Mascara um texto que vai sair da máquina. Segredos (senha, chave do BitLocker, keyMaterial do Wi-Fi, token,
    credencial em URL) são mascarados sempre, sem categoria que os libere. O resto depende da escolha: sem
    incluir a categoria, usuário/PC, caminhos, IP/MAC/SSID, seriais e e-mails viram marcadores.
    #>
    param (
        [AllowEmptyString()][AllowNull()][string]$Text,
        [AllowEmptyCollection()][string[]]$Include = @(),
        [AllowEmptyString()][string]$UserName = "",
        [AllowEmptyString()][string]$ComputerName = ""
    )

    if ([string]::IsNullOrEmpty($Text)) { return [string]$Text }

    $choice = ConvertTo-WinForgePrivacyChoice -Include $Include
    $hidden = "<" + (Get-WinForgeText 'oculto') + ">"
    $result = $Text

    # --- Segredos: sempre, sem exceção -------------------------------------------------
    $result = [regex]::Replace($result, '(?is)(<keyMaterial>).*?(</keyMaterial>)', ('$1' + $hidden + '$2'))
    $result = [regex]::Replace($result, '\b\d{6}(?:-\d{6}){7}\b', $hidden)
    $result = [regex]::Replace($result, '(?i)(://)[^/\s:@]+:[^/\s@]+@', ('$1' + $hidden + '@'))
    $result = [regex]::Replace($result, '(?i)\b(authorization\s*[:=]\s*(?:bearer|basic)\s+)\S+', ('$1' + $hidden))
    $result = [regex]::Replace($result, '(?i)\b(senha|password|passwd|pwd|chave de recuperação|recovery key|token|api[_-]?key|secret)(\s*[:=]\s*|\s+)([^\s,;]+)', ('$1$2' + $hidden))

    # --- Contato ----------------------------------------------------------------------
    if (-not $choice["Contato"]) {
        $result = [regex]::Replace($result, '\b[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}\b', ("<" + (Get-WinForgeText 'e-mail oculto') + ">"))
    }

    # --- Rede -------------------------------------------------------------------------
    if (-not $choice["Rede"]) {
        $result = [regex]::Replace($result, '\b(?:[0-9A-Fa-f]{2}[:-]){5}[0-9A-Fa-f]{2}\b', ("<" + (Get-WinForgeText 'MAC oculto') + ">"))
        $ipHidden = "<" + (Get-WinForgeText 'IP oculto') + ">"
        $result = [regex]::Replace($result, '\b\d{1,3}(?:\.\d{1,3}){3}\b', {
                param ($match)
                $parts = $match.Value -split '\.'
                foreach ($part in $parts) { if ([int]$part -gt 255) { return $match.Value } }
                return $ipHidden
            })
        $result = [regex]::Replace($result, '(?<![0-9A-Fa-f:])(?:[0-9A-Fa-f]{1,4}:){7}[0-9A-Fa-f]{1,4}(?![0-9A-Fa-f:])', $ipHidden)
        $result = [regex]::Replace($result, '(?<![0-9A-Fa-f:])(?:[0-9A-Fa-f]{1,4}:){1,7}:(?:[0-9A-Fa-f]{1,4}:)*[0-9A-Fa-f]{1,4}(?![0-9A-Fa-f:])', $ipHidden)
        $result = [regex]::Replace($result, '(?i)\b(SSID\s*[:=]\s*)\S+', ('$1<' + (Get-WinForgeText 'rede oculta') + '>'))
        $result = [regex]::Replace($result, '(?im)^(\s*(?:Rede Wi-Fi|Nome da rede)\s*[:=]\s*).+$', ('$1<' + (Get-WinForgeText 'rede oculta') + '>'))
        $result = [regex]::Replace($result, '(?i)("(?:SSID|Ssid)"\s*:\s*")[^"]*(")', ('$1<' + (Get-WinForgeText 'rede oculta') + '>$2'))
    }

    # --- Seriais ----------------------------------------------------------------------
    if (-not $choice["Seriais"]) {
        $result = [regex]::Replace($result, '(?im)^(\s*(?:Serial|Número de série|Numero de serie|Service Tag|Serial Number)\s*[:=]\s*)\S+', ('$1<' + (Get-WinForgeText 'serial oculto') + '>'))
        $result = [regex]::Replace($result, '(?i)("(?:SerialNumber|Serial|ServiceTag)"\s*:\s*")[^"]*(")', ('$1<' + (Get-WinForgeText 'serial oculto') + '>$2'))
    }

    # --- Caminhos ---------------------------------------------------------------------
    if (-not $choice["Caminhos"]) {
        $pathHidden = "<" + (Get-WinForgeText 'caminho') + ">"
        $result = [regex]::Replace($result, '\\\\[^\s\\"]+\\[^\s"]+', $pathHidden)
        $result = [regex]::Replace($result, '[A-Za-z]:\\(?:[^\s\\/:*?"<>|]+\\)*[^\s\\/:*?"<>|]*', {
                param ($match)
                $leaf = ($match.Value -split '\\')[-1]
                if ($leaf -and $leaf -match '\.') { return "$pathHidden\$leaf" }
                return $pathHidden
            })
    }
    # A pasta do usuário perde o nome da conta mesmo quando os caminhos entram (identidade é outra escolha).
    if (-not $choice["Identidade"]) {
        $result = [regex]::Replace($result, '(?i)([A-Za-z]:\\Users\\)[^\\/\s"]+', ('$1<' + (Get-WinForgeText 'usuário') + '>'))
    }

    # --- Identidade -------------------------------------------------------------------
    if (-not $choice["Identidade"]) {
        # Rótulo explícito de usuário/PC, mesmo de outra conta que não a atual.
        $result = [regex]::Replace($result, '(?im)^(\s*(?:Usuário|Usuario|User|Computador|Computer|Nome do PC)\s*[:=]\s*)\S+', ('$1<' + (Get-WinForgeText 'oculto') + '>'))
        $result = [regex]::Replace($result, '(?i)("(?:User|UserName|Computer|ComputerName)"\s*:\s*")[^"]*(")', ('$1<' + (Get-WinForgeText 'oculto') + '>$2'))
        $names = @()
        if (-not [string]::IsNullOrWhiteSpace($UserName)) { $names += $UserName.Trim() }
        else { try { $names += (Get-WinForgeUserName) } catch { Write-Verbose "Privacidade: usuário não lido" } }
        if (-not [string]::IsNullOrWhiteSpace($ComputerName)) { $names += $ComputerName.Trim() }
        else { try { $names += (Get-WinForgeComputerName) } catch { Write-Verbose "Privacidade: PC não lido" } }

        foreach ($name in @($names | Where-Object { $_ -and $_.Length -ge 3 -and $_ -notin @("SYSTEM", "System") } | Select-Object -Unique)) {
            $escaped = [regex]::Escape([string]$name)
            $result = [regex]::Replace($result, "(?i)(?<![A-Za-z0-9_.-])$escaped(?![A-Za-z0-9_.-])", ("<" + (Get-WinForgeText 'oculto') + ">"))
        }
    }

    return $result
}


function Protect-WinForgeReportSections {
    # Aplica a escolha às seções do relatório (cópia nova; a coleta original não muda). Item marcado com
    # Privacy = categoria (nome do usuário/PC) vira "(oculto)" sem a inclusão; o resto passa pelo mascaramento.
    param (
        [Parameter(Mandatory)][AllowEmptyCollection()][object[]]$Sections,
        [Parameter(Mandatory)]$Privacy
    )

    $protected = @()
    foreach ($section in $Sections) {
        $items = @()
        foreach ($item in @($section.Items)) {
            $copy = @{ Label = [string]$item.Label; Value = [string]$item.Value }
            if ($item -is [System.Collections.IDictionary] -and $item.Contains("Level")) { $copy["Level"] = $item["Level"] }
            elseif ($null -ne $item.PSObject.Properties["Level"]) { $copy["Level"] = $item.Level }

            $category = ""
            if ($item -is [System.Collections.IDictionary] -and $item.Contains("Privacy")) { $category = [string]$item["Privacy"] }
            elseif ($null -ne $item.PSObject.Properties["Privacy"]) { $category = [string]$item.Privacy }

            if ($category -and -not $Privacy.Choice[$category]) {
                $copy.Value = "(" + (Get-WinForgeText 'oculto') + ")"
            }
            else {
                $copy.Label = Protect-WinForgeReportText -Text $copy.Label -Include $Privacy.Include
                $copy.Value = Protect-WinForgeReportText -Text $copy.Value -Include $Privacy.Include
            }
            $items += $copy
        }
        $protected += @{ Title = [string]$section.Title; Items = $items; Columns = [bool]$section.Columns }
    }
    return $protected
}


function Get-WinForgePrivacyNote {
    # A linha que vai no relatório e na tela: o que foi ocultado, ou o aviso do relatório completo.
    param ([Parameter(Mandatory)]$Privacy)

    if ($Privacy.Complete) {
        return (Get-WinForgeText 'Relatório local completo: traz nome do usuário e do PC, caminhos, rede, seriais e e-mails. Confira antes de enviar a alguém. Senhas e chaves nunca entram.')
    }
    if (@($Privacy.Include).Count -eq 0) {
        return (Get-WinForgeText 'Dados pessoais ocultos: nome do usuário e do PC, caminhos, rede, seriais e e-mails não vão neste arquivo. Senhas e chaves nunca entram.')
    }
    $labels = @((Get-WinForgeReportPrivacyCategories) | Where-Object { $Privacy.Choice[$_.Key] } | ForEach-Object { $_.Label })
    return (Get-WinForgeText 'Incluído por escolha sua: {0}. O resto dos dados pessoais foi ocultado. Senhas e chaves nunca entram.' "$($labels -join ', ')")
}


function Read-WinForgePrivacyChoice {
    <#
    Pergunta o que pode entrar, categoria a categoria, tudo desmarcado: ENTER/desmarcar tudo é o padrão seguro
    (nada pessoal). Cancelar devolve $null e quem chama não gera nada. No Servidor não pergunta: devolve a
    escolha vazia forçada. Devolve o objeto de Resolve-WinForgeReportPrivacy.
    #>
    param ([Parameter(Mandatory)][string]$What)

    if ((Get-WinForgeProfile) -eq "Servidor") {
        Write-WinForgeStatus -Type Info -Message (Get-WinForgeText 'Perfil Servidor: {0} sai com os dados pessoais ocultos, sem escolha de incluir.' "$What")
        return (Resolve-WinForgeReportPrivacy)
    }

    $options = @((Get-WinForgeReportPrivacyCategories) | ForEach-Object {
            @{ Key = $_.Key; Label = $_.Label; Description = $_.Description; Selected = $false }
        })
    $picked = Read-WinForgeMultiSelect -Message (Get-WinForgeText 'O que pode entrar em {0}? Nada marcado = dados pessoais ocultos (recomendado para enviar).' "$What") `
        -Options $options -NoSelectAll -AllowNone `
        -ConfirmLabel (Get-WinForgeText 'Continuar') -CancelLabel (Get-WinForgeText 'Cancelar')

    if ($null -eq $picked) { return $null }
    return (Resolve-WinForgeReportPrivacy -Include @($picked))
}


# ---------------------------------------------------------------------------
# Seções
# ---------------------------------------------------------------------------

function Get-WinForgeReportSystemItems {
    $os = Get-WinForgeCimOrNull -ClassName "Win32_OperatingSystem" | Select-Object -First 1

    $system = Get-WinForgeCimOrNull -ClassName "Win32_ComputerSystem" | Select-Object -First 1

    # Como o Windows os conhece, e não pelas variáveis, que um programa da conta troca: o relatório vai a outra pessoa.
    @{ Label = (Get-WinForgeText 'Computador'); Value = (Get-WinForgeComputerName); Privacy = "Identidade" }
    @{ Label = (Get-WinForgeText 'Usuário'); Value = (Get-WinForgeUserName); Privacy = "Identidade" }

    # Fabricante e modelo do PC, como em Sobre este PC: é o que um técnico pergunta primeiro (drivers, BIOS, garantia).
    $machine = Get-WinForgeMachineModelText -System $system

    if ($machine) { @{ Label = (Get-WinForgeText 'Fabricante e modelo'); Value = $machine } }

    if ($os) {
        # O mesmo texto do cartão Windows da tela inicial: "Windows 11 Pro 24H2 (build 26100)".
        $build = [int](Get-WinForgeJsonValue -Object $os -Name "BuildNumber" -Default 0)
        $windows = Get-WinForgeWindowsName -Caption ([string](Get-WinForgeJsonValue -Object $os -Name "Caption" -Default "")) -Build $build
        $version = Get-WinForgeWindowsDisplayVersion

        if ($version) { $windows += " $version" }
        if ($build -gt 0) { $windows += (Get-WinForgeText ' (build {0})' "$build") }

        @{ Label = (Get-WinForgeText 'Sistema operacional'); Value = $windows.Trim() }
        @{ Label = (Get-WinForgeText 'Tempo ligado'); Value = (Get-WinForgeUptimeText -LastBootTime $os.LastBootUpTime) }
    }
    else {
        @{ Label = (Get-WinForgeText 'Sistema operacional'); Value = (Get-WinForgeText 'Não foi possível ler') }
    }

    # O veredito da tela Suporte do Windows: num laudo, "este Windows ainda recebe correções?" é a primeira pergunta.
    try {
        $support = Get-WinForgeWindowsSupportStatus
        @{ Label = (Get-WinForgeText 'Suporte do Windows'); Value = $(if ($support.Text) { [string]$support.Text } else { (Get-WinForgeText 'Não foi possível conferir') }) }
    }
    catch {
        @{ Label = (Get-WinForgeText 'Suporte do Windows'); Value = (Get-WinForgeText 'Não foi possível conferir') }
    }

    # A ativação, como em Sobre este PC: é a pergunta seguinte de quem recebe o laudo.
    @{ Label = (Get-WinForgeText 'Ativação do Windows'); Value = (Get-WinForgeWindowsActivationText -State (Get-WinForgeWindowsActivation)) }

    # O mesmo veredito das telas: só os sinais fortes dizem "sim". Os fracos (arquivos esperando substituição) aparecem
    # em muitos PCs sem que o reinício seja necessário, e sozinhos não viram motivo.
    $pending = @(Get-WinForgePendingReboot)
    $strong = @($pending | Where-Object { $_.Strong })
    $rebootText = $(
        if ($strong.Count -gt 0) { ($strong | ForEach-Object { $_.Reason }) -join "; " }
        elseif ($pending.Count -gt 0) { (Get-WinForgeText 'Não (só sinais que aparecem em quase todo PC; reiniciar não é obrigatório)') }
        else { (Get-WinForgeText 'Não') }
    )
    @{ Label = (Get-WinForgeText 'Reinício pendente'); Value = $rebootText }
}


function Get-WinForgeReportHardwareItems {
    $items = @()
    $cpu = Get-WinForgeCimOrNull -ClassName "Win32_Processor" | Select-Object -First 1
    $memory = @(Get-WinForgeCimOrNull -ClassName "Win32_PhysicalMemory")
    $board = Get-WinForgeCimOrNull -ClassName "Win32_BaseBoard" | Select-Object -First 1
    $bios = Get-WinForgeCimOrNull -ClassName "Win32_BIOS" | Select-Object -First 1

    if ($cpu) {
        $items += @{ Label = (Get-WinForgeText 'Processador'); Value = ([string]$cpu.Name).Trim() }
    }

    if ($memory.Count -gt 0) {
        $totalRam = Format-WinForgeBytes -Bytes (($memory | Measure-Object -Property Capacity -Sum).Sum) -ZeroText "?"
        $memoryType = Convert-WinForgeMemoryType -Type ([int]($memory | Select-Object -First 1).SMBIOSMemoryType)
        $modules = Get-WinForgeMemoryModulesText -Modules $memory
        $items += @{ Label = (Get-WinForgeText 'Memória'); Value = "$totalRam $memoryType$(if ($modules) { " ($modules)" })" }
    }

    if ($board) {
        $items += @{ Label = (Get-WinForgeText 'Placa-mãe'); Value = "$($board.Manufacturer) $($board.Product)".Trim() }
    }

    if ($bios) {
        $items += @{ Label = "BIOS"; Value = $bios.SMBIOSBIOSVersion }
    }

    foreach ($gpu in @(Get-WinForgeCimOrNull -ClassName "Win32_VideoController" | Where-Object { -not [string]::IsNullOrWhiteSpace($_.Name) -and $_.Name -notmatch "Microsoft Basic|Remote|Parsec" })) {
        $items += @{ Label = (Get-WinForgeText 'Vídeo'); Value = ([string]$gpu.Name).Trim() }
    }

    if ($items.Count -eq 0) {
        $items += @{ Label = (Get-WinForgeText 'Hardware'); Value = (Get-WinForgeText 'Não foi possível ler') }
    }

    return $items
}


function Get-WinForgeReportDiskItems {
    $items = @()

    # As mesmas frases das telas Discos e espaço livre e Saúde dos discos. Uma leitura vazia vira uma linha que diz isso:
    # sem ela, o relatório pareceria de um PC sem disco.
    $summary = @(Get-WinForgeDiskSummary)
    $healthList = @(Get-WinForgeDiskHealth)

    if ($summary.Count -eq 0) { $items += @{ Label = (Get-WinForgeText 'Unidades'); Value = (Get-WinForgeText 'Não foi possível ler') } }

    foreach ($disk in $summary) {
        $items += @{ Label = $disk.Unidade; Value = (Get-WinForgeDiskSummaryText -Disk $disk) }
    }

    if ($healthList.Count -eq 0) { $items += @{ Label = (Get-WinForgeText 'Saúde dos discos'); Value = (Get-WinForgeText 'Não foi possível ler (em alguns PCs, requer Administrador)') } }

    foreach ($health in $healthList) {
        $status = Get-WinForgeDiskHealthStatusText -Status $health.HealthStatus
        if ($status -eq (Get-WinForgeText 'Desconhecido')) { $status = (Get-WinForgeText 'Estado desconhecido') }

        $text = if ($health.Notes.Count -gt 0) { (Get-WinForgeText '{0}. Alertas: {1}' "$status" "$($health.Notes -join '; ')") }
        elseif ($health.CountersAvailable) { (Get-WinForgeText '{0}, sem alertas' "$status") }
        elseif ([bool](Get-WinForgeJsonValue -Object $health -Name "CountersTimedOut" -Default $false)) { (Get-WinForgeText '{0}; os contadores não vieram (o Windows não respondeu a tempo)' "$status") }
        else { (Get-WinForgeText '{0}, sem contadores de confiabilidade' "$status") }
        $drives = @(Get-WinForgeJsonValue -Object $health -Name "Drives" -Default @())
        $items += @{ Label = (Get-WinForgeText 'Saúde: {0}{1}' "$($health.Name)" "$(if ($drives.Count -gt 0) { " ($($drives -join ', '))" })"); Value = $text }
    }

    return $items
}


function Get-WinForgeReportTweakItems {
    $items = @()
    $overview = @(Get-WinForgeTweakOverview)

    # Elevado com outra conta, o estado de um ajuste do perfil do usuário seria o do perfil dessa conta: como na página
    # e no menu de texto, a linha diz "Outra conta", e uma linha no alto da seção diz por quê.
    if (@($overview | Where-Object { [bool](Get-WinForgeJsonValue -Object $_ -Name "OtherAccount" -Default $false) }).Count -gt 0) {
        $user = [string](Get-WinForgeJsonValue -Object (Get-WinForgeSessionInfo) -Name "User" -Default "")
        $items += @{ Label = (Get-WinForgeText 'Outra conta'); Value = (Get-WinForgeText '{0}: os ajustes do perfil do usuário ficam de fora' "$user"); Privacy = "Identidade" }
    }

    foreach ($tweak in $overview) {
        # Como na janela: o recurso do Windows e se ele está ativado ou desativado agora.
        if ([bool](Get-WinForgeJsonValue -Object $tweak -Name "OtherAccount" -Default $false)) {
            $items += @{ Label = $tweak.Name; Value = (Get-WinForgeText 'Outra conta') }
            continue
        }

        $items += @{ Label = $tweak.Name; Value = (Get-WinForgeTweakSwitchState -Status $tweak.Status -Inverted ([bool]$tweak.Inverted)).Caption }
    }

    return $items
}


function Get-WinForgeReportEventItems {
    $items = @()
    $summary = @(ConvertTo-WinForgeEventSummary -Events @(Get-WinForgeRecentCriticalEvents -Days 7) -Top 10)

    if ($summary.Count -eq 0) {
        $items += @{ Label = (Get-WinForgeText 'Últimos 7 dias'); Value = (Get-WinForgeText 'Nenhum evento crítico ou de erro') }
    }

    foreach ($entry in $summary) {
        $value = Format-WinForgeEventOccurrences -Entry $entry
        if ($entry.Hint) { $value += " · $($entry.Hint)" }
        $items += @{ Label = (Get-WinForgeText '{0} (ID {1})' "$(Get-WinForgeEventProviderText -Provider $entry.Provider)" "$($entry.Id)"); Value = $value }
    }

    return $items
}


function Get-WinForgeReportStabilityItems {
    # As telas azuis dos últimos 90 dias e o último teste de memória, como em Diagnóstico > Telas azuis e Teste de memória.
    $items = @()
    $label = (Get-WinForgeText 'Telas azuis (90 dias)')

    try {
        $screens = @(Get-WinForgeBlueScreens -Days 90)

        if ($screens.Count -eq 0) {
            $items += @{ Label = $label; Value = (Get-WinForgeText 'Nenhuma') }
        }
        else {
            $about = Get-WinForgeBugCheckCauseText -Cause (Get-WinForgeBlueScreenMainCause -Screens $screens).Cause
            $latest = $screens[0]
            $code = "0x{0:X8}" -f [uint32]$latest.Code
            $count = Format-WinForgeCount -Count $screens.Count -One (Get-WinForgeText 'tela azul') -Many (Get-WinForgeText 'telas azuis')

            $items += @{ Label = $label; Value = (Get-WinForgeText '{0}; causa mais provável: {1}' "$count" "$($about.Cause)") }
            $items += @{ Label = (Get-WinForgeText 'A mais recente'); Value = (Get-WinForgeText '{0} ({1})' "$(Format-WinForgeDateTime -When $latest.When)" "$(if ($latest.Info.Name) { "$code $($latest.Info.Name)" } else { $code })") }
        }
    }
    catch {
        $items += @{ Label = $label; Value = (Get-WinForgeText 'Não foi possível ler') }
    }

    try {
        $memory = Get-WinForgeMemoryTestResult
        $value = $(if ($null -eq $memory) { (Get-WinForgeText 'Nenhum no último ano') }
            elseif ($memory.Errors) { (Get-WinForgeText '{0}: {1}' "$(Format-WinForgeDateTime -When $memory.When)" "$(Get-WinForgeText 'encontrou erros na memória')") }
            else { (Get-WinForgeText '{0}: {1}' "$(Format-WinForgeDateTime -When $memory.When)" "$(Get-WinForgeText 'nenhum erro')") })

        $items += @{ Label = (Get-WinForgeText 'Último teste de memória'); Value = $value }
    }
    catch {
        Write-Verbose "Teste de memória: $($_.Exception.Message)"
    }

    return $items
}


function Get-WinForgeReportBatteryItems {
    $items = @()
    $info = Get-WinForgeBatteryInfo

    if (-not $info.Present) {
        return @(@{ Label = (Get-WinForgeText 'Bateria'); Value = (Get-WinForgeText 'Nenhuma bateria encontrada') })
    }

    $now = @()
    if ($null -ne $info.State.ChargePercent) { $now += "$($info.State.ChargePercent)%" }
    if ($info.State.State) { $now += $info.State.State }
    if ($now.Count -gt 0) { $items += @{ Label = (Get-WinForgeText 'Agora'); Value = ($now -join ", ") } }

    foreach ($reading in @($info.Readings)) {
        $label = $(if ($reading.Name) { $reading.Name } else { (Get-WinForgeText 'Bateria') })
        $assessment = Get-WinForgeBatteryAssessment -HealthPercent $reading.HealthPercent -Missing $(if ($null -ne $reading.DesignMwh -and $null -eq $reading.FullMwh) { "full" } else { "design" })

        $capacity = @()
        if ($null -ne $reading.FullMwh -and $null -ne $reading.DesignMwh -and -not [bool](Get-WinForgeJsonValue -Object $reading -Name "Relative" -Default $false)) {
            $capacity += (Get-WinForgeText '{0} de {1} de fábrica' "$(Format-WinForgeWattHours -MilliwattHours $reading.FullMwh)" "$(Format-WinForgeWattHours -MilliwattHours $reading.DesignMwh)")
        }
        if ($null -ne $reading.Cycles) { $capacity += (Format-WinForgeCount -Count ([int]$reading.Cycles) -One (Get-WinForgeText 'ciclo') -Many (Get-WinForgeText 'ciclos')) }

        $parts = @($assessment.Text) + @($capacity)
        $items += @{ Label = $label; Value = ($parts -join " | ") }
    }

    if (@($info.Readings).Count -eq 0) {
        $items += @{ Label = (Get-WinForgeText 'Capacidade'); Value = (Get-WinForgeText 'O Windows não informou a capacidade da bateria') }
    }

    return $items
}


function Get-WinForgeReportSecurityItems {
    # Sem a consulta ao Windows Update (a tela a faz à parte): ela vai até o serviço e deixaria o relatório lento.
    $status = Get-WinForgeSecurityStatus
    $antivirus = $status.Antivirus
    $items = @()

    # As mesmas linhas da tela Estado da proteção (sem a última verificação completa); "Situação" vira "Antivírus".
    foreach ($row in @(Get-WinForgeAntivirusRows -Antivirus $antivirus -Threats $status.Threats -Brief)) {
        $items += @{ Label = $(if ($row.Label -eq (Get-WinForgeText 'Situação')) { (Get-WinForgeText 'Antivírus') } else { $row.Label }); Value = $row.Value }
    }

    if ($null -eq $status.Firewall) {
        $items += @{ Label = (Get-WinForgeText 'Firewall'); Value = (Get-WinForgeText 'Não foi possível ler') }
    }
    else {
        $items += @{ Label = (Get-WinForgeText 'Firewall'); Value = ((@($status.Firewall) | ForEach-Object { $product = [string](Get-WinForgeJsonValue -Object $_ -Name "Product" -Default ""); "$(Get-WinForgeFirewallProfileName -Name $_.Name): $(if ($product) { (Get-WinForgeText 'protegido por {0}' "$product") } elseif ($_.Enabled) { (Get-WinForgeText 'ligado') } elseif (-not [bool](Get-WinForgeJsonValue -Object $_ -Name 'Applies' -Default $true)) { (Get-WinForgeText 'desligado (não vale para este PC, que não está num domínio)') } else { (Get-WinForgeText 'desligado') })" }) -join "; ") }
    }

    foreach ($finding in @($status.Findings | Where-Object { $_.Level -eq "Warning" })) {
        $items += @{ Label = (Get-WinForgeText 'Atenção'); Value = $finding.Text; Level = "Warn" }
    }

    return $items
}


function Get-WinForgeReportMaintenanceItems {
    param (
        [Parameter(Mandatory)]
        $Maintenance
    )

    $items = @()

    foreach ($result in @($Maintenance.Results)) {
        $value = [string]$result.Status
        if ($result.PSObject.Properties.Name -contains "Duracao" -and $result.Duracao) { $value += " ($($result.Duracao))" }
        $items += @{ Label = $result.Etapa; Value = $value }
    }

    # Antes e depois (manutenções gravadas por versões antigas não têm as fotos).
    $before = $(if ($null -ne $Maintenance.PSObject.Properties["Before"]) { $Maintenance.Before } else { $null })
    $after = $(if ($null -ne $Maintenance.PSObject.Properties["After"]) { $Maintenance.After } else { $null })

    foreach ($row in @(Get-WinForgeSnapshotComparison -Before $before -After $after)) {
        $items += @{ Label = $row.Label; Value = $row.Text }
    }

    if ($null -ne $after -and $null -ne $Maintenance.PSObject.Properties["StartedAt"]) {
        $span = $after.At - $Maintenance.StartedAt

        if ($span.Ticks -gt 0) {
            $items += @{ Label = (Get-WinForgeText 'Duração'); Value = (Get-WinForgeText '{0} (das {1} às {2})' "$(Format-WinForgeDuration -Span $span)" "$(Format-WinForgeDateTime -When $Maintenance.StartedAt -Pattern 'HH:mm')" "$(Format-WinForgeDateTime -When $after.At -Pattern 'HH:mm')") }
        }
    }

    return $items
}


function New-WinForgeReportSection {
    # Uma seção que falha vira uma linha de aviso: o resto do relatório continua sendo gerado e salvo.
    param (
        [Parameter(Mandatory)]
        [string]$Title,

        [Parameter(Mandatory)]
        [scriptblock]$Build,

        # Uma lista longa de valores curtos: em duas colunas no HTML.
        [switch]$Columns
    )

    try {
        $items = @(& $Build)
    }
    catch {
        $items = @(@{ Label = (Get-WinForgeText 'Não foi possível ler esta seção'); Value = (ConvertTo-WinForgeReadableError -Text ([string]$_.Exception.Message)) })
    }

    return @{ Title = $Title; Items = $items; Columns = [bool]$Columns }
}


function Get-WinForgeReportAttentionItems {
    # O resumo do que pede atenção, no topo do relatório: a nota de saúde do Início e os pontos que descontam dela, para
    # quem vai ajudar ver o problema antes de ler as seções técnicas.
    $status = Get-WinForgeHomeStatus
    $health = $status.Health
    $items = @()

    if (Test-WinForgeHealthKnown -Health $health) {
        $items += @{ Label = (Get-WinForgeText 'Saúde do PC'); Value = (Get-WinForgeText '{0} de 100 ({1})' "$($health.Score)" "$($health.Label)"); Level = [string]$health.Level }
    }
    else {
        $items += @{ Label = (Get-WinForgeText 'Saúde do PC'); Value = (Get-WinForgeText 'Não foi possível avaliar') }
    }

    $issues = @($health.Issues | Where-Object { $null -ne $_ })

    foreach ($issue in $issues) {
        $items += @{ Label = $(if ($issue.Severe) { (Get-WinForgeText 'Grave') } else { (Get-WinForgeText 'Atenção') }); Value = [string]$issue.Text; Level = $(if ($issue.Severe) { "Bad" } else { "Warn" }) }
    }

    if ($issues.Count -eq 0) {
        $items += @{ Label = (Get-WinForgeText 'Pontos de atenção'); Value = (Get-WinForgeText 'Nenhum') }
    }

    $unread = @(Get-WinForgeJsonValue -Object $health -Name "Unread" -Default @())

    if ($unread.Count -gt 0) {
        $items += @{ Label = (Get-WinForgeText 'Não foi possível ler'); Value = ($unread -join ", ") }
    }

    foreach ($notice in @($status.Notices | Where-Object { $null -ne $_ })) {
        $items += @{ Label = (Get-WinForgeText 'Aviso'); Value = [string]$notice.Text }
    }

    return $items
}


function Get-WinForgeReportSections {
    # Do que pede atenção ao que só interessa a quem vai a fundo: a lista dos ajustes, com mais de 50 linhas, vai por último.
    $sections = @()

    $sections += New-WinForgeReportSection -Title (Get-WinForgeText 'Pontos de atenção') -Build { Get-WinForgeReportAttentionItems }
    # A auditoria por faixa de risco (Fase 3, lote 10) logo depois do resumo: quem recebe o relatório vê o
    # grave primeiro. Somente leitura, com o mascaramento do lote 9 sobre a seção inteira.
    $sections += New-WinForgeReportSection -Title (Get-WinForgeText 'Auditoria por faixa de risco') -Build { Get-WinForgeAuditReportItems }
    $sections += New-WinForgeReportSection -Title (Get-WinForgeText 'Sistema') -Build { Get-WinForgeReportSystemItems }
    $sections += New-WinForgeReportSection -Title (Get-WinForgeText 'Hardware') -Build { Get-WinForgeReportHardwareItems }

    if (Test-WinForgeLaptop) {
        $sections += New-WinForgeReportSection -Title (Get-WinForgeText 'Bateria') -Build { Get-WinForgeReportBatteryItems }
    }

    $sections += New-WinForgeReportSection -Title (Get-WinForgeText 'Discos') -Build { Get-WinForgeReportDiskItems }
    $sections += New-WinForgeReportSection -Title (Get-WinForgeText 'Segurança') -Build { Get-WinForgeReportSecurityItems }
    $sections += New-WinForgeReportSection -Title (Get-WinForgeText 'Eventos críticos (7 dias)') -Build { Get-WinForgeReportEventItems }
    $sections += New-WinForgeReportSection -Title (Get-WinForgeText 'Telas azuis e memória') -Build { Get-WinForgeReportStabilityItems }

    $maintenance = Get-WinForgeLastMaintenance

    if ($null -ne $maintenance) {
        $title = (Get-WinForgeText 'Última manutenção')

        # Uma data ilegível no arquivo da manutenção deixa o título sem ela (o motivo no log detalhado).
        try { $title += " ($(Format-WinForgeDateTime -When $maintenance.StartedAt))" } catch { Write-Verbose "Relatório, a data da manutenção: $($_.Exception.Message)" }

        $sections += New-WinForgeReportSection -Title $title -Build { Get-WinForgeReportMaintenanceItems -Maintenance $maintenance }
    }

    $sections += New-WinForgeReportSection -Title (Get-WinForgeText 'Ajustes do Windows e Personalização') -Build { Get-WinForgeReportTweakItems } -Columns

    return @($sections)
}


# ---------------------------------------------------------------------------
# Formatos
# ---------------------------------------------------------------------------

function ConvertTo-WinForgeTextReport {
    param (
        [Parameter(Mandatory)]
        [object[]]$Sections,

        [string]$Build = "",

        [string]$PrivacyNote = ""
    )

    $builder = New-Object System.Text.StringBuilder
    [void]$builder.AppendLine((Get-WinForgeText 'TechInfoCare, da 2HBorges - Relatório (versão {0})' "$Build"))
    [void]$builder.AppendLine((Get-WinForgeText 'Gerado em {0}' "$(Format-WinForgeDateTime -When (Get-Date))"))
    if ($PrivacyNote) { [void]$builder.AppendLine($PrivacyNote) }

    foreach ($section in $Sections) {
        [void]$builder.AppendLine("")
        [void]$builder.AppendLine($section.Title)
        [void]$builder.AppendLine(("-" * $section.Title.Length))

        foreach ($item in $section.Items) {
            [void]$builder.AppendLine(("{0,-34} {1}" -f $item.Label, $item.Value))
        }
    }

    return $builder.ToString()
}


function ConvertTo-WinForgeHtmlReport {
    param (
        [Parameter(Mandatory)]
        [object[]]$Sections,

        [string]$Build = "",

        [string]$PrivacyNote = ""
    )

    $encode = { param($text) [System.Net.WebUtility]::HtmlEncode([string]$text) }
    $builder = New-Object System.Text.StringBuilder

    # O idioma da página é o da interface (o leitor de tela e o tradutor do navegador usam o atributo lang).
    $htmlLanguage = switch (Get-WinForgeLanguage) { "en" { "en" } "es" { "es" } default { "pt-BR" } }
    [void]$builder.AppendLine("<!doctype html><html lang=`"$htmlLanguage`"><head><meta charset=`"utf-8`">")
    [void]$builder.AppendLine("<meta name=`"viewport`" content=`"width=device-width, initial-scale=1`">")
    [void]$builder.AppendLine("<title>$(& $encode (Get-WinForgeText 'TechInfoCare - Relatório'))</title><style>")
    # As cores e os tamanhos da janela do TechInfoCare (GuiDesign.psm1, que este módulo não carrega): no claro e no escuro, a
    # janela, o cartão, o texto, o texto discreto, o contorno (Line já pintado sobre o cartão), o teal da logo 17B e as
    # cores do que está bem, do que pede atenção e do que é grave; a escala do Windows 11 (texto 14/20, título de seção
    # 20/28, título 28/36), com a Segoe UI Variable quando o Windows a tem.
    [void]$builder.AppendLine(":root{--bg:#F5F6F6;--card:#FFFFFF;--text:#1B1E1F;--muted:#525859;--line:#E5E5E5;--accent:#07594E;--ok:#0F7B0F;--warn:#9D5D00;--bad:#C42B1C}")
    [void]$builder.AppendLine("@media (prefers-color-scheme:dark){:root{--bg:#171A1C;--card:#202527;--text:#F1EEE7;--muted:#B6BCBA;--line:#303436;--accent:#2EC4B6;--ok:#95D3AE;--warn:#F2C462;--bad:#FF99A4}}")
    [void]$builder.AppendLine("body{margin:0;background:var(--bg);color:var(--text);font:14px/20px `"Segoe UI Variable Text`",`"Segoe UI`",system-ui,sans-serif}")
    [void]$builder.AppendLine("main{max-width:860px;margin:0 auto;padding:28px 16px}h1,h2{font-family:`"Segoe UI Variable Display`",`"Segoe UI`",system-ui,sans-serif;font-weight:700}")
    [void]$builder.AppendLine("h1{margin:0 0 4px;font-size:28px;line-height:36px;display:flex;align-items:center;gap:10px}h1 svg{height:28px;width:auto;flex:none}")
    [void]$builder.AppendLine(".meta{color:var(--muted);margin-bottom:20px}section{background:var(--card);border:1px solid var(--line);border-radius:8px;padding:16px 20px;margin-bottom:12px}")
    [void]$builder.AppendLine("h2{margin:0 0 8px;font-size:20px;line-height:28px}dl{display:grid;grid-template-columns:minmax(140px,30%) 1fr;gap:4px 16px;margin:0}")
    [void]$builder.AppendLine("dt{color:var(--muted)}dd{margin:0;overflow-wrap:anywhere}.ok,.warn,.bad{font-weight:600}.ok{color:var(--ok)}.warn{color:var(--warn)}.bad{color:var(--bad)}")
    [void]$builder.AppendLine("dl.cols{display:block;columns:2;column-gap:40px}dl.cols div{display:flex;justify-content:space-between;gap:16px;padding:2px 0;break-inside:avoid}dl.cols dd{flex:none;max-width:50%;text-align:right}")
    [void]$builder.AppendLine("@media (max-width:560px){dl{grid-template-columns:1fr}dl.cols{columns:1}}")
    # Impresso, ou salvo em PDF pelo navegador: uma seção não se parte entre duas páginas, e o contorno faz o papel do fundo.
    [void]$builder.AppendLine("@media print{body{background:none}main{max-width:none;padding:0}section{break-inside:avoid}}")
    [void]$builder.AppendLine("</style></head><body><main>")

    # O logotipo 17B Varredura Vital de assets\TechInfoCare.svg, nas cores do relatório.
    $logo = "<svg viewBox=`"0 0 64 64`" aria-hidden=`"true`"><circle cx=`"32`" cy=`"32`" r=`"25`" fill=`"none`" stroke=`"var(--text)`" stroke-width=`"5`"/><circle cx=`"32`" cy=`"32`" r=`"16`" fill=`"none`" stroke=`"var(--text)`" stroke-width=`"3.4`" opacity=`".55`"/><path d=`"M32 32 L49 15 A24 24 0 0 1 56 32 Z`" fill=`"var(--accent)`" opacity=`".30`"/><polyline points=`"35,25 39,25 42,18 46,30 49,25 53,25`" fill=`"none`" stroke=`"var(--accent)`" stroke-width=`"4`" stroke-linecap=`"round`" stroke-linejoin=`"round`"/><circle cx=`"32`" cy=`"32`" r=`"4.6`" fill=`"var(--accent)`"/><circle cx=`"22`" cy=`"42`" r=`"3.6`" fill=`"var(--accent)`"/></svg>"
    [void]$builder.AppendLine("<h1>${logo}TechInfoCare</h1><div class=`"meta`">$(& $encode (Get-WinForgeText 'da 2HBorges · Relatório gerado em {0} · versão {1}' "$(Format-WinForgeDateTime -When (Get-Date))" "$Build"))</div>")
    if ($PrivacyNote) { [void]$builder.AppendLine("<div class=`"meta`">$(& $encode $PrivacyNote)</div>") }

    foreach ($section in $Sections) {
        $wide = [bool]$section.Columns
        [void]$builder.AppendLine("<section><h2>$(& $encode $section.Title)</h2><dl$(if ($wide) { ' class="cols"' })>")

        foreach ($item in $section.Items) {
            # A cor vai no nome do nível ("Grave", "Atenção") ou, na nota de saúde, no valor: o texto diz o mesmo sem ela.
            $class = $(if ([string]$item.Level -in @("Ok", "Warn", "Bad")) { " class=`"$(([string]$item.Level).ToLowerInvariant())`"" } else { "" })
            $onValue = ($item.Label -eq (Get-WinForgeText 'Saúde do PC'))
            $pair = "<dt$(if (-not $onValue) { $class })>$(& $encode $item.Label)</dt><dd$(if ($onValue) { $class })>$(& $encode $item.Value)</dd>"
            [void]$builder.AppendLine($(if ($wide) { "<div>$pair</div>" } else { $pair }))
        }

        [void]$builder.AppendLine("</dl></section>")
    }

    [void]$builder.AppendLine("<footer class=`"meta`">$(& $encode (Get-WinForgeText 'TechInfoCare, da 2HBorges. Baseado no WinForge, de Guilherme Henn, sob a licença GNU GPL v3.'))</footer>")
    [void]$builder.AppendLine("</main></body></html>")
    return $builder.ToString()
}


# ---------------------------------------------------------------------------
# Ações
# ---------------------------------------------------------------------------

function Export-WinForgeReport {
    # Por padrão sai mascarado (pronto para enviar). -IncludeCategories inclui só as categorias escolhidas;
    # -LocalComplete é o relatório local completo, pedido de propósito. Servidor força mascarado sempre.
    param (
        [string]$Directory,

        [AllowEmptyCollection()][string[]]$IncludeCategories = @(),

        [switch]$LocalComplete
    )

    $privacy = Resolve-WinForgeReportPrivacy -Include $IncludeCategories -LocalComplete:$LocalComplete

    if ([string]::IsNullOrWhiteSpace($Directory)) {
        $Directory = Join-Path (Get-WinForgeDataPath) "reports"
    }

    # Um erro de disco aqui (pasta que não pode ser criada, sem permissão, disco cheio) interrompe a exportação: sem o
    # -ErrorAction Stop o Set-Content só escreveria o erro e quem chama diria "relatório salvo" sobre arquivos que não existem.
    if (-not (Test-Path -LiteralPath $Directory -PathType Container)) {
        try {
            [void](New-Item -Path $Directory -ItemType Directory -Force -ErrorAction Stop)
        }
        catch {
            throw (Get-WinForgeText 'não foi possível criar a pasta dos relatórios ({0}): {1}' "$Directory" "$(Get-WinForgeErrorReason -ErrorRecord $_)")
        }
    }

    $own = Enter-WinForgeReadRun

    try { $sections = @(Protect-WinForgeReportSections -Sections @(Get-WinForgeReportSections) -Privacy $privacy) }
    finally { if ($own) { Exit-WinForgeReadRun } }

    Write-WinForgePrivacyLog -Artifact "relatorio" -Privacy $privacy
    $privacyNote = Get-WinForgePrivacyNote -Privacy $privacy

    $build = Get-WinForgeBuild

    # O nome vem do horário de quando a coleta terminou; dois relatórios no mesmo segundo (o segundo clique enquanto o
    # primeiro salvava, ou o agendamento) ganham "-2", "-3": sem isso, um apagaria o outro.
    $stamp = (Get-Date).ToString("yyyyMMdd-HHmmss", [System.Globalization.CultureInfo]::InvariantCulture)
    $base = "techinfocare-relatorio-$stamp"
    $suffix = 1

    while ((Test-Path -LiteralPath (Join-Path $Directory "$base.html")) -or (Test-Path -LiteralPath (Join-Path $Directory "$base.txt"))) {
        $suffix++
        $base = "techinfocare-relatorio-$stamp-$suffix"
    }

    $htmlPath = Join-Path $Directory "$base.html"
    $textPath = Join-Path $Directory "$base.txt"

    try {
        Set-Content -LiteralPath $htmlPath -Value (ConvertTo-WinForgeHtmlReport -Sections $sections -Build $build -PrivacyNote $privacyNote) -Encoding UTF8 -ErrorAction Stop
    }
    catch {
        throw (Get-WinForgeText 'não foi possível gravar o relatório em {0}: {1}' "${Directory}" "$(Get-WinForgeErrorReason -ErrorRecord $_)")
    }

    # O HTML é o relatório; o texto é a cópia para colar num e-mail. Se só ele falhar, o HTML salvo continua valendo.
    $textProblem = ""

    try {
        Set-Content -LiteralPath $textPath -Value (ConvertTo-WinForgeTextReport -Sections $sections -Build $build -PrivacyNote $privacyNote) -Encoding UTF8 -ErrorAction Stop
    }
    catch {
        $textProblem = Get-WinForgeErrorReason -ErrorRecord $_
        $textPath = $null
    }

    return [PSCustomObject]@{ Html = $htmlPath; Text = $textPath; TextProblem = $textProblem; Privacy = $privacy }
}


function Open-WinForgeSavedReport {
    <#
    Pergunta o que fazer com um relatório que acabou de ser salvo (abrir, mostrar na pasta ou nada) e faz. Devolve "" ou,
    quando o Windows recusou, o que não foi possível com o motivo ("abrir o relatório: ..."); a mensagem já apareceu.
    #>
    param ([Parameter(Mandatory)][string]$Path)

    $next = Read-WinForgeChoice -Message (Get-WinForgeText 'O que deseja fazer com o relatório?') -DefaultKey "A" -ShowMenu -TextPrompt (Get-WinForgeText 'Opção (ENTER = abrir)') -Options @(
        @{ Key = "A"; Label = (Get-WinForgeText 'Abrir'); Accent = $true },
        @{ Key = "P"; Label = (Get-WinForgeText 'Mostrar na pasta') },
        @{ Key = "X"; Label = (Get-WinForgeText 'Agora não'); Exit = $true }
    )

    if ($next -notin @("A", "P")) { return "" }

    try {
        # Pelo Explorer, e não direto: com o TechInfoCare como Administrador, o navegador abriria elevado também. O
        # Explorer já está aberto na sessão da pessoa e abre o arquivo no navegador padrão, sem privilégios.
        $arguments = $(if ($next -eq "P") { "/select,`"$Path`"" } else { "`"$Path`"" })
        Start-Process -FilePath (Get-WinForgeExplorerPath) -ArgumentList $arguments -ErrorAction Stop
    }
    catch {
        $what = $(if ($next -eq "P") { (Get-WinForgeText 'mostrar a pasta') } else { (Get-WinForgeText 'abrir o relatório') })
        Write-WinForgeStatus -Type Warning -Message (Get-WinForgeText 'Não foi possível {0}: {1}' "${what}" "$($_.Exception.Message)")
        return "${what}: $($_.Exception.Message)"
    }

    return ""
}


function Invoke-WinForgeReport {
    $title = (Get-WinForgeText 'Exportar relatório')
    Enter-WinForgeAction -Title $title

    $result = $null

    try {
        # A escolha de privacidade vem antes da coleta: nada marcado = mascarado, pronto para enviar.
        # Cancelar não gera arquivo nenhum. Marcar tudo é o relatório local completo e pede um Sim com Não padrão.
        $privacy = Read-WinForgePrivacyChoice -What (Get-WinForgeText 'o relatório')

        if ($null -eq $privacy) {
            Write-WinForgeStatus -Type Info -Message (Get-WinForgeText 'Relatório cancelado: nenhum arquivo foi gerado.')
            Exit-WinForgeAction -Result (New-WinForgeResult -Kind Warning -Detail (Get-WinForgeText 'relatório cancelado na escolha de privacidade'))
            return
        }

        if ($privacy.Complete -and -not (Confirm-WinForgeAction -Message (Get-WinForgeText 'Você marcou tudo: o relatório vai trazer nome do usuário e do PC, caminhos, rede, seriais e e-mails. Gerar assim mesmo?') -DefaultKey "N" -YesLabel (Get-WinForgeText 'Gerar completo') -NoLabel (Get-WinForgeText 'Cancelar'))) {
            Write-WinForgeStatus -Type Info -Message (Get-WinForgeText 'Relatório cancelado: nenhum arquivo foi gerado.')
            Exit-WinForgeAction -Result (New-WinForgeResult -Kind Warning -Detail (Get-WinForgeText 'relatório completo cancelado'))
            return
        }

        # O andamento vai na barra: uma linha "Coletando..." ficaria no resumo depois do fim.
        Write-Progress -Activity $title -Status (Get-WinForgeText 'coletando sistema, discos, eventos e segurança')

        try {
            $report = Export-WinForgeReport -IncludeCategories $privacy.Include
        }
        finally {
            Write-Progress -Activity $title -Completed
        }

        $textProblem = [string](Get-WinForgeJsonValue -Object $report -Name "TextProblem" -Default "")

        Write-Host ""

        if ($textProblem) {
            Write-WinForgeStatus -Type Warning -Message (Get-WinForgeText 'Relatório HTML salvo; a cópia em texto não pôde ser gravada: {0}.' "${textProblem}")
            Write-WinForgeKeyValue -Label "HTML" -Value $report.Html
            $result = New-WinForgeResult -Kind Warning -Detail (Get-WinForgeText 'relatório salvo em HTML; a cópia em texto não pôde ser gravada')
        }
        else {
            Write-WinForgeStatus -Type Success -Passing -Message (Get-WinForgeText 'Relatório salvo.')
            Write-WinForgeKeyValue -Label "HTML" -Value $report.Html
            Write-WinForgeKeyValue -Label (Get-WinForgeText 'Texto') -Value $report.Text
            $result = New-WinForgeResult -Kind Ok -Detail (Get-WinForgeText 'relatório salvo em HTML e em texto')
        }

        Write-Host ""
        Write-WinForgeStatus -Type Info -Message (Get-WinForgePrivacyNote -Privacy $report.Privacy)

        $problem = Open-WinForgeSavedReport -Path $report.Html

        if ($problem) {
            $result = New-WinForgeResult -Kind Warning -Detail (Get-WinForgeText 'relatório salvo, mas não foi possível {0}' "$problem")
        }
    }
    catch {
        Write-Host ""
        Write-WinForgeStatus -Type Error -Message (Get-WinForgeText 'O relatório não foi salvo: {0}.' "$(Get-WinForgeErrorReason -ErrorRecord $_)")
        $result = New-WinForgeResult -Kind Failed -Detail (Get-WinForgeText 'o relatório não foi salvo')
    }

    Exit-WinForgeAction -Result $result
}


# ---------------------------------------------------------------------------
# Laudo em PDF (TechInfoCare 4, lote 18)
# ---------------------------------------------------------------------------
# O laudo é o relatório com cara de documento para entregar: marca, resumo por faixa, achados e
# seções, com a mesma privacidade do lote 9. O PDF sai do HTML de impressão por um navegador Chromium
# já instalado (Edge, Chrome ou Brave, sem baixar nada); sem nenhum, o HTML fica e a tela diz como imprimir.

function Get-WinForgeLaudoFileName {
    # TechInfoCare-laudo-AAAAMMDD-HHMM.pdf (sem extensão quando -Base).
    param (
        [datetime]$When = (Get-Date),
        [switch]$Base
    )

    $stamp = $When.ToString("yyyyMMdd-HHmm", [System.Globalization.CultureInfo]::InvariantCulture)
    if ($Base) { return "TechInfoCare-laudo-$stamp" }
    return "TechInfoCare-laudo-$stamp.pdf"
}


function Get-WinForgeLaudoExtraSections {
    # Seções que o relatório comum não traz: Office e inicialização, quando a coleta responde.
    # Auditoria pro já entra pelos achados (certificados, Defender, portas, firewall, Entra, BitLocker).
    $sections = @()

    if (Get-Command Get-WinForgeOfficeData -ErrorAction SilentlyContinue) {
        $sections += New-WinForgeReportSection -Title (Get-WinForgeText 'Microsoft Office') -Build {
            $assessment = Get-WinForgeOfficeAssessment -Data (Get-WinForgeOfficeData)
            $items = @($assessment.Lines)
            $items += @{ Label = (Get-WinForgeText 'Leitura'); Value = [string]$assessment.Verdict }
            $items
        }
    }

    if (Get-Command Get-WinForgeBootData -ErrorAction SilentlyContinue) {
        try {
            $boot = Get-WinForgeBootData
            if ($null -ne $boot) {
                $assessment = Get-WinForgeBootAssessment -Boots @($boot.Boots) -DiskType ([string]$boot.DiskType)
                if ($assessment.Count -gt 0) {
                    $items = @(
                        @{ Label = (Get-WinForgeText 'Inicializações medidas'); Value = [string]$assessment.Count },
                        @{ Label = (Get-WinForgeText 'Tempo médio de inicialização'); Value = (Get-WinForgeText '{0} s ({1})' "$($assessment.AverageSeconds)" "$($assessment.Verdict)") },
                        @{ Label = (Get-WinForgeText 'Última inicialização'); Value = (Get-WinForgeText '{0} s' "$($assessment.LastSeconds)") },
                        @{ Label = (Get-WinForgeText 'Tendência'); Value = [string]$assessment.Trend }
                    )
                    if ($assessment.DiskType) {
                        $items += @{ Label = (Get-WinForgeText 'Disco do sistema'); Value = [string]$assessment.DiskType }
                    }
                    $sections += @{ Title = (Get-WinForgeText 'Inicialização do Windows'); Items = $items; Columns = $false }
                }
            }
        }
        catch { Write-Verbose "Laudo, inicialização: $($_.Exception.Message)" }
    }

    return @($sections)
}


function Protect-WinForgeLaudoFindings {
    # O mascaramento do lote 9 sobre cada campo do achado (segredo nunca entra, nem no completo).
    param (
        [AllowEmptyCollection()][object[]]$Findings = @(),
        [Parameter(Mandatory)]$Privacy
    )

    $protected = @()
    foreach ($finding in @($Findings)) {
        $protected += [PSCustomObject]@{
            Id             = [string]$finding.Id
            Area           = Protect-WinForgeReportText -Text ([string]$finding.Area) -Include $Privacy.Include
            Title          = Protect-WinForgeReportText -Text ([string]$finding.Title) -Include $Privacy.Include
            Risk           = [string]$finding.Risk
            Evidence       = Protect-WinForgeReportText -Text ([string]$finding.Evidence) -Include $Privacy.Include
            Recommendation = Protect-WinForgeReportText -Text ([string]$finding.Recommendation) -Include $Privacy.Include
        }
    }
    return @($protected)
}


function ConvertTo-WinForgeLaudoHtml {
    # HTML de impressão do laudo: largura total, marca marinho/teal da logo 17B, resumo por faixa,
    # achados do mais grave ao OK e as seções. Serve para o PDF do Edge e para imprimir no navegador.
    param (
        [AllowEmptyCollection()][object[]]$Sections = @(),
        [AllowEmptyCollection()][object[]]$Findings = @(),
        [string]$Build = "",
        [string]$PrivacyNote = "",
        [string]$Profile = "",
        [datetime]$When = (Get-Date)
    )

    $encode = { param($text) [System.Net.WebUtility]::HtmlEncode([string]$text) }
    $builder = New-Object System.Text.StringBuilder
    $htmlLanguage = switch (Get-WinForgeLanguage) { "en" { "en" } "es" { "es" } default { "pt-BR" } }
    $profileLabel = switch ($Profile) {
        "Tecnico"  { Get-WinForgeText 'Técnico' }
        "Servidor" { Get-WinForgeText 'Servidor' }
        "Casa"     { Get-WinForgeText 'Casa' }
        default    { $Profile }
    }

    [void]$builder.AppendLine("<!doctype html><html lang=`"$htmlLanguage`"><head><meta charset=`"utf-8`">")
    [void]$builder.AppendLine("<meta name=`"viewport`" content=`"width=device-width, initial-scale=1`">")
    [void]$builder.AppendLine("<title>$(& $encode (Get-WinForgeText 'TechInfoCare - Laudo'))</title><style>")
    [void]$builder.AppendLine(":root{--navy:#0B2B4B;--teal:#0E9C8C;--text:#1B1E1F;--muted:#525859;--line:#D8DEE2;--ok:#0F7B0F;--warn:#9D5D00;--bad:#C42B1C;--card:#FFFFFF}")
    [void]$builder.AppendLine("*{box-sizing:border-box}body{margin:0;background:#EEF2F4;color:var(--text);font:14px/20px `"Segoe UI Variable Text`",`"Segoe UI`",system-ui,sans-serif}")
    [void]$builder.AppendLine("main{width:100%;max-width:none;margin:0;padding:28px 32px}header{display:flex;align-items:center;gap:14px;border-bottom:4px solid var(--teal);padding-bottom:16px;margin-bottom:18px}")
    [void]$builder.AppendLine("header svg{height:52px;width:auto;flex:none}h1{margin:0;font-size:30px;line-height:36px;color:var(--navy)}h1 small{display:block;font-size:15px;line-height:20px;color:var(--muted);font-weight:600}")
    [void]$builder.AppendLine(".meta{color:var(--muted);margin:2px 0}section{background:var(--card);border:1px solid var(--line);border-radius:8px;padding:16px 20px;margin-bottom:14px}")
    [void]$builder.AppendLine("h2{margin:0 0 10px;font-size:20px;line-height:28px;color:var(--navy)}dl{display:grid;grid-template-columns:minmax(160px,28%) 1fr;gap:4px 16px;margin:0}")
    [void]$builder.AppendLine("dt{color:var(--muted)}dd{margin:0;overflow-wrap:anywhere}.ok,.warn,.bad{font-weight:600}.ok{color:var(--ok)}.warn{color:var(--warn)}.bad{color:var(--bad)}")
    [void]$builder.AppendLine(".resumo{display:flex;flex-wrap:wrap;gap:10px}.faixa{border:1px solid var(--line);border-top:4px solid var(--teal);border-radius:8px;padding:10px 16px;min-width:120px;flex:1}")
    [void]$builder.AppendLine(".faixa b{display:block;font-size:26px;line-height:32px;color:var(--navy)}.faixa.critico,.faixa.alto{border-top-color:var(--bad)}.faixa.medio{border-top-color:var(--warn)}.faixa.ok{border-top-color:var(--ok)}")
    [void]$builder.AppendLine("table{width:100%;border-collapse:collapse}th,td{text-align:left;vertical-align:top;padding:7px 8px;border-bottom:1px solid var(--line)}th{color:var(--navy)}")
    [void]$builder.AppendLine("dl.cols{display:block;columns:2;column-gap:40px}dl.cols div{display:flex;justify-content:space-between;gap:16px;padding:2px 0;break-inside:avoid}dl.cols dd{flex:none;max-width:50%;text-align:right}")
    [void]$builder.AppendLine("footer{color:var(--muted);border-top:1px solid var(--line);padding-top:12px;margin-top:18px}")
    [void]$builder.AppendLine("@page{margin:14mm}@media print{body{background:none}main{padding:0}section{break-inside:avoid-page}header{break-after:avoid}tr{break-inside:avoid}}")
    [void]$builder.AppendLine("@media (max-width:640px){main{padding:18px 14px}dl{grid-template-columns:1fr}dl.cols{columns:1}table{font-size:13px}}")
    [void]$builder.AppendLine("</style></head><body><main>")

    # Logo 17B Varredura Vital (brand/logo), marinho + teal.
    $logo = "<svg viewBox=`"0 0 64 64`" aria-hidden=`"true`"><circle cx=`"32`" cy=`"32`" r=`"25`" fill=`"none`" stroke=`"#0B2B4B`" stroke-width=`"5`"/><circle cx=`"32`" cy=`"32`" r=`"16`" fill=`"none`" stroke=`"#0B2B4B`" stroke-width=`"3.4`" opacity=`".55`"/><path d=`"M32 32 L49 15 A24 24 0 0 1 56 32 Z`" fill=`"#0E9C8C`" opacity=`".30`"/><polyline points=`"35,25 39,25 42,18 46,30 49,25 53,25`" fill=`"none`" stroke=`"#0E9C8C`" stroke-width=`"4`" stroke-linecap=`"round`" stroke-linejoin=`"round`"/><circle cx=`"32`" cy=`"32`" r=`"4.6`" fill=`"#0E9C8C`"/><circle cx=`"22`" cy=`"42`" r=`"3.6`" fill=`"#0E9C8C`"/></svg>"
    [void]$builder.AppendLine("<header>${logo}<div><h1>TechInfoCare<small>$(& $encode (Get-WinForgeText 'da 2HBorges · Laudo de diagnóstico'))</small></h1>")
    [void]$builder.AppendLine("<div class=`"meta`">$(& $encode (Get-WinForgeText 'Gerado em {0} · perfil {1} · versão {2}' "$(Format-WinForgeDateTime -When $When)" "$profileLabel" "$Build"))</div>")
    if ($PrivacyNote) { [void]$builder.AppendLine("<div class=`"meta`">$(& $encode $PrivacyNote)</div>") }
    [void]$builder.AppendLine("</div></header>")

    # Resumo por faixa de risco.
    $summary = Get-WinForgeAuditSummary -Findings @($Findings)
    [void]$builder.AppendLine("<section><h2>$(& $encode (Get-WinForgeText 'Resumo por faixa de risco'))</h2><div class=`"resumo`">")
    foreach ($risk in (Get-WinForgeAuditRiskOrder)) {
        $class = switch ($risk) { "Critico" { "critico" } "Alto" { "alto" } "Medio" { "medio" } "Ok" { "ok" } default { "baixo" } }
        [void]$builder.AppendLine("<div class=`"faixa $class`"><b>$($summary.Counts[$risk])</b>$(& $encode (Get-WinForgeAuditRiskLabel -Risk $risk))</div>")
    }
    [void]$builder.AppendLine("</div></section>")

    # Achados do mais grave ao OK, com evidência e recomendação.
    $order = Get-WinForgeAuditRiskOrder
    $sorted = @($Findings | Sort-Object { $order.IndexOf([string]$_.Risk) })
    [void]$builder.AppendLine("<section><h2>$(& $encode (Get-WinForgeText 'Achados da auditoria'))</h2>")
    if ($sorted.Count -eq 0) {
        [void]$builder.AppendLine("<p>$(& $encode (Get-WinForgeText 'Nenhum achado foi coletado.'))</p>")
    }
    else {
        [void]$builder.AppendLine("<table><thead><tr><th>$(& $encode (Get-WinForgeText 'Faixa'))</th><th>$(& $encode (Get-WinForgeText 'Área'))</th><th>$(& $encode (Get-WinForgeText 'Achado e evidência'))</th><th>$(& $encode (Get-WinForgeText 'Recomendação'))</th></tr></thead><tbody>")
        foreach ($finding in $sorted) {
            $class = switch ([string]$finding.Risk) { "Critico" { "bad" } "Alto" { "bad" } "Medio" { "warn" } "Ok" { "ok" } default { "" } }
            [void]$builder.AppendLine("<tr><td class=`"$class`">$(& $encode (Get-WinForgeAuditRiskLabel -Risk ([string]$finding.Risk)))</td><td>$(& $encode $finding.Area)</td><td><b>$(& $encode $finding.Title)</b><br>$(& $encode $finding.Evidence)</td><td>$(& $encode $finding.Recommendation)</td></tr>")
        }
        [void]$builder.AppendLine("</tbody></table>")
    }
    [void]$builder.AppendLine("</section>")

    foreach ($section in @($Sections)) {
        $wide = [bool]$section.Columns
        [void]$builder.AppendLine("<section><h2>$(& $encode $section.Title)</h2><dl$(if ($wide) { ' class="cols"' })>")
        foreach ($item in @($section.Items)) {
            $class = $(if ([string]$item.Level -in @("Ok", "Warn", "Bad")) { " class=`"$(([string]$item.Level).ToLowerInvariant())`"" } else { "" })
            $pair = "<dt>$(& $encode $item.Label)</dt><dd$class>$(& $encode $item.Value)</dd>"
            [void]$builder.AppendLine($(if ($wide) { "<div>$pair</div>" } else { $pair }))
        }
        [void]$builder.AppendLine("</dl></section>")
    }

    [void]$builder.AppendLine("<footer>$(& $encode (Get-WinForgeText 'TechInfoCare, da 2HBorges · versão {0}. Baseado no WinForge, de Guilherme Henn, sob a licença GNU GPL v3.' "$Build"))</footer>")
    [void]$builder.AppendLine("</main></body></html>")
    return $builder.ToString()
}


function Get-WinForgeLaudoBrowserCandidates {
    # Navegadores Chromium já instalados, na ordem de tentativa. Nada é baixado: só os caminhos
    # padrão de instalação (máquina 64/32 bits e usuário). -Roots existe para os testes fictícios.
    param ([AllowEmptyCollection()][string[]]$Roots = @($env:ProgramFiles, ${env:ProgramFiles(x86)}, $env:LOCALAPPDATA))

    $definitions = @(
        @{ Name = "Microsoft Edge"; Parts = @("Microsoft", "Edge", "Application", "msedge.exe") },
        @{ Name = "Google Chrome"; Parts = @("Google", "Chrome", "Application", "chrome.exe") },
        @{ Name = "Brave"; Parts = @("BraveSoftware", "Brave-Browser", "Application", "brave.exe") }
    )

    $candidates = @()
    foreach ($definition in $definitions) {
        foreach ($root in @($Roots)) {
            if ([string]::IsNullOrWhiteSpace([string]$root)) { continue }
            $path = [string]$root
            foreach ($part in @($definition.Parts)) { $path = [System.IO.Path]::Combine($path, [string]$part) }
            $candidates += [PSCustomObject]@{ Name = [string]$definition.Name; Path = $path }
        }
    }
    return @($candidates)
}


function Find-WinForgeLaudoBrowsers {
    # Os candidatos que existem de verdade, sem repetir caminho e mantendo Edge -> Chrome -> Brave.
    # -Candidates/-PathExists permitem provar a ordem nos testes sem navegador real.
    param (
        [AllowNull()][object[]]$Candidates = $null,
        [scriptblock]$PathExists = { param($Path) Test-Path -LiteralPath $Path -PathType Leaf }
    )

    if ($null -eq $Candidates) { $Candidates = @(Get-WinForgeLaudoBrowserCandidates) }
    $seen = @{}
    $found = @()
    foreach ($candidate in @($Candidates)) {
        $path = [string]$candidate.Path
        if ([string]::IsNullOrWhiteSpace($path)) { continue }
        $key = $path.ToLowerInvariant()
        if ($seen.ContainsKey($key)) { continue }
        $seen[$key] = $true
        if (& $PathExists $path) {
            $found += [PSCustomObject]@{ Name = [string]$candidate.Name; Path = $path }
        }
    }
    return @($found)
}


function Find-WinForgeEdge {
    # Compatibilidade: o Edge continua sendo o primeiro da fila; o comando no PATH é o último recurso.
    $edge = @(Find-WinForgeLaudoBrowsers | Where-Object { $_.Name -eq "Microsoft Edge" }) | Select-Object -First 1
    if ($null -ne $edge) { return [string]$edge.Path }
    $command = Get-Command msedge.exe -ErrorAction SilentlyContinue
    if ($null -ne $command) { return [string]$command.Source }
    return ""
}


function Write-WinForgeLaudoLog {
    # Registro curto da geração do PDF em logs\laudo.log: navegador, resultado e código de saída.
    # Sem caminho do HTML/PDF/perfil, para não guardar nome de usuário ou pasta pessoal no log.
    param ([Parameter(Mandatory)][string]$Message)

    try {
        $directory = Join-Path (Get-WinForgeDataPath) "logs"
        if (-not (Test-Path -LiteralPath $directory)) { [void](New-Item -Path $directory -ItemType Directory -Force) }
        $line = "$((Get-Date).ToString('yyyy-MM-dd HH:mm:ss', [System.Globalization.CultureInfo]::InvariantCulture)) $Message"
        Add-Content -LiteralPath (Join-Path $directory "laudo.log") -Value $line -Encoding UTF8
    }
    catch {
        Write-Verbose "Laudo: log não gravado: $($_.Exception.Message)"
    }
}


function Get-WinForgeLaudoBrowserArguments {
    # Argumentos do Chromium headless num lugar só. Caminhos absolutos e entre aspas; a URL file:///
    # sai escapada pelo Uri (espaço, #, acento), para o navegador abrir exatamente o HTML gerado.
    param (
        [Parameter(Mandatory)][string]$HtmlPath,
        [Parameter(Mandatory)][string]$PdfPath,
        [Parameter(Mandatory)][string]$ProfileDir
    )

    $htmlFullPath = [System.IO.Path]::GetFullPath($HtmlPath)
    $pdfFullPath = [System.IO.Path]::GetFullPath($PdfPath)
    $profileFullPath = [System.IO.Path]::GetFullPath($ProfileDir)
    $uri = ([System.Uri]::new($htmlFullPath)).AbsoluteUri

    return @(
        "--headless=new",
        "--disable-gpu",
        "--no-first-run",
        "--no-default-browser-check",
        "--disable-extensions",
        "--user-data-dir=`"$profileFullPath`"",
        "--print-to-pdf=`"$pdfFullPath`"",
        $uri
    )
}


function ConvertTo-WinForgeLaudoCommandLine {
    # Monta a linha de comando do ProcessStartInfo sem desfazer as aspas de --chave="valor".
    # Argumento comum com espaço/aspas é citado no padrão do Windows; a URL já vem escapada.
    param ([AllowEmptyCollection()][string[]]$Arguments = @())

    $parts = @()
    foreach ($argument in @($Arguments)) {
        $text = [string]$argument
        if ($text -match '^--[^=\s]+="[^"]*"$') {
            $parts += $text
        }
        elseif ($text -match '[\s"]') {
            $escaped = [regex]::Replace($text, '(\\*)"', '$1$1\"')
            $escaped = [regex]::Replace($escaped, '(\\+)$', '$1$1')
            $parts += "`"$escaped`""
        }
        else {
            $parts += $text
        }
    }
    return ($parts -join " ")
}


function Wait-WinForgeLaudoPdfFile {
    # Alguns navegadores devolvem o processo antes de fechar a gravação. Espera um pouco e só aceita
    # PDF com tamanho maior que zero e estável entre duas leituras.
    param (
        [Parameter(Mandatory)][string]$PdfPath,
        [int]$TimeoutMilliseconds = 5000,
        [int]$PollMilliseconds = 250
    )

    $deadline = [System.DateTime]::UtcNow.AddMilliseconds([Math]::Max(0, $TimeoutMilliseconds))
    $lastLength = -1
    while ($true) {
        $length = -1
        try {
            if (Test-Path -LiteralPath $PdfPath -PathType Leaf) {
                $length = [int64](Get-Item -LiteralPath $PdfPath -ErrorAction Stop).Length
            }
        }
        catch { $length = -1 }

        if ($length -gt 0 -and $length -eq $lastLength) { return $true }
        $lastLength = $length
        if ([System.DateTime]::UtcNow -ge $deadline) { return $false }
        Start-Sleep -Milliseconds ([Math]::Max(10, $PollMilliseconds))
    }
}


function Invoke-WinForgeLaudoPdfAttempts {
    # Fila de fallback isolada para teste: tenta na ordem, para no primeiro sucesso e guarda todos
    # os motivos quando ninguém gera o PDF.
    param (
        [AllowEmptyCollection()][object[]]$Browsers = @(),
        [Parameter(Mandatory)][scriptblock]$Attempt
    )

    $problems = @()
    foreach ($browser in @($Browsers)) {
        $result = & $Attempt $browser
        if ($null -ne $result -and [bool]$result.Success) {
            return [PSCustomObject]@{ Success = $true; Browser = $browser; Problems = @($problems) }
        }
        $problem = ""
        if ($null -ne $result) { $problem = [string]$result.Problem }
        if ([string]::IsNullOrWhiteSpace($problem)) {
            $problem = Get-WinForgeText '{0} falhou ao gerar o PDF' "$($browser.Name)"
        }
        $problems += $problem
    }
    return [PSCustomObject]@{ Success = $false; Browser = $null; Problems = @($problems) }
}


function Invoke-WinForgeLaudoBrowserPdf {
    # Uma tentativa num navegador: perfil temporário próprio, processo aguardado, código de saída
    # registrado e PDF conferido com espera curta. Sucesso só com código 0 e arquivo gravado.
    param (
        [Parameter(Mandatory)]$Browser,
        [Parameter(Mandatory)][string]$HtmlPath,
        [Parameter(Mandatory)][string]$PdfPath,
        [int]$TimeoutSeconds = 60,
        [int]$FileWaitSeconds = 5
    )

    $name = [string]$Browser.Name
    $browserPath = [string]$Browser.Path
    $profileDir = Join-Path ([System.IO.Path]::GetTempPath()) ("TechInfoCare-laudo-" + [System.Guid]::NewGuid().ToString("N"))
    $process = $null

    try {
        if (Test-Path -LiteralPath $PdfPath -PathType Leaf) {
            Remove-Item -LiteralPath $PdfPath -Force -ErrorAction Stop
        }
        [void](New-Item -Path $profileDir -ItemType Directory -Force -ErrorAction Stop)

        $arguments = @(Get-WinForgeLaudoBrowserArguments -HtmlPath $HtmlPath -PdfPath $PdfPath -ProfileDir $profileDir)
        $startInfo = New-Object System.Diagnostics.ProcessStartInfo
        $startInfo.FileName = $browserPath
        $startInfo.Arguments = ConvertTo-WinForgeLaudoCommandLine -Arguments $arguments
        $startInfo.UseShellExecute = $false
        $startInfo.CreateNoWindow = $true
        $startInfo.WindowStyle = [System.Diagnostics.ProcessWindowStyle]::Hidden

        $process = [System.Diagnostics.Process]::Start($startInfo)
        if ($null -eq $process) { throw (Get-WinForgeText 'o processo do navegador não iniciou') }

        if (-not $process.WaitForExit([Math]::Max(1, $TimeoutSeconds) * 1000)) {
            $exitCode = "sem-codigo"
            try { $process.Kill() } catch { Write-Verbose "Laudo, ${name}: $($_.Exception.Message)" }
            try {
                if ($process.WaitForExit(5000)) { $exitCode = [string]$process.ExitCode }
            }
            catch { Write-Verbose "Laudo, ${name}: $($_.Exception.Message)" }
            Write-WinForgeLaudoLog -Message "PDF FALHOU navegador=$name motivo=tempo-esgotado codigo-saida=$exitCode"
            return [PSCustomObject]@{
                Success = $false
                Problem = (Get-WinForgeText '{0} demorou demais para gerar o PDF (código de saída {1})' "$name" "$exitCode")
            }
        }

        $process.WaitForExit()
        $exitCode = [int]$process.ExitCode

        if ($exitCode -eq 0 -and (Wait-WinForgeLaudoPdfFile -PdfPath $PdfPath -TimeoutMilliseconds ([Math]::Max(0, $FileWaitSeconds) * 1000))) {
            Write-WinForgeLaudoLog -Message "PDF OK navegador=$name codigo-saida=$exitCode"
            return [PSCustomObject]@{ Success = $true; Problem = "" }
        }

        if ($exitCode -eq 0) {
            $problem = Get-WinForgeText '{0} terminou sem gerar o PDF (código de saída {1})' "$name" "$exitCode"
        }
        else {
            $problem = Get-WinForgeText '{0} falhou ao gerar o PDF (código de saída {1})' "$name" "$exitCode"
            # Dá um instante para um processo filho fechar o arquivo parcial antes de limpar para o próximo.
            [void](Wait-WinForgeLaudoPdfFile -PdfPath $PdfPath -TimeoutMilliseconds 1000)
        }
        Write-WinForgeLaudoLog -Message "PDF FALHOU navegador=$name codigo-saida=$exitCode"
        return [PSCustomObject]@{ Success = $false; Problem = $problem }
    }
    catch {
        $reason = Get-WinForgeErrorReason -ErrorRecord $_
        Write-WinForgeLaudoLog -Message "PDF FALHOU navegador=$name motivo=$reason"
        return [PSCustomObject]@{
            Success = $false
            Problem = (Get-WinForgeText '{0} falhou ao gerar o PDF: {1}' "$name" "$reason")
        }
    }
    finally {
        if ($null -ne $process) {
            try { $process.Dispose() } catch { Write-Verbose "Laudo, ${name}: $($_.Exception.Message)" }
        }
        Remove-Item -LiteralPath $profileDir -Recurse -Force -ErrorAction SilentlyContinue
    }
}


function ConvertTo-WinForgeLaudoPdf {
    # HTML -> PDF pelo primeiro navegador que conseguir: Microsoft Edge, Google Chrome e Brave,
    # nessa ordem, sempre com perfil temporário próprio e limite de tempo. Devolve "" quando o PDF
    # saiu; senão todos os motivos, com código de saída, e quem chama entrega o HTML com orientação.
    # -Browsers/-Attempt são a costura dos testes fictícios; no uso real, a fila é a instalada.
    param (
        [Parameter(Mandatory)][string]$HtmlPath,
        [Parameter(Mandatory)][string]$PdfPath,
        [string]$EdgePath = "",
        [int]$TimeoutSeconds = 60,
        [AllowNull()][object[]]$Browsers = $null,
        [AllowNull()][scriptblock]$Attempt = $null
    )

    if ($null -eq $Browsers) {
        if (-not [string]::IsNullOrWhiteSpace($EdgePath)) {
            $leaf = [System.IO.Path]::GetFileName($EdgePath).ToLowerInvariant()
            $name = switch ($leaf) {
                "msedge.exe" { "Microsoft Edge" }
                "chrome.exe" { "Google Chrome" }
                "brave.exe" { "Brave" }
                default { Get-WinForgeText 'o navegador' }
            }
            if (-not (Test-Path -LiteralPath $EdgePath -PathType Leaf)) {
                Write-WinForgeLaudoLog -Message "PDF FALHOU navegador=$name motivo=nao-encontrado"
                return (Get-WinForgeText '{0} não foi encontrado neste PC' "$name")
            }
            $Browsers = @([PSCustomObject]@{ Name = $name; Path = $EdgePath })
        }
        else {
            $Browsers = @(Find-WinForgeLaudoBrowsers)
        }
    }

    if (@($Browsers).Count -eq 0) {
        Write-WinForgeLaudoLog -Message "PDF FALHOU motivo=nenhum-navegador-compativel"
        return (Get-WinForgeText 'nenhum navegador compatível foi encontrado neste PC (Microsoft Edge, Google Chrome ou Brave)')
    }

    if ($null -eq $Attempt) {
        $Attempt = {
            param($Browser)
            Invoke-WinForgeLaudoBrowserPdf -Browser $Browser -HtmlPath $HtmlPath -PdfPath $PdfPath -TimeoutSeconds $TimeoutSeconds
        }
    }

    $result = Invoke-WinForgeLaudoPdfAttempts -Browsers @($Browsers) -Attempt $Attempt
    if ([bool]$result.Success) { return "" }
    return (@($result.Problems) -join "; ")
}

function Export-WinForgeLaudoPdf {
    # Gera o laudo (HTML de impressão + PDF pelo navegador + .sha256). Mesma privacidade do relatório:
    # mascarado por padrão, categorias por escolha, Servidor sempre mascarado, segredo nunca entra.
    # -Sections/-Findings injetam dados prontos (testes); sem eles, coleta do relatório e da auditoria.
    param (
        [string]$Directory,
        [AllowEmptyCollection()][string[]]$IncludeCategories = @(),
        [switch]$LocalComplete,
        [AllowNull()][object[]]$Sections = $null,
        [AllowNull()][object[]]$Findings = $null,
        [datetime]$When = (Get-Date),
        [switch]$NoPdf
    )

    $privacy = Resolve-WinForgeReportPrivacy -Include $IncludeCategories -LocalComplete:$LocalComplete

    if ([string]::IsNullOrWhiteSpace($Directory)) {
        $Directory = Join-Path (Get-WinForgeDataPath) "reports"
    }
    if (-not (Test-Path -LiteralPath $Directory -PathType Container)) {
        try { [void](New-Item -Path $Directory -ItemType Directory -Force -ErrorAction Stop) }
        catch { throw (Get-WinForgeText 'não foi possível criar a pasta dos relatórios ({0}): {1}' "$Directory" "$(Get-WinForgeErrorReason -ErrorRecord $_)") }
    }

    if ($null -eq $Sections -or $null -eq $Findings) {
        $own = Enter-WinForgeReadRun
        try {
            if ($null -eq $Findings) {
                $Findings = @(Invoke-WinForgeAudit -Quiet)
                $script:WinForgeAuditCache = $Findings
            }
            if ($null -eq $Sections) {
                $auditTitle = Get-WinForgeText 'Auditoria por faixa de risco'
                $Sections = @(@(Get-WinForgeReportSections) | Where-Object { [string]$_.Title -ne $auditTitle })
                $Sections += @(Get-WinForgeLaudoExtraSections)
            }
        }
        finally { if ($own) { Exit-WinForgeReadRun } }
    }

    $safeSections = @(Protect-WinForgeReportSections -Sections @($Sections) -Privacy $privacy)
    $safeFindings = @(Protect-WinForgeLaudoFindings -Findings @($Findings) -Privacy $privacy)
    Write-WinForgePrivacyLog -Artifact "laudo-pdf" -Privacy $privacy

    $base = Get-WinForgeLaudoFileName -When $When -Base
    $suffix = 1
    while ((Test-Path -LiteralPath (Join-Path $Directory "$base.pdf")) -or (Test-Path -LiteralPath (Join-Path $Directory "$base.html"))) {
        $suffix++
        $base = "$(Get-WinForgeLaudoFileName -When $When -Base)-$suffix"
    }
    $htmlPath = Join-Path $Directory "$base.html"
    $pdfPath = Join-Path $Directory "$base.pdf"

    $html = ConvertTo-WinForgeLaudoHtml -Sections $safeSections -Findings $safeFindings -Build (Get-WinForgeBuild) `
        -PrivacyNote (Get-WinForgePrivacyNote -Privacy $privacy) -Profile $privacy.Profile -When $When
    try { Set-Content -LiteralPath $htmlPath -Value $html -Encoding UTF8 -ErrorAction Stop }
    catch { throw (Get-WinForgeText 'não foi possível gravar o laudo em {0}: {1}' "$Directory" "$(Get-WinForgeErrorReason -ErrorRecord $_)") }

    $pdfProblem = ""
    if ($NoPdf) {
        $pdfProblem = Get-WinForgeText 'o PDF não foi gerado nesta chamada'
        $pdfPath = $null
    }
    else {
        $pdfProblem = ConvertTo-WinForgeLaudoPdf -HtmlPath $htmlPath -PdfPath $pdfPath
        if ($pdfProblem) { $pdfPath = $null }
    }

    # Integridade: SHA-256 do PDF (ou do HTML, quando o PDF não saiu) na tela e no .sha256 ao lado.
    $hashTarget = $(if ($pdfPath) { $pdfPath } else { $htmlPath })
    $hash = (Get-FileHash -LiteralPath $hashTarget -Algorithm SHA256).Hash.ToLowerInvariant()
    $hashPath = "$hashTarget.sha256"
    try { Set-Content -LiteralPath $hashPath -Value "$hash  $([System.IO.Path]::GetFileName($hashTarget))" -Encoding ASCII -ErrorAction Stop }
    catch { $hashPath = $null }

    return [PSCustomObject]@{
        Pdf = $pdfPath; Html = $htmlPath; PdfProblem = $pdfProblem
        Hash = $hash; HashPath = $hashPath; Privacy = $privacy
    }
}


function Invoke-WinForgeLaudoPdf {
    $title = (Get-WinForgeText 'Laudo em PDF')
    Enter-WinForgeAction -Title $title
    $result = $null

    try {
        $privacy = Read-WinForgePrivacyChoice -What (Get-WinForgeText 'o laudo')
        if ($null -eq $privacy) {
            Write-WinForgeStatus -Type Info -Message (Get-WinForgeText 'Laudo cancelado: nenhum arquivo foi gerado.')
            Exit-WinForgeAction -Result (New-WinForgeResult -Kind Warning -Detail (Get-WinForgeText 'laudo cancelado na escolha de privacidade'))
            return
        }

        if ($privacy.Complete -and -not (Confirm-WinForgeAction -Message (Get-WinForgeText 'Você marcou tudo: o laudo vai trazer nome do usuário e do PC, caminhos, rede, seriais e e-mails. Gerar assim mesmo?') -DefaultKey "N" -YesLabel (Get-WinForgeText 'Gerar completo') -NoLabel (Get-WinForgeText 'Cancelar'))) {
            Write-WinForgeStatus -Type Info -Message (Get-WinForgeText 'Laudo cancelado: nenhum arquivo foi gerado.')
            Exit-WinForgeAction -Result (New-WinForgeResult -Kind Warning -Detail (Get-WinForgeText 'laudo completo cancelado'))
            return
        }

        Write-Progress -Activity $title -Status (Get-WinForgeText 'coletando auditoria, Office, inicialização e estado do PC')
        try { $laudo = Export-WinForgeLaudoPdf -IncludeCategories $privacy.Include }
        finally { Write-Progress -Activity $title -Completed }

        Write-Host ""
        if ($laudo.Pdf) {
            Write-WinForgeStatus -Type Success -Passing -Message (Get-WinForgeText 'Laudo em PDF salvo.')
            Write-WinForgeKeyValue -Label "PDF" -Value $laudo.Pdf
            Write-WinForgeKeyValue -Label "HTML" -Value $laudo.Html
            Write-WinForgeKeyValue -Label "SHA-256" -Value $laudo.Hash
            $result = New-WinForgeResult -Kind Ok -Detail (Get-WinForgeText 'laudo em PDF salvo, com hash de integridade')
            $openPath = $laudo.Pdf
        }
        else {
            Write-WinForgeStatus -Type Warning -Message (Get-WinForgeText 'O PDF não saiu: {0}. O laudo em HTML foi salvo; abra no navegador e use Imprimir > Salvar como PDF.' "$($laudo.PdfProblem)")
            Write-WinForgeKeyValue -Label "HTML" -Value $laudo.Html
            Write-WinForgeKeyValue -Label "SHA-256" -Value $laudo.Hash
            $result = New-WinForgeResult -Kind Warning -Detail (Get-WinForgeText 'laudo salvo em HTML; o PDF não foi gerado')
            $openPath = $laudo.Html
        }

        Write-Host ""
        Write-WinForgeStatus -Type Info -Message (Get-WinForgePrivacyNote -Privacy $laudo.Privacy)
        $problem = Open-WinForgeSavedReport -Path $openPath
        if ($problem) {
            $result = New-WinForgeResult -Kind Warning -Detail (Get-WinForgeText 'laudo salvo, mas não foi possível {0}' "$problem")
        }
    }
    catch {
        Write-Host ""
        Write-WinForgeStatus -Type Error -Message (Get-WinForgeText 'O laudo não foi salvo: {0}.' "$(Get-WinForgeErrorReason -ErrorRecord $_)")
        $result = New-WinForgeResult -Kind Failed -Detail (Get-WinForgeText 'o laudo não foi salvo')
    }

    Exit-WinForgeAction -Result $result
}


# ---------------------------------------------------------------------------
# Verificação rápida (TechInfoCare.Console.ps1 -Action Check)
# ---------------------------------------------------------------------------

function Get-WinForgeCheckLevel {
    <#
    O resultado único da verificação rápida. Critical: nota de saúde abaixo de 50, algum ponto de saúde de peso 25 ou
    mais (disco quase cheio, nenhum antivírus, ameaça ativa) ou um ponto grave da auditoria (Critical + Bad). Attention:
    qualquer outro ponto de saúde ou algum ponto da auditoria com risco real (Bad). Os pontos "Atenção" (Warn) da
    auditoria aparecem no relatório, mas não mudam o resultado: um PC com Área de Trabalho Remota ligada de propósito
    não deveria ficar sempre em Attention.
    #>
    param (
        $Health = $null,

        [object[]]$Attention = @()
    )

    $issues = @()
    $score = 100

    if ($null -ne $Health) {
        $issues = @($Health.Issues | Where-Object { $null -ne $_ })
        $score = [int]$Health.Score
    }

    $items = @($Attention | Where-Object { $null -ne $_ })

    if ($score -lt 50 -or @($issues | Where-Object { [int]$_.Weight -ge 25 }).Count -gt 0 -or @($items | Where-Object { $_.Status -eq "Bad" -and $_.Critical }).Count -gt 0) {
        return "Critical"
    }

    if ($issues.Count -gt 0 -or @($items | Where-Object { $_.Status -eq "Bad" }).Count -gt 0) {
        return "Attention"
    }

    return "Ok"
}


function Get-WinForgeCheckExitCode {
    # 0 = tudo em dia, 1 = há pontos de atenção, 2 = há algo crítico, 3 = não foi possível avaliar.
    param (
        [Parameter(Mandatory)]
        [ValidateSet("Ok", "Attention", "Critical", "Unknown")]
        [string]$Status
    )

    switch ($Status) {
        "Ok"        { return 0 }
        "Attention" { return 1 }
        "Critical"  { return 2 }
        default     { return 3 }
    }
}


function Get-WinForgeCheckReport {
    <#
    Uma leitura rápida e só de leitura do PC: a nota de saúde da tela inicial e a nota da auditoria de segurança, sem
    a consulta ao Windows Update (que leva até um minuto). Nunca lança erro: se a leitura inteira falhar, devolve
    Status Unknown e ExitCode 3 com o motivo em Error.
    #>
    $notes = @()
    $own = Enter-WinForgeReadRun

    try {
        $status = Get-WinForgeHomeStatus
        $health = $status.Health

        $facts = @()

        foreach ($fact in @($status.Facts | Where-Object { $_.Visible })) {
            $facts += [PSCustomObject]@{ Id = $fact.Id; Label = $fact.Label; Text = $fact.Text; Level = $fact.Level }
        }

        $issues = @()

        foreach ($issue in @($health.Issues)) {
            $issues += [PSCustomObject]@{ Id = $issue.Id; Text = $issue.Text; Weight = [int]$issue.Weight }
        }

        # O que entraria na nota de saúde, mas não pôde ser lido: a nota vale para o resto (como diz o Início).
        $unread = @(Get-WinForgeJsonValue -Object $health -Name "Unread" -Default @())

        if ($unread.Count -gt 0) {
            $notes += (Get-WinForgeText 'A nota de saúde não inclui o que não pôde ser lido: {0}.' "$($unread -join ', ')")
        }

        $security = $null
        $attention = @()

        try {
            $auditChecks = @(Get-WinForgeSecurityAuditChecks -Facts (Get-WinForgeSecurityAuditFacts))
            $grade = Get-WinForgeSecurityGrade -Checks $auditChecks

            foreach ($check in @($auditChecks | Where-Object { $_.Weight -gt 0 -and $_.Status -in "Warn", "Bad" })) {
                $attention += [PSCustomObject]@{
                    Id       = $check.Id
                    Title    = $check.Title
                    Status   = $check.Status
                    Critical = [bool]$check.Critical
                    Detail   = $check.Detail
                    Advice   = $check.Advice
                }
            }

            $security = [PSCustomObject]@{
                Grade         = $grade.Grade
                Score         = $grade.Score
                NoGradeReason = [string](Get-WinForgeJsonValue -Object $grade -Name "NoGradeReason" -Default "")
                Capped        = [bool]$grade.Capped
                Unverified    = @($auditChecks | Where-Object { $_.Weight -gt 0 -and $_.Status -eq "Unknown" }).Count
                Attention     = $attention
            }

            $notes += (Get-WinForgeText 'A consulta ao Windows Update foi pulada para a verificação ser rápida; rode Segurança > Auditoria de segurança para incluí-la.')
        }
        catch {
            $notes += (Get-WinForgeText 'Não foi possível fazer a auditoria de segurança: {0}' "$($_.Exception.Message)")
        }

        if (-not (Test-WinForgeAdministrator)) {
            $notes += (Get-WinForgeText 'Sem Administrador: pontos como a criptografia do disco não são verificados.')
        }

        $level = Get-WinForgeCheckLevel -Health $health -Attention $attention
        $problem = ""

        # Nada do que forma a nota foi lido: a nota 100 não quer dizer "tudo em dia". Sem nada grave vindo da auditoria, o
        # resultado é "não foi possível avaliar".
        if ($level -eq "Ok" -and -not (Test-WinForgeHealthKnown -Health $health)) {
            $level = "Unknown"
            $problem = (Get-WinForgeText 'nenhuma leitura da nota de saúde respondeu ({0})' "$($unread -join ', ')")
        }
        elseif ($level -eq "Ok" -and $unread.Count -gt 0) {
            # Parte da nota sem leitura (a nota já diz qual): "em dia" (código 0) prometeria o que não foi conferido.
            $level = "Attention"
        }
        elseif ($level -eq "Ok" -and $null -ne $security -and $security.NoGradeReason -eq "Antivirus") {
            # O antivírus não pôde ser verificado: a auditoria fica sem nota, e "em dia" também prometeria demais.
            $level = "Attention"
        }

        # As telas azuis dos últimos 30 dias (Diagnóstico > Telas azuis): informam, sem mudar o Status nem o ExitCode.
        $stability = $null

        try {
            $screens = @(Get-WinForgeBlueScreens -Days 30)
            $latest = $(if ($screens.Count -gt 0) {
                    [PSCustomObject]@{ At = $screens[0].When.ToString("o"); Code = ("0x{0:X8}" -f [uint32]$screens[0].Code); Name = [string]$screens[0].Info.Name; Cause = [string]$screens[0].Info.Cause }
                })
            $stability = [PSCustomObject]@{ Days = 30; BlueScreens = $screens.Count; Latest = $latest }
        }
        catch {
            Write-Verbose "Telas azuis: $($_.Exception.Message)"
        }

        return [PSCustomObject]@{
            Format        = "WinForge.Check"
            Version       = 2
            Build         = [string](Get-WinForgeBuild)
            CheckedAt     = (Get-Date).ToString("o")
            Administrator = [bool](Test-WinForgeAdministrator)
            Status        = $level
            ExitCode      = (Get-WinForgeCheckExitCode -Status $level)
            Health        = [PSCustomObject]@{ Score = [int]$health.Score; Label = $health.Label; Level = $health.Level; Issues = $issues; Unread = @($unread) }
            Security      = $security
            Stability     = $stability
            Facts         = $facts
            Notes         = $notes
            Error         = $problem
        }
    }
    catch {
        return [PSCustomObject]@{
            Format        = "WinForge.Check"
            Version       = 2
            Build         = [string](Get-WinForgeBuild)
            CheckedAt     = (Get-Date).ToString("o")
            Administrator = $false
            Status        = "Unknown"
            ExitCode      = (Get-WinForgeCheckExitCode -Status "Unknown")
            Health        = $null
            Security      = $null
            Stability     = $null
            Facts         = @()
            Notes         = @()
            Error         = $_.Exception.Message
        }
    }
    finally {
        if ($own) { Exit-WinForgeReadRun }
    }
}


function ConvertTo-WinForgeCheckJson {
    param (
        [Parameter(Mandatory)]
        $Report
    )

    return ($Report | ConvertTo-Json -Depth 6)
}


function Show-WinForgeCheckReport {
    param (
        [Parameter(Mandatory)]
        $Report
    )

    Write-WinForgeSection -Title (Get-WinForgeText 'Verificação rápida do TechInfoCare (versão {0})' "$($Report.Build)")

    if ($Report.Status -eq "Unknown") {
        Write-WinForgeStatus -Type Error -Message (Get-WinForgeText 'Não foi possível avaliar o PC: {0}' "$($Report.Error)")
        Write-WinForgeKeyValue -Label (Get-WinForgeText 'Código de saída') -Value ([string]$Report.ExitCode)
        return
    }

    Write-WinForgeKeyValue -Label (Get-WinForgeText 'Saúde do PC') -Value (Get-WinForgeText '{0} de 100 ({1})' "$($Report.Health.Score)" "$($Report.Health.Label)")

    foreach ($issue in @($Report.Health.Issues)) {
        Write-WinForgeStatus -Type $(if ($issue.Weight -ge 25) { "Error" } else { "Warning" }) -Message $issue.Text
    }

    if (@($Report.Health.Issues).Count -eq 0) {
        $unread = @(Get-WinForgeJsonValue -Object $Report.Health -Name "Unread" -Default @())
        Write-WinForgeStatus -Type Success -Message $(if ($unread.Count -gt 0) { (Get-WinForgeText 'Nenhum ponto de atenção no que foi lido.') } else { (Get-WinForgeText 'Nenhum ponto de atenção na saúde do PC.') })
    }

    if ($null -ne $Report.Security) {
        if ($null -eq $Report.Security.Score) {
            $reason = [string](Get-WinForgeJsonValue -Object $Report.Security -Name "NoGradeReason" -Default "")
            $why = switch ($reason) {
                "Antivirus" { (Get-WinForgeText 'sem nota: o antivírus não pôde ser verificado') }
                "Coverage" { (Get-WinForgeText 'sem nota: menos da metade dos pontos pôde ser verificada') }
                default { (Get-WinForgeText 'sem nota: não foi possível calcular') }
            }

            Write-WinForgeKeyValue -Label (Get-WinForgeText 'Segurança') -Value $why -Level Warn
        }
        else {
            Write-WinForgeKeyValue -Label (Get-WinForgeText 'Segurança') -Value (Get-WinForgeText '{0} de 100 · {1}' "$($Report.Security.Score)" "$($Report.Security.Grade)")
        }

        foreach ($item in @($Report.Security.Attention)) {
            Write-WinForgeStatus -Type $(if ($item.Status -eq "Bad") { "Error" } else { "Warning" }) -Message "$($item.Title): $($item.Detail)"
        }
    }

    foreach ($note in @($Report.Notes)) {
        Write-Host "  $note" -ForegroundColor DarkGray
    }

    $text = switch ($Report.Status) {
        "Ok"        { (Get-WinForgeText 'Tudo em dia') }
        "Attention" { (Get-WinForgeText 'Há pontos de atenção') }
        default     { (Get-WinForgeText 'Há algo crítico') }
    }

    Write-WinForgeKeyValue -Label (Get-WinForgeText 'Resultado') -Value (Get-WinForgeText '{0} (código de saída {1})' "$text" "$($Report.ExitCode)")
}


# ---------------------------------------------------------------------------
# Pacote de suporte (Sobre o TechInfoCare > Pacote de suporte)
# ---------------------------------------------------------------------------

function Copy-WinForgeSharedFile {
    # Copia um arquivo que outro processo pode estar gravando (o log da janela aberta): lê com o compartilhamento total.
    param ([Parameter(Mandatory)][string]$From, [Parameter(Mandatory)][string]$To)

    $folder = Split-Path -Parent $To
    if (-not (Test-Path -LiteralPath $folder)) { [void](New-Item -ItemType Directory -Path $folder -Force -ErrorAction Stop) }

    $source = New-Object System.IO.FileStream ($From, [System.IO.FileMode]::Open, [System.IO.FileAccess]::Read, ([System.IO.FileShare]::ReadWrite -bor [System.IO.FileShare]::Delete))

    try {
        $target = [System.IO.File]::Create($To)
        try { $source.CopyTo($target) } finally { $target.Dispose() }
    }
    finally {
        $source.Dispose()
    }
}


function Get-WinForgeSupportInfoText {
    param ([AllowEmptyCollection()][string[]]$Include = @())
    # As versões, em texto, para quem vai ajudar: TechInfoCare, Windows, PowerShell, .NET, idioma e se abriu como Administrador.
    $culture = [System.Globalization.CultureInfo]::InvariantCulture
    $lines = New-Object System.Collections.Generic.List[string]
    $windows = ""
    $netRelease = ""

    try {
        $current = Get-ItemProperty -LiteralPath "HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion" -ErrorAction Stop
        $windows = "$(Get-WinForgeWindowsName -Caption ([string](Get-WinForgeJsonValue -Object $current -Name 'ProductName' -Default '')) -Build (Get-WinForgeWindowsBuild)) $(Get-WinForgeWindowsDisplayVersion) (build $(Get-WinForgeWindowsBuild).$([string](Get-WinForgeJsonValue -Object $current -Name 'UBR' -Default '')))"
    }
    catch {
        $windows = "?"
    }

    try { $netRelease = [string](Get-WinForgeRegistryValueOrNull -Path "HKLM:\SOFTWARE\Microsoft\NET Framework Setup\NDP\v4\Full" -Name "Release") } catch { $netRelease = "" }

    $installed = $(try { if (Test-WinForgeInstalledHere) { "yes" } else { "no" } } catch { "?" })

    # Em inglês e sem tradução: é para quem dá suporte, e o arquivo é o mesmo em qualquer idioma da tela.
    $lines.Add("TechInfoCare Build $(Get-WinForgeBuild)")
    $lines.Add("Brand: 2HBorges")
    $lines.Add("Based on WinForge by Guilherme Henn (GPL-3.0-only)")
    $lines.Add("Created: $((Get-Date).ToString('yyyy-MM-dd HH:mm:ss', $culture))")
    $lines.Add("Folder: $(Protect-WinForgeReportText -Text (Get-WinForgeAppRoot) -Include $Include)")
    $lines.Add("Privacy: included categories: $(if (@($Include).Count -gt 0) { @($Include) -join ', ' } else { 'none (personal data masked)' }); passwords and keys are never included")
    $lines.Add("Installed (Apps): $installed")
    $lines.Add("Language: $(Get-WinForgeLanguage) (preference $(Get-WinForgeLanguagePreference); Windows $([System.Globalization.CultureInfo]::CurrentUICulture.Name))")
    $lines.Add("Windows: $windows")
    $lines.Add("64-bit Windows: $([Environment]::Is64BitOperatingSystem); 64-bit process: $([Environment]::Is64BitProcess)")
    $lines.Add("PowerShell: $($PSVersionTable.PSVersion) ($($PSVersionTable.PSEdition))")
    $lines.Add(".NET Framework release: $netRelease")
    $lines.Add("Administrator: $(Test-WinForgeAdministrator)")
    $lines.Add("Window: $(Test-WinForgeGuiMode)")

    return ($lines -join "`r`n")
}


function Get-WinForgeSupportPackagePlan {
    <#
    O inventário do pacote de suporte, antes de gerar: cada arquivo que entraria, o tamanho e o total. Só lê a
    pasta de dados; não copia nem gera nada. Logs entram só pelo fim (os últimos 512 KB de cada um): pacote
    mínimo, sem dump bruto. Arquivo gerado na hora (info.txt, check.json) entra com tamanho estimado 0.
    #>
    param ([AllowEmptyString()][string]$DataPath = "")

    if ([string]::IsNullOrWhiteSpace($DataPath)) { $DataPath = Get-WinForgeDataPath }
    $entries = @()
    $entries += [PSCustomObject]@{ Relative = "info.txt"; Source = ""; Bytes = 0; Kind = "Generated" }
    $entries += [PSCustomObject]@{ Relative = "check.json"; Source = ""; Bytes = 0; Kind = "Generated" }

    $logs = Join-Path $DataPath "logs"
    if (Test-WinForgeRealFolder -Path $logs) {
        $logFiles = @(Get-WinForgeNewestFirst -Files @(@(Get-ChildItem -LiteralPath $logs -Filter "techinfocare-*.log" -File -ErrorAction SilentlyContinue) + @(Get-ChildItem -LiteralPath $logs -Filter "winforge-*.log" -File -ErrorAction SilentlyContinue)) | Select-Object -First 10)
        $logFiles += @(Get-ChildItem -LiteralPath $logs -Filter "abertura.log" -File -ErrorAction SilentlyContinue)
        $logFiles += @(Get-ChildItem -LiteralPath $logs -Filter "janela.log" -File -ErrorAction SilentlyContinue)
        foreach ($file in $logFiles) {
            $entries += [PSCustomObject]@{ Relative = "logs/$($file.Name)"; Source = $file.FullName; Bytes = [int64][Math]::Min([int64]$file.Length, 524288); Kind = "Log" }
        }
    }

    $reports = Join-Path $DataPath "reports"
    if (Test-WinForgeRealFolder -Path $reports) {
        $latest = @(Get-WinForgeNewestFirst -Files @(Get-ChildItem -LiteralPath $reports -File -ErrorAction SilentlyContinue | Where-Object { $_.Extension -in @(".html", ".txt") }) | Select-Object -First 2)
        foreach ($file in $latest) {
            $entries += [PSCustomObject]@{ Relative = "report/$($file.Name)"; Source = $file.FullName; Bytes = [int64]$file.Length; Kind = "Report" }
        }
    }

    foreach ($name in @("changes.json", "maintenance-history.json", "settings.json", "agent.json")) {
        $path = Join-Path $DataPath $name
        if (Test-Path -LiteralPath $path -PathType Leaf) {
            $entries += [PSCustomObject]@{ Relative = "state/$name"; Source = $path; Bytes = [int64](Get-Item -LiteralPath $path).Length; Kind = "State" }
        }
    }

    $total = [int64](($entries | Measure-Object -Property Bytes -Sum).Sum)
    return [PSCustomObject]@{ Entries = $entries; TotalBytes = $total }
}


function Copy-WinForgeMaskedFile {
    # Copia um arquivo de texto já mascarado pela escolha de privacidade. Log grande entra só pelo fim
    # (-MaxBytes): o começo velho não ajuda o suporte e só aumenta o pacote.
    param (
        [Parameter(Mandatory)][string]$From,
        [Parameter(Mandatory)][string]$To,
        [AllowEmptyCollection()][string[]]$Include = @(),
        [int64]$MaxBytes = 0,
        [AllowEmptyString()][string]$UserName = "",
        [AllowEmptyString()][string]$ComputerName = ""
    )

    $folder = Split-Path -Parent $To
    if (-not (Test-Path -LiteralPath $folder)) { [void](New-Item -ItemType Directory -Path $folder -Force -ErrorAction Stop) }

    $source = New-Object System.IO.FileStream ($From, [System.IO.FileMode]::Open, [System.IO.FileAccess]::Read, ([System.IO.FileShare]::ReadWrite -bor [System.IO.FileShare]::Delete))
    try {
        if ($MaxBytes -gt 0 -and $source.Length -gt $MaxBytes) { [void]$source.Seek(-$MaxBytes, [System.IO.SeekOrigin]::End) }
        $reader = New-Object System.IO.StreamReader ($source, (New-Object System.Text.UTF8Encoding $false), $true)
        try { $text = $reader.ReadToEnd() } finally { $reader.Dispose() }
    }
    finally {
        $source.Dispose()
    }

    $masked = Protect-WinForgeReportText -Text $text -Include $Include -UserName $UserName -ComputerName $ComputerName
    [System.IO.File]::WriteAllText($To, $masked, (New-Object System.Text.UTF8Encoding $true))
}


function New-WinForgeSupportPackage {
    <#
    Junta num zip, na pasta Downloads, o que ajuda alguém a entender um problema do TechInfoCare: as versões
    (info.txt), a verificação rápida do PC (check.json), o fim dos logs mais recentes, o último relatório, o
    histórico de mudanças e de manutenção e as preferências. Antes de gerar, mostra a lista do que entra com o
    tamanho de cada arquivo e pergunta o que pode entrar de dado pessoal (nada marcado = mascarado; Servidor,
    sempre mascarado). Tudo é copiado já mascarado pela escolha. Não entram backups, senhas, chaves, cópias de
    ajustes nem arquivos pessoais, e nada sai da máquina sozinho: o zip fica na pasta, para a pessoa mandar.
    Devolve um WinForge.Result.
    #>
    $title = (Get-WinForgeText 'Pacote de suporte')

    Enter-WinForgeAction -Title $title

    $final = $null
    $staging = ""

    try {
        Write-WinForgeStatus -Type Info -Passing -Message (Get-WinForgeText 'Junta num zip os logs, a verificação rápida do PC, o último relatório e as versões. Não leva backups, senhas nem arquivos pessoais.')
        Write-Host ""

        # A lista antes de gerar: o que entra, arquivo a arquivo, com tamanho e total. Revisável antes do zip.
        $plan = Get-WinForgeSupportPackagePlan
        Write-WinForgeStatus -Type Info -Message (Get-WinForgeText 'O pacote levaria estes arquivos:')
        foreach ($entry in $plan.Entries) {
            $size = $(if ($entry.Kind -eq "Generated") { (Get-WinForgeText 'gerado na hora') } else { Format-WinForgeBytes -Bytes $entry.Bytes })
            Write-WinForgeKeyValue -Label $entry.Relative -Value $size
        }
        Write-WinForgeKeyValue -Label (Get-WinForgeText 'Total aproximado') -Value (Format-WinForgeBytes -Bytes $plan.TotalBytes)
        Write-Host ""

        $privacy = Read-WinForgePrivacyChoice -What (Get-WinForgeText 'o pacote de suporte')

        if ($null -eq $privacy) {
            Write-WinForgeStatus -Type Info -Message (Get-WinForgeText 'Pacote cancelado: nenhum arquivo foi gerado.')
            $final = New-WinForgeResult -Kind Warning -Detail (Get-WinForgeText 'pacote cancelado na escolha de privacidade') -Title $title
            Exit-WinForgeAction -Result $final
            return
        }

        if (-not (Confirm-WinForgeAction -Message (Get-WinForgeText 'Gerar o pacote com essa lista? Ele fica na pasta Downloads, sem enviar nada.') -DefaultKey "S" -YesLabel (Get-WinForgeText 'Gerar pacote') -NoLabel (Get-WinForgeText 'Cancelar'))) {
            Write-WinForgeStatus -Type Info -Message (Get-WinForgeText 'Pacote cancelado: nenhum arquivo foi gerado.')
            $final = New-WinForgeResult -Kind Warning -Detail (Get-WinForgeText 'pacote cancelado antes de gerar') -Title $title
            Exit-WinForgeAction -Result $final
            return
        }

        Write-WinForgePrivacyLog -Artifact "pacote-suporte" -Privacy $privacy

        # Elevado com a conta de outro Administrador, a pasta Downloads seria a dessa conta.
        $folder = $(if (Test-WinForgeUserContextMismatch) { Join-Path (Get-WinForgeDataPath) "support" } else { Get-WinForgeDownloadsPath })
        if (-not (Test-Path -LiteralPath $folder)) { [void](New-Item -ItemType Directory -Path $folder -Force -ErrorAction Stop) }

        # Elevado, o pacote é montado numa pasta que só os Administradores abrem (New-WinForgePrivateFolder). Na Temp da conta,
        # um programa dela poria ali um atalho de pasta (junção) antes do TechInfoCare, e o zip levaria arquivos que só um
        # Administrador lê, ou os logs iriam parar em outra pasta.
        if (Test-WinForgeAdministrator) {
            $staging = New-WinForgePrivateFolder -Prefix "TechInfoCare-support"
        }
        else {
            $staging = Join-Path ([System.IO.Path]::GetTempPath()) ("TechInfoCare-support-{0}" -f [guid]::NewGuid().ToString("N"))
            [void](New-Item -ItemType Directory -Path $staging -Force -ErrorAction Stop)
        }

        $included = @()

        Write-WinForgeStatus -Type Running -Message (Get-WinForgeText 'Lendo as versões e conferindo o PC...')
        [System.IO.File]::WriteAllText((Join-Path $staging "info.txt"), (Get-WinForgeSupportInfoText -Include $privacy.Include), (New-Object System.Text.UTF8Encoding $true))
        $included += (Get-WinForgeText 'versões')

        try {
            $checkText = Protect-WinForgeReportText -Text (ConvertTo-WinForgeCheckJson -Report (Get-WinForgeCheckReport)) -Include $privacy.Include
            [System.IO.File]::WriteAllText((Join-Path $staging "check.json"), $checkText, (New-Object System.Text.UTF8Encoding $false))
            $included += (Get-WinForgeText 'verificação rápida do PC')
        }
        catch {
            Write-WinForgeStatus -Type Warning -Message (Get-WinForgeText 'A verificação rápida do PC ficou de fora: {0}.' "$(Get-WinForgeErrorReason -ErrorRecord $_)")
        }

        # Os arquivos do plano, copiados já mascarados. Log entra só pelo fim (512 KB). A linha "Leva" conta
        # só o que foi copiado (um arquivo em uso por outro programa fica de fora).
        $copiedByKind = @{}
        foreach ($entry in @($plan.Entries | Where-Object { $_.Kind -ne "Generated" })) {
            $target = Join-Path $staging ($entry.Relative -replace '/', '\')
            try {
                Copy-WinForgeMaskedFile -From $entry.Source -To $target -Include $privacy.Include -MaxBytes $(if ($entry.Kind -eq "Log") { 524288 } else { 0 })
                $copiedByKind[$entry.Kind] = 1 + [int]$copiedByKind[$entry.Kind]
            }
            catch { Write-Verbose "Pacote, $($entry.Relative): $($_.Exception.Message)" }
        }

        if ($copiedByKind["Log"]) { $included += (Format-WinForgeCount -Count $copiedByKind["Log"] -One (Get-WinForgeText 'log') -Many (Get-WinForgeText 'logs')) }
        if ($copiedByKind["Report"]) { $included += (Get-WinForgeText 'último relatório') }
        if ($copiedByKind["State"]) { $included += (Get-WinForgeText 'históricos e preferências') }

        $stamp = (Get-Date).ToString("yyyyMMdd-HHmm", [System.Globalization.CultureInfo]::InvariantCulture)
        $path = Join-Path $folder (Get-WinForgeText 'TechInfoCare-suporte-{0}.zip' "$stamp")

        if (Test-Path -LiteralPath $path) { Remove-Item -LiteralPath $path -Force -ErrorAction Stop }

        Add-Type -AssemblyName System.IO.Compression.FileSystem -ErrorAction SilentlyContinue
        [System.IO.Compression.ZipFile]::CreateFromDirectory($staging, $path)

        Write-Host ""
        Write-WinForgeStatus -Type Success -Passing -Message (Get-WinForgeText 'Pacote de suporte salvo: {0}' "$path")
        Write-WinForgeKeyValue -Label (Get-WinForgeText 'Leva') -Value (ConvertTo-WinForgeHeadline -Text (Join-WinForgeList -Items $included))
        Write-WinForgeKeyValue -Label (Get-WinForgeText 'Tamanho') -Value (Format-WinForgeBytes -Bytes ([int64](Get-Item -LiteralPath $path).Length))
        Write-WinForgeStatus -Type Info -Notice -Message (Get-WinForgePrivacyNote -Privacy $privacy)

        $final = Set-WinForgeResultView -Result (New-WinForgeResult -Kind Ok -Detail (Get-WinForgeText 'pacote salvo em {0}' "$path") -Title $title) `
            -Headline (Get-WinForgeText 'Pacote de suporte salvo') -Note (Get-WinForgeText '{0} está em {1}. Mande esse arquivo a quem vai ajudar.' "$(Split-Path -Leaf $path)" "$folder")

        if (Confirm-WinForgeAction -Message (Get-WinForgeText 'Mostrar o arquivo na pasta?') -DefaultKey S -YesLabel (Get-WinForgeText 'Mostrar') -NoLabel (Get-WinForgeText 'Agora não')) {
            try {
                Start-Process -FilePath (Get-WinForgeExplorerPath) -ArgumentList "/select,`"$path`"" -ErrorAction Stop
            }
            catch {
                Write-WinForgeStatus -Type Warning -Notice -Message (Get-WinForgeText 'Não foi possível abrir a pasta: {0}' "$($_.Exception.Message)")
            }
        }
    }
    catch {
        $reason = Get-WinForgeErrorReason -ErrorRecord $_
        Write-WinForgeStatus -Type Error -Message (Get-WinForgeText 'Não foi possível criar o pacote de suporte: {0}.' "$reason")
        $final = Set-WinForgeResultView -Result (New-WinForgeResult -Kind Failed -Detail $reason -Title $title) `
            -Headline (Get-WinForgeText 'O pacote de suporte não foi criado') -Note (Format-WinForgeReasonNote -Text $reason) -Next "app.support" -NextLabel (Get-WinForgeText 'Tentar de novo')
    }
    finally {
        Remove-WinForgeFolder -Path $staging -Quiet
    }

    Exit-WinForgeAction -Result $final
}


Export-ModuleMember -Function *
