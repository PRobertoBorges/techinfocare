# SPDX-License-Identifier: GPL-3.0-only
# Copyright (C) 2026 Guilherme Henn

# Desempenho: ver o que está pesando agora e "Acelerar agora" (os temporários e o que mais pesa, num clique).
#
# Sobre a memória, o TechInfoCare é honesto: quando falta memória, o próprio Windows tira dos programas o que eles não estão
# usando. Esvaziá-la à força (o Liberar memória, que saiu na 6.0) não deixava o PC mais rápido: cada programa buscava de
# novo no disco o que perdeu, e o efeito sumia em minutos. O que resolve é fechar o que pesa, e a tela mostra o que é.


# ---------------------------------------------------------------------------
# Memória
# ---------------------------------------------------------------------------

function Get-WinForgeSystemReading {
    <#
    A memória do PC e a hora em que o Windows ligou, com os nomes do Win32_OperatingSystem (TotalVisibleMemorySize e
    FreePhysicalMemory, em KB, e LastBootUpTime). Na janela, direto do Windows (TechInfoCare.WindowsReading, em GuiHost.psm1):
    a página Desempenho as lê no fio da janela, e com o WMI travado ela ficaria parada. Sem essa leitura, o
    Win32_OperatingSystem; um erro quando nem ele responde.
    #>
    $windows = "TechInfoCare.WindowsReading" -as [type]

    if ($null -ne $windows) {
        try {
            $memory = @($windows::GetMemory())

            if ($memory.Count -eq 2) {
                return [PSCustomObject]@{
                    TotalVisibleMemorySize = $memory[0] / 1KB
                    FreePhysicalMemory     = $memory[1] / 1KB
                    LastBootUpTime         = [DateTime]::UtcNow.AddMilliseconds(-1 * $windows::GetUptime()).ToLocalTime()
                }
            }
        }
        catch {
            Write-Verbose "Leitura do Windows: $($_.Exception.Message)"
        }
    }

    return (Get-CimInstance -ClassName Win32_OperatingSystem -OperationTimeoutSec 15 -ErrorAction Stop)
}


function Get-WinForgeMemoryUsage {
    # Total, disponível e em uso (bytes), como o Gerenciador de Tarefas mostra. $null sem leitura. -OperatingSystem: a
    # leitura (Get-WinForgeSystemReading) que quem chama já fez (a página usa a mesma para o tempo ligado).
    param (
        $OperatingSystem = $null
    )

    $os = $OperatingSystem

    if ($null -eq $os) {
        try {
            $os = Get-WinForgeSystemReading
        }
        catch {
            return $null
        }
    }

    $totalKb = Get-WinForgeJsonValue -Object $os -Name "TotalVisibleMemorySize" -Default $null
    $availableKb = Get-WinForgeJsonValue -Object $os -Name "FreePhysicalMemory" -Default $null

    # As duas leituras, ou nenhuma: sem o disponível, ele contaria como zero, e a página diria "16 GB de 16 GB (100%) ·
    # alta" e a Verificação do PC pediria para fechar programas. Um disponível maior que o total também não é uma leitura
    # (daria "0%").
    if ($null -eq $totalKb -or $null -eq $availableKb) { return $null }

    $total = [double]$totalKb * 1KB
    $available = [double]$availableKb * 1KB

    if ($total -le 0 -or $available -lt 0 -or $available -gt $total) { return $null }

    return [PSCustomObject]@{
        Total     = $total
        Available = $available
        Used      = $total - $available
        Percent   = [int][Math]::Round(100 * ($total - $available) / $total)
    }
}


function Test-WinForgeMemoryHigh {
    # Memória em uso alta: a partir de 85%. Uma regra só para a página, a lista dos que pesam e o Verificar o PC.
    param ([Parameter(Mandatory)]$Memory)

    return ([int]$Memory.Percent -ge 85)
}


function Get-WinForgePerformancePageStatus {
    <#
    O resumo no alto da página Desempenho: a memória em uso e há quanto tempo o PC está ligado, de uma leitura só do
    Windows, imediata. Cada linha tem Label, Text, Level (Normal | Warn | Muted) e Opens. Memória a partir de 85% e o PC
    ligado há uma semana ou mais ficam em amarelo, e a linha é um botão que abre o que resolve ou explica (Opens):
    - a memória alta abre Programas pesando agora, o mesmo destino da Verificação do PC: o que resolve é fechar o que
      pesa;
    - o tempo ligado abre Tempo ligado e energia, que explica por que desligar não zera esse tempo (com a Inicialização
      Rápida, só reiniciar zera): quem desliga o PC toda noite e lê "9 dias" acharia que é erro.
    #>
    $memoryLabel = (Get-WinForgeText 'Memória em uso')
    $os = $null

    try {
        $os = Get-WinForgeSystemReading
    }
    catch {
        return @([PSCustomObject]@{ Label = $memoryLabel; Text = (Get-WinForgeText 'Não foi possível ler'); Level = "Muted"; Opens = "" })
    }

    $memory = Get-WinForgeMemoryUsage -OperatingSystem $os
    $row = [PSCustomObject]@{ Label = $memoryLabel; Text = (Get-WinForgeText 'Não foi possível ler'); Level = "Muted"; Opens = "" }

    if ($null -ne $memory) {
        $row.Text = (Get-WinForgeText '{0} de {1} ({2}%)' "$(Format-WinForgeBytes -Bytes $memory.Used)" "$(Format-WinForgeBytes -Bytes $memory.Total)" "$($memory.Percent)")
        $row.Level = "Normal"

        if (Test-WinForgeMemoryHigh -Memory $memory) {
            $row.Text = (Get-WinForgeText '{0} · alta' "$($row.Text)")
            $row.Level = "Warn"
            $row.Opens = "performance.processes"
        }
    }

    $rows = @($row)
    $boot = Get-WinForgeJsonValue -Object $os -Name "LastBootUpTime" -Default $null

    if ($boot -is [datetime] -and $boot.Year -ge 2000) {
        $uptime = Get-WinForgeUptimeText -LastBootTime $boot

        # Um boot "no futuro" (o relógio acertado depois de ligar) não tem tempo ligado que se possa dizer: a linha sai,
        # como quando o Windows não informa a hora.
        if ($uptime -ne (Get-WinForgeText 'Desconhecido')) {
            $row = [PSCustomObject]@{ Label = (Get-WinForgeText 'Ligado há'); Text = $uptime; Level = "Normal"; Opens = "" }

            if (Test-WinForgeLongUptime -LastBootTime $boot) {
                $row.Text = (Get-WinForgeText '{0} · reiniciar deixa o Windows mais leve' "$uptime")
                $row.Level = "Warn"
                $row.Opens = "diagnostics.startup"
            }

            $rows += $row
        }
    }

    return $rows
}


function Get-WinForgeBoostTempState {
    <#
    O que aconteceu com os temporários no Acelerar agora, numa palavra só, para o resumo e a faixa dizerem a mesma coisa:
    Done (saiu algo: Bytes acima de zero), None (nada a apagar, ou o que saiu
    estava vazio), InUse (havia temporários antigos, mas todos em uso: o Warning da limpeza da pasta,
    Invoke-WinForgeFolderCleanup) e Failed (a pasta não pôde ser limpa). Sem o resultado da limpeza, pelos bytes.
    #>
    param (
        $Temp = $null,
        [int64]$Bytes = 0
    )

    $kind = $(if ($null -ne $Temp) { [string]$Temp.Kind } else { "" })

    if ($kind -eq "Failed") { return "Failed" }
    if ($kind -eq "Warning") { return "InUse" }
    if ($Bytes -gt 0) { return "Done" }

    return "None"
}


function Set-WinForgeBoostView {
    <#
    A faixa do Acelerar agora: o que saiu (ou por que não saiu) no título, o que mais pesa agora embaixo e o botão que abre
    Programas pesando agora, onde se fecha o que pesa. Com a memória alta, ela é o título, em amarelo: é o que deixa o PC
    lento, e os temporários vão para a frase. Heavy: os nomes dos programas que mais pesam e podem ser fechados; Memory: a
    memória de agora ($null sem leitura). Devolve o próprio resultado.
    #>
    param (
        [Parameter(Mandatory)]$Result,
        [Parameter(Mandatory)][ValidateSet("Done", "None", "InUse", "Failed")][string]$TempState,
        [string]$TempText = "",
        [string]$TempReason = "",
        [string[]]$Heavy = @(),
        $Memory = $null,
        [bool]$OtherAccount = $false
    )

    $temps = switch ($TempState) {
        "Done" { (Get-WinForgeText '{0} de temporários apagados' "$TempText") }
        "None" { (Get-WinForgeText 'Nenhum temporário para apagar') }
        "InUse" { (Get-WinForgeText 'Os temporários estavam em uso e ficaram') }
        "Failed" { (Get-WinForgeText 'Os temporários não foram apagados') }
    }
    $names = @($Heavy | Where-Object { $_ })
    $high = ($null -ne $Memory -and (Test-WinForgeMemoryHigh -Memory $Memory))

    $parts = @(
        if ($names.Count -gt 0) { (Get-WinForgeText 'O que mais pesa agora: {0}.' "$(Join-WinForgeList -Items $names)") }
        if ($high) { "$temps." }
        if ($TempState -eq "Failed" -and $TempReason) { (Format-WinForgeReasonNote -Text $TempReason) }
        if ($OtherAccount) { (Get-WinForgeText 'Os temporários apagados foram os da conta com que o TechInfoCare está aberto.') }
    )

    $view = @{ Result = $Result; Headline = $(if ($high) { (Get-WinForgeText 'A memória está alta ({0}%)' "$($Memory.Percent)") } else { $temps }); Note = ($parts -join " ") }
    if ($high) { $view["Tone"] = "Warn" }

    # Sem nada que dê para fechar (o que pesa é do Windows), o botão levaria a uma lista sem o que fazer.
    if ($names.Count -gt 0) {
        $view["Next"] = "performance.processes"
        $view["NextLabel"] = (Get-WinForgeText 'Ver o que está pesando')
    }

    return (Set-WinForgeResultView @view)
}


function Invoke-WinForgeBoost {
    # Acelerar agora: apaga os temporários do usuário e mostra o que está pesando, sem perguntar nada (os temporários não
    # fazem falta). Ele não esvazia a memória dos programas: o Windows já faz isso quando falta memória, e forçar só obriga
    # cada um a buscar no disco o que perdeu. O que deixa o PC leve é fechar o que pesa, e isso é escolha da pessoa.
    $title = (Get-WinForgeText 'Acelerar agora')

    Enter-WinForgeAction -Title $title

    $final = New-WinForgeResult -Kind Ok -Title $title

    try {
        $heavy = @()
        $memory = $null

        try {
            Write-Progress -Activity $title -Status (Get-WinForgeText '1 de 2: apagando temporários') -PercentComplete 0
            $temp = Clear-WinForgeUserTemp

            Write-Progress -Activity $title -Status (Get-WinForgeText '2 de 2: medindo o que está pesando') -PercentComplete 50

            # As duas partes são independentes: sem a medição, os temporários continuam apagados.
            try {
                $heavy = @(Get-WinForgeHeavyProcesses)
            }
            catch {
                Write-Verbose "Acelerar agora, programas: $($_.Exception.Message)"
            }

            $memory = Get-WinForgeMemoryUsage
        }
        finally {
            Write-Progress -Activity $title -Completed
        }

        $tempBytes = [int64](Get-WinForgeResultData -Result $temp -Name "FreedBytes")
        $tempText = Format-WinForgeBytes -Bytes $tempBytes
        $tempState = Get-WinForgeBoostTempState -Temp $temp -Bytes $tempBytes

        # Os que dá para fechar: um serviço ou um processo do Windows no alto da lista não diz o que fazer. Os temporários já
        # têm as linhas deles, escritas pela limpeza.
        $closable = @($heavy | Where-Object { -not $_.Protected } | Select-Object -First 3)

        Write-WinForgeSection -Title (Get-WinForgeText 'O que mais pesa')

        if ($null -ne $memory) {
            Write-WinForgeKeyValue -Label (Get-WinForgeText 'Memória em uso') -Value (Get-WinForgeText '{0} de {1} ({2}%)' "$(Format-WinForgeBytes -Bytes $memory.Used)" "$(Format-WinForgeBytes -Bytes $memory.Total)" "$($memory.Percent)") -Level $(if (Test-WinForgeMemoryHigh -Memory $memory) { "Warn" } else { "Normal" }) -LabelWidth 34
        }

        foreach ($process in $closable) { Write-WinForgeKeyValue -Label ([string]$process.Description) -Value (ConvertTo-WinForgeHeadline -Text (Format-WinForgeProcessUsage -Process $process)) -LabelWidth 34 }

        Write-Host ""

        if ($closable.Count -gt 0) {
            Write-WinForgeStatus -Type Info -Message (Get-WinForgeText 'Para fechar o que pesa, use Desempenho > Programas pesando agora. Para o PC já ligar leve, Desempenho > Gerenciar inicialização.')
        }
        elseif ($heavy.Count -gt 0) {
            Write-WinForgeStatus -Type Info -Message (Get-WinForgeText 'Nada do que mais pesa agora pode ser fechado por aqui.')
        }
        else {
            Write-WinForgeStatus -Type Warning -Message (Get-WinForgeText 'Não foi possível ler os programas abertos agora.')
        }

        # Sem pergunta, o aviso da outra conta fica no resumo, e a faixa fica amarela: os temporários apagados foram os
        # dessa conta.
        $otherAccount = [bool](Write-WinForgeOtherAccountNotice -What 'os temporários apagados')

        $detail = switch ($tempState) {
            "Failed" { (Get-WinForgeText 'os temporários não foram apagados') }
            "InUse" { (Get-WinForgeText 'os temporários estavam em uso e ficaram') }
            "Done" { (Get-WinForgeText '{0} de temporários apagados' "$tempText") }
            default { (Get-WinForgeText 'nenhum temporário para apagar') }
        }
        if ($heavy.Count -eq 0) { $detail += (Get-WinForgeText '; não foi possível ler os programas abertos') }
        if ($otherAccount) { $detail += (Get-WinForgeText '; os temporários apagados foram os da conta com que o TechInfoCare está aberto') }

        # As duas partes falhando é falha; uma só, ressalva.
        $tempFailed = ($tempState -eq "Failed")
        $kind = $(if ($tempFailed -and $heavy.Count -eq 0) { "Failed" } elseif ($tempFailed -or $heavy.Count -eq 0 -or $otherAccount) { "Warning" } else { "Ok" })
        $final = New-WinForgeResult -Kind $kind -Detail $detail -Title $title -Data @{ FreedBytes = $tempBytes }
        [void](Set-WinForgeBoostView -Result $final -TempState $tempState -TempText $tempText -TempReason $(if ($tempFailed) { [string]$temp.Detail } else { "" }) `
                -Heavy @($closable | Select-Object -First 2 | ForEach-Object { [string]$_.Description }) -Memory $memory -OtherAccount $otherAccount)
    }
    catch {
        Write-WinForgeStatus -Type Error -Message (Get-WinForgeText 'Não foi possível acelerar: {0}.' "$(Get-WinForgeErrorReason -ErrorRecord $_)")
        $final = New-WinForgeResult -Kind Failed -Detail (Get-WinForgeErrorReason -ErrorRecord $_) -Title $title
    }

    Exit-WinForgeAction -Result $final
}


# ---------------------------------------------------------------------------
# Programas pesando agora
# ---------------------------------------------------------------------------

# Os processos que não se fecham por aqui, pelo motivo que a lista dos que pesam mostra ao lado de cada um. Uma tabela só
# para a lista dos nomes (Get-WinForgeProtectedProcessNames) e a dos motivos (Get-WinForgeProtectedProcessReason): duas
# listas sairiam do passo uma da outra.
$script:WinForgeProtectedProcessGroups = [ordered]@{
    # A janela aberta do próprio TechInfoCare.
    TechInfoCare = @("TechInfoCare")
    # O PowerShell e o terminal: podem ser o monitor da bandeja, a janela de texto do TechInfoCare ou um script seu.
    Host     = @("powershell", "pwsh", "WindowsTerminal", "OpenConsole")
    # Instalação e atualização: fechá-los no meio estraga a instalação.
    Install  = @("msiexec", "TiWorker", "TrustedInstaller", "MoUsoCoreWorker", "wuauclt", "UsoClient")
    # Os que vários programas dividem: o WebView2 (Teams, Outlook, Widgets e a busca desenham as janelas com ele) e os
    # hospedeiros de componentes; encerrá-los derruba todos.
    Shared   = @("msedgewebview2", "rundll32", "dllhost")
    # O Windows: fechá-los derruba a sessão ou o próprio Windows. Também a moldura dos aplicativos da Store
    # (ApplicationFrameHost) e a busca do Windows 10 (SearchApp).
    Windows  = @(
        "Idle", "System", "Registry", "smss", "csrss", "wininit", "winlogon", "services", "lsass", "lsaiso", "svchost", "dwm",
        "fontdrvhost", "Memory Compression", "explorer", "sihost", "ctfmon", "taskhostw", "RuntimeBroker", "SearchHost",
        "SearchIndexer", "StartMenuExperienceHost", "ShellExperienceHost", "TextInputHost", "audiodg", "spoolsv", "conhost",
        "WmiPrvSE", "MsMpEng", "NisSrv", "SecurityHealthService", "SecurityHealthSystray", "SgrmBroker", "smartscreen",
        "Secure System", "LogonUI", "WUDFHost", "ApplicationFrameHost", "SearchApp", "SearchUI", "LockApp", "ShellHost",
        "Widgets", "WidgetService", "backgroundTaskHost", "SystemSettingsBroker", "UserOOBEBroker", "ChsIME", "TabTip",
        "AggregatorHost", "MpDefenderCoreService"
    )
}

# Um serviço (os processos da sessão 0) entra na lista dos que pesam só a partir deste uso do processador: abaixo disso,
# ele não explica a lentidão, e o svchost, somado em dezenas de processos, apareceria sempre.
$script:WinForgeServiceCpuPercent = 5


function Get-WinForgeProtectedProcessNames {
    # Os processos que não podem ser fechados por aqui ($script:WinForgeProtectedProcessGroups).
    return @(foreach ($names in $script:WinForgeProtectedProcessGroups.Values) { $names })
}


function Get-WinForgePrivateWorkingSets {
    <#
    A memória de cada processo como o Gerenciador de Tarefas mostra (o conjunto de trabalho privado), por número de
    processo. O WorkingSet64 conta também as bibliotecas que vários processos dividem: somado nos 30 processos de um
    navegador, dava várias vezes a memória de verdade. Vazio sem resposta do Windows (quem chama usa outra medida).
    #>
    $map = @{}

    try {
        foreach ($row in @(Get-CimInstance -ClassName Win32_PerfRawData_PerfProc_Process -Property IDProcess, WorkingSetPrivate -OperationTimeoutSec 5 -ErrorAction Stop)) {
            $id = [int](Get-WinForgeJsonValue -Object $row -Name "IDProcess" -Default 0)
            $bytes = Get-WinForgeJsonValue -Object $row -Name "WorkingSetPrivate" -Default $null

            if ($id -gt 0 -and $null -ne $bytes) { $map[$id] = [double]$bytes }
        }
    }
    catch {
        Write-Verbose "Memória por processo: $($_.Exception.Message)"
    }

    return $map
}


function Get-WinForgeProcessSample {
    <#
    Lê os processos duas vezes (com $IntervalMilliseconds entre as leituras) e devolve, por programa (processos com o
    mesmo nome somados): Name, Description, Company, Count, Cpu (% do PC no intervalo), CpuUnread (quantos processos o
    Windows não deixou medir: abertos como Administrador, com o TechInfoCare sem), Memory (bytes, o conjunto de trabalho
    privado, como no Gerenciador de Tarefas), Ids, Processes, Protected e Service. Description e Company começam com o nome
    do processo; Add-WinForgeProcessDetails as preenche só para os que vão aparecer. Entram os processos desta sessão do
    Windows e os dos serviços (a sessão 0, onde o Windows os isola dos programas), estes num grupo à parte por nome, com
    Service e Protected: nunca são fechados por aqui, e só aparecem quando pesam no processador (Get-WinForgeHeavyProcesses).
    Sem eles, a tela não explicaria a lentidão de uma atualização do Windows (TiWorker) ou de uma verificação do antivírus
    (MsMpEng), que a tabela dos protegidos até nomeia. Os de outras contas logadas (troca rápida de usuário) ficam de
    fora: não são da pessoa.
    Processes guarda, de cada um, o Id e a hora em que começou: entre medir e fechar passam minutos, e o Windows
    reaproveita o número de um processo que saiu. A memória é lida no intervalo entre as duas leituras, que é de espera.
    #>
    param (
        [int]$IntervalMilliseconds = 1500
    )

    # Cada leitura guarda a hora em que foi feita: o intervalo de cada processo é o dele, e não o de uma lista inteira
    # até a outra (percorrer centenas de processos leva tempo, e o uso pareceria maior).
    $clock = [System.Diagnostics.Stopwatch]::StartNew()
    $session = [System.Diagnostics.Process]::GetCurrentProcess().SessionId
    # Rodando como serviço (sessão 0), não há outra sessão de serviços a separar.
    $withServices = ($session -ne 0)
    $first = @{}

    foreach ($process in @(Get-Process -ErrorAction SilentlyContinue)) {
        if ($process.SessionId -ne $session -and -not ($withServices -and $process.SessionId -eq 0)) { continue }

        # Sem acesso, o Windows nega a leitura: conforme o PowerShell, isso vem como erro ou como valor vazio. Os dois
        # contam como "sem leitura".
        try {
            $time = $process.TotalProcessorTime
            $first[$process.Id] = $(if ($null -ne $time) { [PSCustomObject]@{ Cpu = $time.TotalMilliseconds; At = $clock.Elapsed.TotalMilliseconds } } else { $null })
        }
        catch {
            $first[$process.Id] = $null
        }
    }

    $privateSets = Get-WinForgePrivateWorkingSets
    $remaining = $IntervalMilliseconds - $clock.Elapsed.TotalMilliseconds
    if ($remaining -gt 0) { Start-Sleep -Milliseconds ([int]$remaining) }
    $cores = [Math]::Max(1, [Environment]::ProcessorCount)
    $protected = Get-WinForgeProtectedProcessNames
    $groups = @{}

    foreach ($process in @(Get-Process -ErrorAction SilentlyContinue)) {
        if ($process.Id -eq $PID -or $process.Id -eq 0) { continue }

        $service = ($withServices -and $process.SessionId -eq 0)
        if ($process.SessionId -ne $session -and -not $service) { continue }

        # Um processo que começou no intervalo não tem a primeira leitura: o uso dele fica de fora (zero), sem contar como
        # "sem leitura". O que o Windows não deixa ler (aberto como Administrador) conta.
        $cpu = 0.0
        $cpuRead = $true

        try {
            $previous = $first[$process.Id]
            if ($first.ContainsKey($process.Id) -and $null -eq $previous) { $cpuRead = $false }

            if ($null -ne $previous) {
                $time = $process.TotalProcessorTime

                if ($null -eq $time) {
                    $cpuRead = $false
                }
                else {
                    $gap = [Math]::Max([double]1, $clock.Elapsed.TotalMilliseconds - $previous.At)

                    # Limitado a 100%: um número de processo reaproveitado no intervalo somaria o tempo de outro processo.
                    $cpu = [Math]::Min([double]100, [Math]::Max([double]0, ($time.TotalMilliseconds - $previous.Cpu) / $gap / $cores * 100))
                }
            }
        }
        catch {
            $cpu = 0.0
            $cpuRead = $false
        }

        $name = [string]$process.ProcessName
        # Um programa e um serviço com o mesmo nome (o AnyDesk, por exemplo) ficam em grupos separados: só o programa se fecha.
        $key = $(if ($service) { "service|$name" } else { $name })

        if (-not $groups.ContainsKey($key)) {
            $groups[$key] = [PSCustomObject]@{
                Name        = $name
                Description = $name
                Company     = ""
                Count       = 0
                Cpu         = 0.0
                CpuUnread   = 0
                Memory      = [double]0
                Ids         = New-Object System.Collections.ArrayList
                Processes   = New-Object System.Collections.ArrayList
                Protected   = ($service -or $protected -contains $name)
                Service     = $service
            }
        }

        $startTicks = $null
        try { $start = $process.StartTime; if ($null -ne $start) { $startTicks = $start.Ticks } } catch { $startTicks = $null }

        $memory = $privateSets[[int]$process.Id]

        if ($null -eq $memory) {
            # Sem a leitura do Windows, a memória privada do processo (inclui o que está no arquivo de paginação), que ao
            # menos não soma várias vezes o que os processos dividem.
            try { $memory = [double]$process.PrivateMemorySize64 } catch { $memory = [double]$process.WorkingSet64 }
        }

        $group = $groups[$key]
        $group.Count++
        $group.Cpu += $cpu
        if (-not $cpuRead) { $group.CpuUnread++ }
        $group.Memory += [double]$memory
        [void]$group.Ids.Add($process.Id)
        [void]$group.Processes.Add([PSCustomObject]@{ Id = $process.Id; StartTicks = $startTicks })
    }

    # Um programa inteiro também não passa de 100% do PC.
    foreach ($group in $groups.Values) { if ($group.Cpu -gt 100) { $group.Cpu = [double]100 } }

    return @($groups.Values)
}


function Add-WinForgeProcessDetails {
    <#
    O nome amigável e o fabricante (lidos do arquivo do programa) dos programas que vão aparecer. Ler o módulo de um
    processo custa, e numa sessão há centenas deles: a medição deixa isso para cá, só para a dúzia que aparece. Sem
    leitura (aberto como Administrador, com o TechInfoCare sem), fica o nome do processo. Nomes amigáveis repetidos levam o
    nome do processo entre parênteses.
    #>
    param ([object[]]$Groups = @())

    foreach ($group in $Groups) {
        foreach ($id in @(Get-WinForgeJsonValue -Object $group -Name "Ids" -Default @())) {
            $process = Get-Process -Id ([int]$id) -ErrorAction SilentlyContinue
            if ($null -eq $process) { continue }

            try {
                $version = $process.MainModule.FileVersionInfo
            }
            catch {
                continue
            }

            $description = ([string]$version.FileDescription).Trim()
            if ($description) { $group.Description = $description }
            $group.Company = ([string]$version.CompanyName).Trim()
            break
        }
    }

    # Dois programas com o mesmo nome amigável (python e pythonw são "Python"; java e javaw, "Java(TM) Platform SE
    # binary") seriam gêmeos na lista e na pergunta ("Fechar Python e Python?"): o nome do processo os separa. O que ficou
    # com o nome do processo, exatamente (sem leitura do arquivo), já é diferente dos outros: a comparação respeita as
    # maiúsculas, porque "Python", o nome amigável do python, não é o nome do processo. Um serviço não entra na conta: ele
    # não vai para a pergunta, e a marca dele na lista ("serviço em segundo plano") já o separa do programa.
    foreach ($twins in @($Groups | Where-Object { -not (Test-WinForgeProcessGroupService -Process $_) } | Group-Object -Property Description | Where-Object { $_.Count -gt 1 })) {
        foreach ($group in $twins.Group) {
            if ([string]$group.Description -cne [string]$group.Name) { $group.Description = "$($group.Description) ($($group.Name))" }
        }
    }
}


function Get-WinForgeHeavyProcesses {
    <#
    Os programas que mais pesam: os $Top de maior CPU e os $Top de maior memória, sem repetir, do mais pesado ao mais
    leve, com o nome amigável e o fabricante. Os serviços entram só pelo processador, a partir de
    $script:WinForgeServiceCpuPercent: pela memória, o svchost somado estaria sempre lá, sem nada a fazer.
    #>
    param (
        [object[]]$Sample = @(Get-WinForgeProcessSample),
        [int]$Top = 6
    )

    $keyOf = { param ($Group) $(if (Test-WinForgeProcessGroupService -Process $Group) { "service|$($Group.Name)" } else { [string]$Group.Name }) }
    $byCpu = @($Sample | Where-Object { $_.Cpu -ge $(if (Test-WinForgeProcessGroupService -Process $_) { $script:WinForgeServiceCpuPercent } else { 1 }) } | Sort-Object -Property Cpu -Descending | Select-Object -First $Top)
    $byMemory = @($Sample | Where-Object { -not (Test-WinForgeProcessGroupService -Process $_) } | Sort-Object -Property Memory -Descending | Select-Object -First $Top)
    $keys = @($byCpu + $byMemory | ForEach-Object { & $keyOf $_ } | Select-Object -Unique)
    # Na ordem em que a tela mostra: pelo processador arredondado ("quase parado" empata em zero) e, no empate, pela memória.
    $heavy = @($Sample | Where-Object { $keys -contains (& $keyOf $_) } | Sort-Object -Property @{ Expression = { if ($_.Cpu -ge 1) { [Math]::Round($_.Cpu) } else { 0 } }; Descending = $true }, @{ Expression = { $_.Memory }; Descending = $true })

    Add-WinForgeProcessDetails -Groups $heavy

    return $heavy
}


function Format-WinForgeProcessUsage {
    # "18% do processador · 2,1 GB de memória". Sem nenhum processo do programa medido (aberto como Administrador, com o
    # TechInfoCare sem), o processador fica "sem leitura": "quase parado" seria um palpite. Com parte sem leitura e o resto
    # parado, "sem leitura em parte": o processo que não deu para medir pode ser o ocupado.
    param ([Parameter(Mandatory)]$Process)

    $count = [int](Get-WinForgeJsonValue -Object $Process -Name "Count" -Default 1)
    $unread = [int](Get-WinForgeJsonValue -Object $Process -Name "CpuUnread" -Default 0)

    $cpuText = $(
        if ($Process.Cpu -ge 1) { (Get-WinForgeText '{0}% do processador' "$([int][Math]::Round($Process.Cpu))") }
        elseif ($unread -gt 0 -and $unread -ge $count) { (Get-WinForgeText 'processador sem leitura') }
        elseif ($unread -gt 0) { (Get-WinForgeText 'processador sem leitura em parte') }
        else { (Get-WinForgeText 'processador quase parado') }
    )

    return (Get-WinForgeText '{0} · {1} de memória' "$cpuText" "$(Format-WinForgeBytes -Bytes $Process.Memory)")
}


function Get-WinForgeProtectedProcessReason {
    <#
    Por que um processo não entra na lista para fechar, na marca que ele leva na lista dos que pesam: o motivo da tabela
    dos protegidos ($script:WinForgeProtectedProcessGroups); fora dela, um serviço (-Service) é "serviço em segundo
    plano" (de outro fabricante, ou do Windows sem motivo próprio), e o resto, "do Windows".
    #>
    param (
        [Parameter(Mandatory)][string]$Name,
        [switch]$Service
    )

    $group = ""

    foreach ($key in $script:WinForgeProtectedProcessGroups.Keys) {
        if ($script:WinForgeProtectedProcessGroups[$key] -contains $Name) { $group = [string]$key; break }
    }

    switch ($group) {
        "TechInfoCare" { return (Get-WinForgeText 'usado pelo TechInfoCare') }
        "Host" { return (Get-WinForgeText 'pode ser o TechInfoCare') }
        "Install" { return (Get-WinForgeText 'instalação ou atualização') }
        "Shared" { return (Get-WinForgeText 'usado por vários programas') }
        "Windows" { return (Get-WinForgeText 'do Windows') }
    }

    if ($Service) { return (Get-WinForgeText 'serviço em segundo plano') }

    return (Get-WinForgeText 'do Windows')
}


function Test-WinForgeProcessGroupService {
    # Se o programa medido é um serviço (Service, os processos da sessão 0 em Get-WinForgeProcessSample).
    param ([Parameter(Mandatory)]$Process)

    return [bool](Get-WinForgeJsonValue -Object $Process -Name "Service" -Default $false)
}


function Get-WinForgeSampledProcess {
    # O processo medido, se ainda for ele: o mesmo número, o mesmo nome e a mesma hora de início (o Windows reaproveita
    # o número de um processo que saiu). $null quando saiu, quando o número agora é de outro processo ou quando não dá
    # para confirmar (sem a hora de início, nada é fechado).
    param (
        [Parameter(Mandatory)][string]$Name,
        [Parameter(Mandatory)]$Entry
    )

    $running = Get-Process -Id ([int]$Entry.Id) -ErrorAction SilentlyContinue

    if ($null -eq $running -or [string]$running.ProcessName -ne $Name) { return $null }
    if ($null -eq $Entry.StartTicks) { return $null }

    try {
        $start = $running.StartTime
        if ($null -eq $start -or $start.Ticks -ne [int64]$Entry.StartTicks) { return $null }
    }
    catch {
        return $null
    }

    return $running
}


function Test-WinForgeSampledProcessUnconfirmed {
    # Verdadeiro quando o processo medido parece continuar aberto (o mesmo número e o mesmo nome), mas não dá para
    # conferir a hora de início: sem Administrador, o Windows nega lê-la num programa aberto como Administrador. Ele não
    # foi fechado, e a tela não pode dizer que foi.
    param (
        [Parameter(Mandatory)][string]$Name,
        [Parameter(Mandatory)]$Entry
    )

    $running = Get-Process -Id ([int]$Entry.Id) -ErrorAction SilentlyContinue

    if ($null -eq $running -or [string]$running.ProcessName -ne $Name) { return $false }
    if ($null -eq $Entry.StartTicks) { return $true }

    # A leitura negada vem como erro ou como valor vazio, conforme o PowerShell: as duas são "não deu para conferir".
    try {
        if ($null -eq $running.StartTime) { return $true }
    }
    catch {
        return $true
    }

    # A hora de início é legível e não bate: o número é de outro processo, e o medido já saiu.
    return $false
}


function Get-WinForgeProcessParents {
    # O processo pai de cada processo com este nome (Win32_Process): Id -> Id do pai. Vazio sem resposta do Windows.
    param ([Parameter(Mandatory)][string]$Name)

    $map = @{}
    $wql = ($Name + ".exe") -replace '\\', '\\' -replace "'", "\'"

    try {
        foreach ($row in @(Get-CimInstance -ClassName Win32_Process -Filter "Name = '$wql'" -Property ProcessId, ParentProcessId -OperationTimeoutSec 5 -ErrorAction Stop)) {
            $map[[int](Get-WinForgeJsonValue -Object $row -Name "ProcessId" -Default 0)] = [int](Get-WinForgeJsonValue -Object $row -Name "ParentProcessId" -Default 0)
        }
    }
    catch {
        Write-Verbose "Processos pai de ${Name}: $($_.Exception.Message)"
    }

    return $map
}


function Initialize-WinForgeWindowNative {
    # As chamadas do Windows que acham a moldura de um aplicativo da Store e pedem para fechá-la (como o X).
    if ($null -ne ('WinForgeWindowNative' -as [type])) { return }

    Add-Type -TypeDefinition @'
using System;
using System.Collections.Generic;
using System.Runtime.InteropServices;
using System.Text;

public sealed class WinForgeAppFrame
{
    public int ProcessId;
    public IntPtr Window;
}

public static class WinForgeWindowNative
{
    private delegate bool EnumWindowsProc(IntPtr window, IntPtr parameter);

    [DllImport("user32.dll")]
    private static extern bool EnumWindows(EnumWindowsProc callback, IntPtr parameter);

    [DllImport("user32.dll")]
    private static extern bool EnumChildWindows(IntPtr parent, EnumWindowsProc callback, IntPtr parameter);

    [DllImport("user32.dll")]
    private static extern uint GetWindowThreadProcessId(IntPtr window, out uint processId);

    [DllImport("user32.dll", CharSet = CharSet.Unicode)]
    private static extern int GetClassName(IntPtr window, StringBuilder name, int size);

    [DllImport("user32.dll")]
    private static extern bool IsWindowVisible(IntPtr window);

    [DllImport("user32.dll")]
    private static extern bool PostMessage(IntPtr window, uint message, IntPtr wParam, IntPtr lParam);

    private static string ClassOf(IntPtr window)
    {
        StringBuilder name = new StringBuilder(256);
        GetClassName(window, name, name.Capacity);
        return name.ToString();
    }

    // Cada moldura visível (ApplicationFrameWindow, do ApplicationFrameHost) com a janela de um aplicativo da Store
    // dentro (Windows.UI.Core.CoreWindow, do processo do aplicativo).
    public static WinForgeAppFrame[] ListAppFrames()
    {
        List<WinForgeAppFrame> frames = new List<WinForgeAppFrame>();

        EnumWindows(delegate (IntPtr frame, IntPtr unused)
        {
            if (!IsWindowVisible(frame) || ClassOf(frame) != "ApplicationFrameWindow") { return true; }

            uint host;
            GetWindowThreadProcessId(frame, out host);

            EnumChildWindows(frame, delegate (IntPtr child, IntPtr unusedChild)
            {
                uint owner;
                GetWindowThreadProcessId(child, out owner);

                if (owner != host && ClassOf(child) == "Windows.UI.Core.CoreWindow")
                {
                    WinForgeAppFrame item = new WinForgeAppFrame();
                    item.ProcessId = (int)owner;
                    item.Window = frame;
                    frames.Add(item);
                    return false;
                }

                return true;
            }, IntPtr.Zero);

            return true;
        }, IntPtr.Zero);

        return frames.ToArray();
    }

    // Como o X da moldura: pede para fechar (WM_CLOSE), sem esperar.
    public static bool RequestClose(IntPtr window)
    {
        return PostMessage(window, 0x0010, IntPtr.Zero, IntPtr.Zero);
    }
}
'@
}


function Get-WinForgeAppFrameWindows {
    <#
    As janelas dos aplicativos da Store abertas agora: Id do processo do aplicativo -> a moldura do Windows que a mostra.
    Esses aplicativos desenham a janela dentro de uma moldura de outro processo (ApplicationFrameHost), então o
    MainWindowHandle deles vem vazio mesmo com a janela na tela. Vazio sem resposta do Windows. Um aplicativo minimizado
    pode não aparecer (o Windows tira a janela de dentro da moldura).
    #>
    $map = @{}

    try {
        Initialize-WinForgeWindowNative

        foreach ($frame in @([WinForgeWindowNative]::ListAppFrames())) {
            $map[[int]$frame.ProcessId] = $frame.Window
        }
    }
    catch {
        Write-Verbose "Janelas dos aplicativos da Store: $($_.Exception.Message)"
    }

    return $map
}


function Close-WinForgeAppFrameWindow {
    # Pede para fechar a moldura de um aplicativo da Store, como o X. Falso quando o Windows não aceitou o pedido.
    param ([Parameter(Mandatory)][IntPtr]$Window)

    try {
        Initialize-WinForgeWindowNative
        return [bool][WinForgeWindowNative]::RequestClose($Window)
    }
    catch {
        Write-Verbose "Fechar a janela do aplicativo: $($_.Exception.Message)"
        return $false
    }
}


function Test-WinForgeProcessGroupWindowless {
    <#
    Verdadeiro quando o programa continua aberto e nenhum processo dele tem janela: fechar como no X não tem onde
    clicar, só encerrando à força. Um processo que não dá para conferir (aberto como Administrador, com o TechInfoCare sem)
    não conta como sem janela: ele nem seria encerrado, e perguntar sobre "encerrar à força" seria enganoso.
    #>
    param ([Parameter(Mandatory)]$Process)

    $name = [string]$Process.Name
    $alive = 0
    $frames = $null

    foreach ($entry in @(Get-WinForgeJsonValue -Object $Process -Name "Processes" -Default @())) {
        $running = Get-WinForgeSampledProcess -Name $name -Entry $entry

        if ($null -eq $running) {
            if (Test-WinForgeSampledProcessUnconfirmed -Name $name -Entry $entry) { return $false }
            continue
        }

        if ($running.MainWindowHandle -ne [IntPtr]::Zero) { return $false }

        # Um aplicativo da Store tem a janela dentro da moldura do Windows: ela existe, e fecha como no X.
        if ($null -eq $frames) { $frames = Get-WinForgeAppFrameWindows }
        if ($frames.ContainsKey([int]$running.Id)) { return $false }

        $alive++
    }

    return ($alive -gt 0)
}


function Stop-WinForgeProcessGroup {
    <#
    Fecha um programa: primeiro pedindo para fechar cada janela, como o X (a de um aplicativo da Store é a moldura do
    Windows em volta dela, Get-WinForgeAppFrameWindows), e esperando até $WaitMilliseconds (a espera
    acaba assim que elas fecham: um programa que fecha na hora não segura a tela, e um que demora a salvar tem tempo).
    O que não fecha fica aberto, com o motivo: uma caixa de diálogo aberta (o Windows nem entrega o pedido), a janela
    que continua aberta (pode estar perguntando "Salvar alterações?", ou há outra janela) ou o programa que foi para
    perto do relógio (fechar a janela só o escondeu). Só depois que as janelas fecharam, saem os processos sem janela
    que são do programa (abertos por ele, pelo processo pai): um processo de mesmo nome que é de outro programa (outro
    "python", outro "javaw") fica. Um programa sem nenhuma janela só é encerrado com -AllowForce, que a tela só passa
    depois de perguntar: é como encerrar pelo Gerenciador de Tarefas, e o que não foi salvo pode ser perdido (uma
    gravação, uma máquina virtual). Antes de agir em cada processo, confere que o número ainda é do mesmo processo
    medido. Devolve um WinForge.Result.
    #>
    param (
        [Parameter(Mandatory)]$Process,
        [int]$WaitMilliseconds = 5000,
        [switch]$AllowForce
    )

    $name = [string]$Process.Name

    # Um serviço ou um processo protegido não se fecha por aqui, também chamado de outro lugar além da tela (que já os deixa
    # fora da lista de fechar): com os serviços na medição, a regra fica na própria função que fecha.
    $service = Test-WinForgeProcessGroupService -Process $Process

    if ($service -or [bool](Get-WinForgeJsonValue -Object $Process -Name "Protected" -Default $false)) {
        return (New-WinForgeResult -Kind Failed -Detail (Get-WinForgeText 'não pode ser fechado por aqui ({0})' "$(Get-WinForgeProtectedProcessReason -Name $name -Service:$service)"))
    }

    $entries = @(Get-WinForgeJsonValue -Object $Process -Name "Processes" -Default @())
    $windowed = @()
    $background = @()
    $unconfirmed = 0
    $dialog = 0
    $frames = $null
    $framed = @{}

    foreach ($entry in $entries) {
        $running = Get-WinForgeSampledProcess -Name $name -Entry $entry

        if ($null -eq $running) {
            # Saiu, ou o número agora é de outro programa: não há o que fechar. Mas o mesmo programa ainda aberto sem a
            # hora de início legível (aberto como Administrador, com o TechInfoCare sem) não pode ser dado como fechado.
            if (Test-WinForgeSampledProcessUnconfirmed -Name $name -Entry $entry) { $unconfirmed++ }
            continue
        }

        if ($running.MainWindowHandle -ne [IntPtr]::Zero) {
            # Falso: a janela tem uma caixa de diálogo aberta, e o pedido de fechar nem é entregue.
            if ($running.CloseMainWindow()) { $windowed += $entry } else { $dialog++ }
            continue
        }

        # Um aplicativo da Store tem a janela dentro da moldura do Windows (de outro processo): fechar a moldura é o X
        # dele. Se o pedido não for atendido, a espera abaixo vê a janela ainda aberta e diz isso.
        if ($null -eq $frames) { $frames = Get-WinForgeAppFrameWindows }

        if ($frames.ContainsKey([int]$running.Id)) {
            [void](Close-WinForgeAppFrameWindow -Window $frames[[int]$running.Id])
            $windowed += $entry
            $framed[[int]$entry.Id] = $true
        }
        else {
            $background += $entry
        }
    }

    $stillOpen = 0
    $tray = 0

    if ($windowed.Count -gt 0) {
        $deadline = (Get-Date).AddMilliseconds($WaitMilliseconds)
        $open = @()

        do {
            Start-Sleep -Milliseconds 250
            $open = @($windowed | ForEach-Object { Get-WinForgeSampledProcess -Name $name -Entry $_ } | Where-Object { $null -ne $_ })

            # O aplicativo da Store sai logo depois de a moldura fechar (o Windows o suspende e encerra): sem a moldura, ele
            # não conta mais como aberto, nem como "perto do relógio".
            if ($framed.Count -gt 0 -and $open.Count -gt 0) {
                $framesNow = Get-WinForgeAppFrameWindows
                $open = @($open | Where-Object { -not $framed.ContainsKey([int]$_.Id) -or $framesNow.ContainsKey([int]$_.Id) })
            }
        } while ($open.Count -gt 0 -and (Get-Date) -lt $deadline)

        foreach ($running in $open) {
            if ($framed.ContainsKey([int]$running.Id) -or $running.MainWindowHandle -ne [IntPtr]::Zero) { $stillOpen++ } else { $tray++ }
        }
    }

    $hadWindow = ($windowed.Count + $dialog) -gt 0
    $failed = 0
    $left = 0
    $targets = @()

    if (-not $hadWindow -and $AllowForce) {
        $targets = @($background)
    }
    elseif ($hadWindow -and $stillOpen -eq 0 -and $tray -eq 0 -and $dialog -eq 0 -and $unconfirmed -eq 0 -and $background.Count -gt 0) {
        # Só os processos abertos pelo programa (direta ou indiretamente, pelo processo que tinha a janela).
        $parents = Get-WinForgeProcessParents -Name $name
        $family = @{}
        foreach ($entry in $windowed) { $family[[int]$entry.Id] = $true }

        do {
            $grew = $false

            foreach ($entry in $background) {
                $id = [int]$entry.Id
                if ($family.ContainsKey($id)) { continue }
                if ($family.ContainsKey([int]$parents[$id])) { $family[$id] = $true; $grew = $true }
            }
        } while ($grew)

        $targets = @($background | Where-Object { $family.ContainsKey([int]$_.Id) })
    }

    foreach ($entry in $targets) {
        $running = Get-WinForgeSampledProcess -Name $name -Entry $entry
        if ($null -eq $running) { continue }

        try {
            Stop-Process -Id $running.Id -Force -ErrorAction Stop
        }
        catch {
            $failed++
        }
    }

    # Os auxiliares que não eram do programa (ou cujo pai não deu para saber) costumam sair sozinhos logo depois dele.
    $others = @($background | Where-Object { $targets -notcontains $_ })

    if ($hadWindow -and $others.Count -gt 0 -and $stillOpen -eq 0 -and $tray -eq 0 -and $dialog -eq 0 -and $unconfirmed -eq 0) {
        Start-Sleep -Milliseconds 500
        $left = @($others | Where-Object { $null -ne (Get-WinForgeSampledProcess -Name $name -Entry $_) }).Count
    }

    if ($dialog -gt 0) { return (New-WinForgeResult -Kind Warning -Detail (Get-WinForgeText 'está com uma caixa de diálogo aberta; responda a ela e feche o programa por ela')) }
    if ($stillOpen -gt 0) { return (New-WinForgeResult -Kind Warning -Detail (Get-WinForgeText 'a janela não fechou (pode estar perguntando se quer salvar, ou ter outra janela aberta); feche por ela')) }
    if ($tray -gt 0) { return (New-WinForgeResult -Kind Warning -Detail (Get-WinForgeText 'fechou a janela, mas continua aberto perto do relógio; para sair, use o ícone dele (botão direito, Sair)')) }
    if ($unconfirmed -gt 0 -and $windowed.Count -eq 0 -and $targets.Count -eq 0) { return (New-WinForgeResult -Kind Failed -Detail (Get-WinForgeText 'o Windows não deixou conferir que é o mesmo programa medido (talvez aberto como Administrador); feche-o pela janela dele')) }
    if ($unconfirmed -gt 0) { return (New-WinForgeResult -Kind Warning -Detail (Get-WinForgeText 'parte dos processos continuou aberta (o Windows não deixou conferir todos)')) }
    if (-not $hadWindow -and -not $AllowForce -and $background.Count -gt 0) { return (New-WinForgeResult -Kind Warning -Detail (Get-WinForgeText 'não tem janela aberta para fechar como no X; ficou aberto')) }
    if ($failed -gt 0 -and $failed -lt $targets.Count) { return (New-WinForgeResult -Kind Warning -Detail (Get-WinForgeText 'parte dos processos continuou aberta')) }
    if ($failed -gt 0) { return (New-WinForgeResult -Kind Failed -Detail (Get-WinForgeText 'o Windows não deixou fechar (talvez precise de Administrador)')) }
    if ($left -gt 0) { return (New-WinForgeResult -Kind Warning -Detail (Get-WinForgeText '{0} (pode ser de outro programa)' "$(Format-WinForgeCount -Count $left -One (Get-WinForgeText 'processo com o mesmo nome continua aberto') -Many (Get-WinForgeText 'processos com o mesmo nome continuam abertos'))")) }

    return (New-WinForgeResult -Kind Ok -Detail (Get-WinForgeText 'fechado'))
}


function Show-WinForgeHeavyProcesses {
    $title = (Get-WinForgeText 'Programas pesando agora')

    Enter-WinForgeAction -Title $title

    $final = New-WinForgeResult -Kind Ok -Title $title

    try {
        Write-Progress -Activity $title -Status (Get-WinForgeText 'medindo o uso do processador e da memória')

        try {
            $heavy = @(Get-WinForgeHeavyProcesses)
            $memory = Get-WinForgeMemoryUsage
        }
        finally {
            Write-Progress -Activity $title -Completed
        }

        if ($heavy.Count -eq 0) {
            # Sem nenhum processo lido, "o que pesa é do Windows" seria um palpite.
            Write-WinForgeStatus -Type Error -Message (Get-WinForgeText 'Não foi possível ler os programas abertos agora.')
            Exit-WinForgeAction -Result (New-WinForgeResult -Kind Failed -Detail (Get-WinForgeText 'não foi possível ler os programas abertos') -Title $title)
            return
        }

        if ($null -ne $memory) {
            Write-WinForgeKeyValue -Label (Get-WinForgeText 'Memória em uso') -Value (Get-WinForgeText '{0} de {1} ({2}%)' "$(Format-WinForgeBytes -Bytes $memory.Used)" "$(Format-WinForgeBytes -Bytes $memory.Total)" "$($memory.Percent)") -Level $(if (Test-WinForgeMemoryHigh -Memory $memory) { "Warn" } else { "Normal" })
            Write-Host ""
        }

        Write-WinForgeSection -Title (Get-WinForgeText 'O que mais pesa')

        foreach ($process in $heavy) {
            $label = $process.Description
            if ($process.Count -gt 1) { $label += " ($($process.Count))" }

            # Os protegidos aparecem (é bom saber o que pesa), com o motivo: não entram na lista para fechar.
            $value = ConvertTo-WinForgeHeadline -Text (Format-WinForgeProcessUsage -Process $process)
            if ($process.Protected) { $value += " · $(Get-WinForgeProtectedProcessReason -Name ([string]$process.Name) -Service:(Test-WinForgeProcessGroupService -Process $process))" }

            Write-WinForgeKeyValue -Label $label -Value $value -LabelWidth 34
        }

        Write-Host ""

        # Um aviso sobre o PC, não sobre a tela: não conta no desfecho.
        if ($null -ne $memory -and (Test-WinForgeMemoryHigh -Memory $memory)) {
            Write-WinForgeStatus -Type Warning -Notice -Message (Get-WinForgeText 'A memória em uso está alta ({0}%): fechar programas que você não está usando ajuda.' "$($memory.Percent)")
        }

        $closable = @($heavy | Where-Object { -not $_.Protected })

        # Só olhar não tem veredito: sem desfecho registrado, a janela termina sem a faixa "Tudo certo", e a lista é o
        # conteúdo da tela.
        if ($closable.Count -eq 0) {
            # O que mais pesa é do Windows, um serviço, uma instalação em andamento ou o próprio TechInfoCare.
            Write-WinForgeStatus -Type Info -Message (Get-WinForgeText 'Nada do que mais pesa agora pode ser fechado por aqui.')
            Exit-WinForgeAction
            return
        }

        # Os programas do Windows não entram na lista.
        Write-WinForgeStatus -Type Info -Passing -Message (Get-WinForgeText 'Fechar por aqui é como clicar no X: o que não foi salvo pode ser perdido.')
        Write-Host ""

        $answer = Read-WinForgeChoice -Message (Get-WinForgeText 'Quer fechar algum programa?') -DefaultKey "X" -ShowMenu -TextPrompt (Get-WinForgeText 'Opção (F ou X; ENTER = concluir)') -Options @(
            @{ Key = "F"; Label = (Get-WinForgeText 'Fechar programas'); Description = (Get-WinForgeText 'escolha na lista o que fechar') },
            @{ Key = "X"; Label = (Get-WinForgeText 'Concluir'); Exit = $true; Accent = $true }
        )

        if ($answer -ine "F") {
            Exit-WinForgeAction
            return
        }

        $options = @(
            foreach ($process in $closable) {
                $parts = @(Format-WinForgeProcessUsage -Process $process)
                if ($process.Company) { $parts += $process.Company }
                if ($process.Count -gt 1) { $parts += (Get-WinForgeText '{0} processos' "$($process.Count)") }
                @{ Key = $process.Name; Label = $process.Description; Description = ($parts -join " · "); Selected = $false }
            }
        )

        $picked = Read-WinForgeMultiSelect -Message (Get-WinForgeText 'Marque os programas que devem ser fechados') -Options $options -ConfirmLabel (Get-WinForgeText 'Fechar')

        if ($null -eq $picked -or @($picked).Count -eq 0) {
            Write-WinForgeStatus -Type Warning -Message (Get-WinForgeText 'Operação cancelada.')
            Exit-WinForgeAction -Result (New-WinForgeResult -Kind Skipped -Detail (Get-WinForgeText 'cancelado pelo usuário') -Title $title)
            return
        }

        $chosen = @($closable | Where-Object { @($picked) -contains $_.Name })
        $question = Get-WinForgeSelectionQuestion -Verb (Get-WinForgeText 'Fechar') -Names @($chosen | ForEach-Object { [string]$_.Description }) -Many (Get-WinForgeText 'programas')

        if (-not (Confirm-WinForgeAction -Message $question -DefaultKey "N" -YesLabel (Get-WinForgeText 'Fechar') -NoLabel (Get-WinForgeText 'Cancelar'))) {
            Write-WinForgeStatus -Type Warning -Message (Get-WinForgeText 'Operação cancelada.')
            Exit-WinForgeAction -Result (New-WinForgeResult -Kind Skipped -Detail (Get-WinForgeText 'cancelado pelo usuário') -Title $title)
            return
        }

        # Um programa sem janela aberta (perto do relógio, uma máquina virtual, um processo em segundo plano) não tem como
        # fechar como no X: só encerrando à força, e isso pede uma pergunta à parte, com Não como padrão.
        $windowless = @($chosen | Where-Object { Test-WinForgeProcessGroupWindowless -Process $_ })
        $force = $false

        if ($windowless.Count -gt 0) {
            Write-WinForgeStatus -Type Warning -Notice -Message (Get-WinForgeText '{0} {1}: fechar é encerrar à força, e o que não foi salvo (uma gravação, uma máquina virtual) pode ser perdido.' "$(Join-WinForgeList -Items @($windowless | ForEach-Object { [string]$_.Description }))" "$(if ($windowless.Count -eq 1) { (Get-WinForgeText 'não tem janela aberta') } else { (Get-WinForgeText 'não têm janela aberta') })")
            $forceQuestion = Get-WinForgeSelectionQuestion -Verb (Get-WinForgeText 'Encerrar à força') -Names @($windowless | ForEach-Object { [string]$_.Description }) -Many (Get-WinForgeText 'programas')
            $force = Confirm-WinForgeAction -Message $forceQuestion -DefaultKey "N" -Danger -YesLabel (Get-WinForgeText 'Encerrar à força') -NoLabel (Get-WinForgeText 'Não encerrar')
        }

        # Tudo o que foi marcado está sem janela, e a resposta foi Não: é desistir, como na pergunta de antes, e não um
        # programa que "ficou aberto".
        if ($windowless.Count -gt 0 -and -not $force -and $windowless.Count -eq $chosen.Count) {
            Write-WinForgeStatus -Type Warning -Message (Get-WinForgeText 'Operação cancelada.')
            Exit-WinForgeAction -Result (New-WinForgeResult -Kind Skipped -Detail (Get-WinForgeText 'cancelado pelo usuário') -Title $title)
            return
        }

        $results = @()

        foreach ($process in $chosen) {
            if (-not $force -and $windowless -contains $process) {
                $result = New-WinForgeResult -Kind Warning -Detail (Get-WinForgeText 'ficou aberto (sem janela para fechar como no X)')
                $result.Etapa = $process.Description
                $results += $result
                Write-WinForgeStatus -Type Warning -Message "$($process.Description): $($result.Detail)."
                continue
            }

            $result = Stop-WinForgeProcessGroup -Process $process -AllowForce:($windowless -contains $process)
            $result.Etapa = $process.Description
            $results += $result

            if ($result.Kind -eq "Ok") { Write-WinForgeStatus -Type Success -Message (Get-WinForgeText '{0}: fechado.' "$($process.Description)") }
            elseif ($result.Kind -eq "Warning") { Write-WinForgeStatus -Type Warning -Message "$($process.Description): $($result.Detail)." }
            else { Write-WinForgeStatus -Type Error -Message "$($process.Description): $($result.Detail)." }
        }

        $failed = @($results | Where-Object { $_.Kind -ne "Ok" })
        $names = Join-WinForgeList -Items @($failed | ForEach-Object { [string]$_.Etapa })
        $now = $null

        # O efeito, medido: a memória em uso antes (da medição) e agora.
        if ($failed.Count -lt $results.Count -and $null -ne $memory) {
            $now = Get-WinForgeMemoryUsage

            if ($null -ne $now) {
                Write-Host ""
                Write-WinForgeKeyValue -Label (Get-WinForgeText 'Memória em uso agora') -Value (Get-WinForgeText '{0} de {1} ({2}%); antes, {3}%' "$(Format-WinForgeBytes -Bytes $now.Used)" "$(Format-WinForgeBytes -Bytes $now.Total)" "$($now.Percent)" "$($memory.Percent)")
            }
        }

        if ($failed.Count -eq 0) {
            # Na janela, o título diz qual (um programa só, como "Spotify desativado" em Gerenciar inicialização) ou quantos,
            # e a frase, o efeito na memória; sem a leitura da memória, a frase diz quais, quando foram mais de um.
            $closedNames = @($results | ForEach-Object { [string]$_.Etapa })
            $closedText = Format-WinForgeCount -Count $results.Count -One (Get-WinForgeText 'programa fechado') -Many (Get-WinForgeText 'programas fechados')
            $final = New-WinForgeResult -Kind Ok -Detail $closedText -Title $title
            $headline = $(if ($results.Count -eq 1) { (Get-WinForgeText '{0} fechado' "$($closedNames[0])") } else { $closedText })
            $note = $(
                if ($null -ne $now) { (Get-WinForgeText 'Memória em uso agora: {0}% (antes, {1}%).' "$($now.Percent)" "$($memory.Percent)") }
                elseif ($results.Count -gt 1) { (Get-WinForgeText 'Fechados: {0}.' "$(Join-WinForgeList -Items $closedNames)") }
                else { "" }
            )
            [void](Set-WinForgeResultView -Result $final -Headline $headline -Note $note)
        }
        elseif (@($failed | Where-Object { $_.Kind -eq "Failed" }).Count -eq $results.Count) {
            $final = New-WinForgeResult -Kind Failed -Detail (Get-WinForgeText 'não foi possível fechar: {0}' "$names") -Title $title
        }
        elseif ($failed.Count -eq $results.Count) {
            # Uma janela que ficou aberta perguntando se quer salvar não é erro: a pessoa responde e fecha por ela.
            $final = New-WinForgeResult -Kind Warning -Detail $(if ($failed.Count -eq 1) { (Get-WinForgeText 'ficou aberto: {0}' "$names") } else { (Get-WinForgeText 'ficaram abertos: {0}' "$names") }) -Title $title
        }
        else {
            $final = New-WinForgeResult -Kind Warning -Detail (Get-WinForgeText '{0} de {1} não fecharam: {2}' "$($failed.Count)" "$($results.Count)" "$names") -Title $title
        }
    }
    catch {
        Write-WinForgeStatus -Type Error -Message (Get-WinForgeText 'Não foi possível medir os programas: {0}.' "$(Get-WinForgeErrorReason -ErrorRecord $_)")
        $final = New-WinForgeResult -Kind Failed -Detail (Get-WinForgeErrorReason -ErrorRecord $_) -Title $title
    }

    Exit-WinForgeAction -Result $final
}


Export-ModuleMember -Function *
