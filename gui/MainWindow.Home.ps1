# SPDX-License-Identifier: GPL-3.0-only
# Copyright (C) 2026 Guilherme Henn

# O Início: a página, a leitura do PC em etapas (num leitor em segundo plano, Update-GuiHomeReader) e a atualização dos
# cartões, sem perder o foco do teclado.
#
# Uma parte do TechInfoCare.Gui.ps1, que a carrega: usa as variáveis dele (os elementos da janela e o estado).

function Show-GuiHomePage {
    # Monta o Início. -Rerender (troca de tema) refaz os controles sem ler o PC de novo: mostra a última leitura (mesmo
    # depois dos 30 segundos, com a hora dela) ou continua a leitura em andamento de onde ela estava.
    param ([switch]$Rerender)

    # Sem a frase embaixo do título: a nota de saúde, "Seu PC" e "Histórico neste PC" já dizem o que a página tem.
    $pageTitle.Text = (Get-WinForgeText 'Início')
    $pageSubtitle.Text = ""
    $contentPanel.Children.Clear()
    $script:HomeFacts = @{}
    $script:HomeFactInfo = @{}
    $script:HomeRefreshFocus = $false

    # Uma leitura que ficou pela metade em outra visita não vale mais: os cartões abaixo são novos. Na troca de tema, a
    # leitura em andamento continua a mesma (e não fica solta se a montagem falhar) e passa para os cartões novos.
    $pending = $script:HomeRead
    if (-not $Rerender) { $script:HomeRead = $null }

    # A hora da leitura e o Atualizar entram na nota de saúde (Update-GuiHealthCard), que guarda o texto e o estado.
    if (-not $Rerender) { $script:HomeStamp = @{ Text = (Get-GuiHomeReadingText); CanRefresh = $false; ReadAt = $null } }

    # Cada parte entra na página inteira, numa peça só (Add-GuiHomePart); a que não puder ser mostrada é dita aqui, no alto.
    $script:HomeProblems = New-Object System.Windows.Controls.StackPanel
    $script:HomeProblemParts = @()
    [void]$contentPanel.Children.Add($script:HomeProblems)

    # Avisos (por exemplo, TechInfoCare elevado com outra conta) entram aqui quando a leitura do sistema termina.
    $script:HomeBanner = New-Object System.Windows.Controls.StackPanel
    [void]$contentPanel.Children.Add($script:HomeBanner)

    # A nota de saúde chega com a leitura (ou com a última, mais abaixo); até lá, o cartão mostra que está lendo. Ela é
    # montada uma vez por visita, no fim, quando já se sabe o que mostrar.
    $script:HomeHealth = New-Object System.Windows.Controls.StackPanel
    $script:HomeHealth.Margin = New-Object System.Windows.Thickness (0, 0, 12, 0)
    [void]$contentPanel.Children.Add($script:HomeHealth)

    # "Seu PC": o disco, a proteção e o Windows em três cartões; embaixo, numa linha só, a última manutenção, o reinício
    # pendente e (num notebook) a bateria. O título, os cartões e a linha numa peça só.
    $yourPc = New-Object System.Windows.Controls.StackPanel
    [void]$yourPc.Children.Add((New-GuiSectionHeading -Text (Get-WinForgeText 'Seu PC')))

    $labels = Get-WinForgeHomeFactLabels
    $optional = @(Get-WinForgeHomeOptionalFacts)
    $stripIds = @(@("maintenance", "reboot", "battery") | Where-Object { $labels.Contains($_) })
    $cardIds = @(@($labels.Keys) | Where-Object { $_ -notin $stripIds })

    $cards = New-Object System.Windows.Controls.Primitives.UniformGrid
    $cardParts = @()

    foreach ($id in $cardIds) {
        $parts = New-GuiHomeCard -Id $id -Label $labels[$id]
        if ($id -in $optional) { $parts.Holder.Visibility = "Collapsed" }
        $script:HomeFacts[$id] = $parts
        $script:HomeFactInfo[$id] = [PSCustomObject]@{ Label = [string]$labels[$id] }
        [void]$cards.Children.Add($parts.Card)
        $cardParts += $parts
    }

    Set-GuiHomeColumns -Grid $cards -Count $cardIds.Count -MinWidth (200 * $script:TextScale) -Fit $cardParts

    [void]$yourPc.Children.Add($cards)

    if ($stripIds.Count -gt 0) {
        $strip = New-GuiHomeStrip -Ids $stripIds -Labels $labels -Optional $optional

        foreach ($id in $stripIds) {
            $script:HomeFacts[$id] = $strip.Parts[$id]
            $script:HomeFactInfo[$id] = [PSCustomObject]@{ Label = [string]$labels[$id] }
        }

        [void]$yourPc.Children.Add($strip.Card)
    }

    # Fora da tela, "Seu PC" não recebe leitura: os fatos dele não teriam onde aparecer.
    if (-not (Add-GuiHomePart -Element $yourPc -Name (Get-WinForgeText 'Seu PC'))) {
        $script:HomeFacts = @{}
    }

    # O que o TechInfoCare já fez neste PC: só aparece com algo anotado (uma manutenção, uma mudança).
    $summary = New-GuiValueSummary
    if ($null -ne $summary) { [void](Add-GuiHomePart -Element $summary -Name (Get-WinForgeText 'Histórico neste PC')) }

    # Enquanto faltar o atalho, o monitor ou a manutenção agendada: a configuração inicial, no fim da página. Ela entra
    # quando se sabe se a tarefa existe (a leitura do Início, ou a última leitura, Update-GuiSetupCard).
    $script:HomeSetup = New-Object System.Windows.Controls.StackPanel
    $script:HomeSetupKey = $null
    [void]$contentPanel.Children.Add($script:HomeSetup)

    if ($Rerender -and $null -ne $pending) {
        # Numa atualização, os cartões que a leitura nova ainda não alcançou continuam com a anterior (e a nota também).
        $shown = $false

        if ($pending.Refresh -and $null -ne $script:HomeLastSnapshot) {
            try { Show-GuiHomeResult -Snapshot $script:HomeLastSnapshot; $shown = $true } catch { $script:HomeLastSnapshot = $null }
        }

        if (-not $shown) { Update-GuiHealthCard -Health $null }

        foreach ($fact in @($pending.Facts)) { Set-GuiHomeFact -Fact $fact }
        if ($null -ne $pending.ScheduleSetup) { Update-GuiSetupCard -ScheduleDone ([bool]$pending.ScheduleSetup) }

        # Os avisos vêm da primeira etapa: depois dela, valem os da leitura nova.
        if ($pending.Next -gt 0 -or -not $pending.Refresh) {
            $script:HomeBanner.Children.Clear()
            Add-GuiHomeNotices -Notices $pending.Notices
        }

        # A próxima etapa já está marcada (Invoke-GuiDeferred) e continua nos cartões novos.
        Set-GuiHomeStamp -Text (Get-GuiHomeReadingText -Refresh:([bool]$pending.Refresh)) -CanRefresh $false
        return
    }

    # Voltar ao Início logo depois de uma leitura mostra o que já se sabe. Depois disso (ou depois de uma ação, que pode
    # ter mudado o PC), a última leitura aparece na hora e a nova a atualiza no lugar, cartão por cartão; só a primeira
    # visita começa com os cartões esperando (a barra cinza no lugar do valor).
    $snapshot = $(if ($Rerender) { $script:HomeLastSnapshot } else { Get-GuiHomeSnapshot })
    $stale = ($null -eq $snapshot -and $null -ne $script:HomeLastSnapshot)
    if ($stale) { $snapshot = $script:HomeLastSnapshot }

    if ($null -ne $snapshot) {
        try {
            Show-GuiHomeResult -Snapshot $snapshot
        }
        catch {
            # Uma leitura guardada que não pode ser mostrada falharia igual em toda visita: ela é descartada e o PC é lido
            # de novo, em vez de o Início ficar sem leitura até alguém apertar F5.
            $script:HomeSnapshot = $null
            $script:HomeLastSnapshot = $null
            Update-GuiHealthCard -Health $null
            Start-GuiHomeRead
            return
        }

        if ($stale) { Start-GuiHomeRead -Refresh }
        return
    }

    Update-GuiHealthCard -Health $null
    Start-GuiHomeRead
}

function Clear-GuiHomeCache {
    # O PC pode ter mudado (uma ação terminou, a pessoa pediu para atualizar): a próxima visita ao Início lê de novo, e
    # uma leitura que já estava em andamento não é guardada ao terminar.
    $script:HomeSnapshot = $null
    $script:HomeCacheVersion++
}

function Get-GuiHomeSnapshot {
    # A última leitura completa, enquanto ainda vale (HomeSnapshotSeconds); uma data no futuro (relógio ajustado) não vale.
    $snapshot = $script:HomeSnapshot

    if ($null -eq $snapshot) { return $null }

    $age = ((Get-Date) - $snapshot.ReadAt).TotalSeconds

    if ($age -lt 0 -or $age -ge $script:HomeSnapshotSeconds) { return $null }

    return $snapshot
}

function Set-GuiHomeStamp {
    # A hora da leitura (ou o andamento dela) e se o Atualizar vale. Fica guardado para a próxima nota de saúde, que
    # refaz a linha, e aparece na nota atual.
    param (
        [Parameter(Mandatory)][string]$Text,
        [bool]$CanRefresh = $false,

        # A hora da leitura que o texto descreve; com ela, o texto acompanha o relógio (Update-GuiHomeStampAge).
        $ReadAt = $null
    )

    $script:HomeStamp = @{ Text = $Text; CanRefresh = $CanRefresh; ReadAt = $ReadAt }

    if ($null -ne $script:HomeStampText) { $script:HomeStampText.Text = $Text }

    if ($null -ne $script:HomeRefreshButton) {
        try { [System.Windows.Automation.AutomationProperties]::SetHelpText($script:HomeRefreshButton, $Text) } catch { Write-Verbose "Leitor de tela: $($_.Exception.Message)" }

        # Desligado, o botão perde o foco do teclado: a nota refeita no fim da leitura o devolve (Get-GuiHomeHealthFocus).
        if (-not $CanRefresh -and $script:HomeRefreshButton.IsKeyboardFocused) { $script:HomeRefreshFocus = $true }
        $script:HomeRefreshButton.IsEnabled = $CanRefresh
    }
}

function New-GuiHomeStampBar {
    # A linha embaixo da frase da nota de saúde: a hora da leitura e o botão de ler de novo, só o ícone (F5 faz o mesmo),
    # com o texto e o estado guardados (HomeStamp). Discreta: o que a página pede ao olhar é a nota e o que fazer.
    $bar = New-Object System.Windows.Controls.StackPanel
    $bar.Orientation = "Horizontal"
    $bar.HorizontalAlignment = "Left"
    $bar.Margin = New-Object System.Windows.Thickness (0, 2, 0, 0)

    $stamp = New-GuiText -Text ([string]$script:HomeStamp.Text) -Size $script:Type.Caption -Color $script:Theme.Dim
    $stamp.VerticalAlignment = "Center"
    $stamp.TextWrapping = "NoWrap"
    [void]$bar.Children.Add($stamp)

    $refresh = New-Object System.Windows.Controls.Button
    $refresh.Style = $window.FindResource("GhostButton")
    $refresh.Content = New-GuiIcon -Name "refresh" -Size 14 -Color $script:Theme.Muted
    $refresh.Padding = New-Object System.Windows.Thickness (6, 4, 6, 4)
    $refresh.Margin = New-Object System.Windows.Thickness (4, 0, 0, 0)
    $refresh.VerticalAlignment = "Center"
    $refresh.ToolTip = (Get-WinForgeText 'Ler o PC de novo (F5)')
    $refresh.IsEnabled = [bool]$script:HomeStamp.CanRefresh
    Set-GuiAutomationName -Element $refresh -Name (Get-WinForgeText 'Ler o estado do PC de novo')

    # O Narrador diz o atalho e, como ajuda, quando foi a leitura ("Atualizado às 14:20"), que fica ao lado, só na tela.
    try {
        [System.Windows.Automation.AutomationProperties]::SetAcceleratorKey($refresh, "F5")
        [System.Windows.Automation.AutomationProperties]::SetHelpText($refresh, [string]$script:HomeStamp.Text)
    }
    catch {
        Write-Verbose "Leitor de tela: $($_.Exception.Message)"
    }

    $refresh.Add_Click({ Request-GuiHomeRefresh })
    [void]$bar.Children.Add($refresh)

    $script:HomeRefreshButton = $refresh
    $script:HomeStampText = $stamp

    return $bar
}

function Get-GuiHomeStampText {
    # "Atualizado às 14:20" para uma leitura de hoje; de outro dia, com o dia ("ontem às", "em 28/10 às"): a janela pode
    # ficar aberta de um dia para o outro, e só a hora enganaria.
    param ([Parameter(Mandatory)][datetime]$ReadAt, [datetime]$Now = (Get-Date))

    $time = Format-WinForgeDateTime -When $ReadAt -Pattern "HH:mm"

    if ($ReadAt.Date -eq $Now.Date) { return (Get-WinForgeText 'Atualizado às {0}' "$time") }
    if ($ReadAt.Date -eq $Now.Date.AddDays(-1)) { return (Get-WinForgeText 'Atualizado ontem às {0}' "$time") }

    return (Get-WinForgeText 'Atualizado em {0} às {1}' "$(Format-WinForgeDateTime -When $ReadAt -Pattern 'dd/MM')" "$time")
}

function Set-GuiHomeFact {
    # Mostra um fato do Início no cartão (ou na parte da linha) dele (Set-GuiHomeCardText).
    param ([Parameter(Mandatory)]$Fact)

    $id = [string]$Fact.Id

    # O que o Início leu da bateria vale também para a página Diagnóstico: o cartão visível diz que há bateria; "Sem
    # bateria" (PC de mesa, nenhuma bateria ou um nobreak) diz que não há. Uma leitura que não terminou não decide nada.
    if ($id -eq "battery") {
        if ([bool]$Fact.Visible) { $script:HasBattery = $true }
        elseif ([string]$Fact.Text -eq (Get-WinForgeText 'Sem bateria')) { $script:HasBattery = $false }
    }

    if (-not $script:HomeFacts.ContainsKey($id)) { return }

    Set-GuiHomeCardText -Parts $script:HomeFacts[$id] -Fact $Fact
}

function Set-GuiHomeCardText {
    <#
    Mostra um fato do Início no cartão de "Seu PC" ou na parte da linha dele (New-GuiHomeCard, New-GuiHomeStrip): o valor
    na cor do nível, o complemento, a barra de uso do disco (com quanto está em uso, Usage), se ele aparece, a frase inteira
    ao passar o mouse e o nome que o leitor de tela fala.
    #>
    param (
        [Parameter(Mandatory)]$Parts,
        [Parameter(Mandatory)]$Fact
    )

    $colors = @{ Normal = $script:Theme.Text; Ok = $script:Theme.Ok; Warn = $script:Theme.Warn; Muted = $script:Theme.Muted }
    $level = [string]$Fact.Level
    $text = [string]$Fact.Text
    $shown = [string](Get-WinForgeJsonValue -Object $Fact -Name "Value" -Default $text)
    $more = [string](Get-WinForgeJsonValue -Object $Fact -Name "Detail" -Default "")

    # O valor fica sozinho no cartão: começa em maiúscula ("há 5 horas" vira "Há 5 horas").
    $Parts.Value.Text = ConvertTo-WinForgeHeadline -Text $shown
    $Parts.Value.Foreground = New-GuiBrush $(if ($colors.ContainsKey($level)) { $colors[$level] } else { $script:Theme.Text })
    $Parts.Value.Visibility = "Visible"
    $Parts.ValueBox.Visibility = "Visible"
    $Parts.Skeleton.Visibility = "Collapsed"

    if ($null -ne $Parts.Detail) {
        $Parts.Detail.Text = $more
        $Parts.Detail.Visibility = $(if ([string]::IsNullOrEmpty($more)) { "Collapsed" } else { "Visible" })
    }

    if ($null -ne $Parts.Track) {
        # A barra de uso só com um número de 0 a 100 (uma leitura que falhou não tem barra).
        $usage = Get-WinForgeJsonValue -Object $Fact -Name "Usage" -Default $null
        $percent = -1.0
        if ($null -ne $usage -and -not [double]::TryParse([string]$usage, [System.Globalization.NumberStyles]::Float, [System.Globalization.CultureInfo]::InvariantCulture, [ref]$percent)) { $percent = -1.0 }

        if ($null -ne $usage -and $percent -ge 0 -and $percent -le 100) {
            $Parts.UsedColumn.Width = New-Object System.Windows.GridLength ($percent, [System.Windows.GridUnitType]::Star)
            $Parts.FreeColumn.Width = New-Object System.Windows.GridLength ((100.0 - $percent), [System.Windows.GridUnitType]::Star)
            $Parts.Fill.Background = New-GuiBrush $(if ($level -eq "Warn") { $script:Theme.Warn } else { $script:Theme.Bar })
            $Parts.Extra.Text = (Get-WinForgeText '{0}% em uso' "$([int]$percent)")
            $Parts.Extra.Visibility = "Visible"
            $Parts.Track.Visibility = "Visible"
        }
        else {
            $Parts.Extra.Visibility = "Collapsed"
            $Parts.Track.Visibility = "Collapsed"
        }
    }

    $Parts.Card.ToolTip = $text

    # Partes que não se aplicam a este PC (bateria em desktop) saem da tela.
    $Parts.Holder.Visibility = $(if ($Fact.Visible) { "Visible" } else { "Collapsed" })

    # O leitor de tela lê o nome do botão no lugar do conteúdo: a frase inteira precisa estar nele.
    $name = "$($Parts.Label): $text"
    if (-not [string]::IsNullOrEmpty($Parts.Opens)) { $name += (Get-WinForgeText '. Abre: {0}' "$($Parts.Opens)") }
    Set-GuiAutomationName -Element $Parts.Card -Name $name

    # O texto novo pode não caber mais lado a lado (ou voltar a caber): a linha ou a fileira refaz as colunas.
    if ($null -ne $Parts.Strip) { Update-GuiHomeStripLayout -Strip $Parts.Strip }
    elseif ($null -ne $Parts.Grid) { Update-GuiHomeColumns -Grid $Parts.Grid }
}

function Get-GuiSavedAntivirusMode {
    # Quem protegia o PC na última leitura do Início, guardado nas preferências (Save-GuiAntivirusMode); "" sem registro.
    try {
        $mode = [string](Get-WinForgeSetting -Name "AntivirusMode" -Default "")
        if ($mode -in @("Active", "Other", "Off", "Passive", "Unavailable")) { return $mode }
    }
    catch {
        Write-Verbose "Antivírus guardado: $($_.Exception.Message)"
    }

    return ""
}

function Save-GuiAntivirusMode {
    # Guarda quem protege o PC, lido pelo Início, para a próxima vez que o TechInfoCare abrir (só quando muda).
    param ([AllowEmptyString()][string]$Mode)

    if ([string]::IsNullOrEmpty($Mode) -or $Mode -eq [string]$script:AntivirusMode) { return }

    $script:AntivirusMode = $Mode
    [void](Set-WinForgeSetting -Name "AntivirusMode" -Value $Mode)
}

function Show-GuiHomeResult {
    # Mostra uma leitura completa: os cartões, a nota de saúde, os avisos e a hora em que foi lida. Uma leitura cuja nota
    # não pôde ser montada (Failed) mostra os cartões e diz isso na nota; mostrada de novo (troca de tema), ela não lê o
    # PC outra vez.
    param ([Parameter(Mandatory)]$Snapshot)

    foreach ($fact in @($Snapshot.Facts)) { Set-GuiHomeFact -Fact $fact }

    # Quem protege o PC, pelo cartão Proteção: com outro antivírus (ou nenhum funcionando), o que só o Defender faz
    # (Verificar vírus) sai da página Segurança. Sem leitura, fica como estava.
    foreach ($fact in @($Snapshot.Facts)) {
        if ($null -ne $fact -and [string](Get-WinForgeJsonValue -Object $fact -Name "Id" -Default "") -eq "security") {
            Save-GuiAntivirusMode -Mode ([string](Get-WinForgeJsonValue -Object $fact -Name "AntivirusMode" -Default ""))
        }
    }

    $failed = [bool](Get-WinForgeJsonValue -Object $Snapshot -Name "Failed" -Default $false)

    # A hora e o botão de ler de novo antes da nota: ela nasce com o botão ligado, que pode receber o foco de volta.
    if ($failed) {
        Set-GuiHomeStamp -Text (Get-WinForgeText 'A leitura não terminou') -CanRefresh $true
    }
    else {
        Set-GuiHomeStamp -Text (Get-GuiHomeStampText -ReadAt $Snapshot.ReadAt) -CanRefresh $true -ReadAt $Snapshot.ReadAt
    }

    if ($failed) { Update-GuiHealthCard -Failed } else { Update-GuiHealthCard -Health $Snapshot.Health }

    $script:HomeBanner.Children.Clear()
    Add-GuiHomeNotices -Notices $Snapshot.Notices

    # A configuração inicial, com o agendamento lido junto (uma leitura de uma versão antiga não o tem: não agendada).
    Update-GuiSetupCard -ScheduleDone ([bool](Get-WinForgeJsonValue -Object $Snapshot -Name "ScheduleSetup" -Default $false))
}

function Update-GuiHomeStampAge {
    # Refaz "Atualizado às 14:20" quando o dia muda com a janela aberta no Início ("ontem às", depois "em 28/10 às").
    # Chamada a cada minuto; não faz nada durante uma leitura, que mostra o andamento.
    param ([datetime]$Now = (Get-Date))

    if ($script:CurrentPage -ne "home" -or $null -ne $script:HomeRead) { return }

    $readAt = $script:HomeStamp["ReadAt"]
    if ($null -eq $readAt) { return }

    $text = Get-GuiHomeStampText -ReadAt $readAt -Now $Now
    if ($text -ne $script:HomeStamp.Text) { Set-GuiHomeStamp -Text $text -CanRefresh ([bool]$script:HomeStamp.CanRefresh) -ReadAt $readAt }
}

function Add-GuiHomeNotices {
    # Os avisos de destaque do Início (por exemplo, TechInfoCare elevado com outra conta), acima da nota de saúde.
    param ([object[]]$Notices = @())

    foreach ($notice in @($Notices | Where-Object { $null -ne $_ })) {
        [void]$script:HomeBanner.Children.Add((New-GuiNotice -Text $notice.Text))
    }
}

function Get-GuiHomeReadingText {
    # O texto da hora da leitura enquanto ela acontece. -Refresh: os cartões já mostram uma leitura anterior, que está
    # sendo atualizada. Sem contagem de etapas: cada cartão já mostra quando chega, e nem toda etapa tem cartão.
    param ([switch]$Refresh)

    if ($Refresh) { return (Get-WinForgeText 'Atualizando...') }

    return (Get-WinForgeText 'Lendo o PC...')
}

function Stop-GuiHomeRead {
    # Uma falha que a leitura não previu (no temporizador ou entre uma etapa e outra) não deixa o Início preso em "Lendo"
    # com o botão de ler de novo desligado: a leitura para, e a hora diz isso, com o botão ligado.
    $script:HomeRead = $null
    $script:HomeReaderOwner = $null
    $script:HomeReaderWaiting = $null

    try { Set-GuiHomeStamp -Text (Get-WinForgeText 'A leitura não terminou') -CanRefresh $true } catch { Write-Verbose "Início: $($_.Exception.Message)" }
}

function Start-GuiHomeRead {
    # Começa a ler o estado do PC para os cartões que estão na tela. Cada etapa roda em um tique do temporizador: a
    # janela responde entre uma e outra e cada cartão aparece assim que a etapa dele termina. -Refresh: os cartões já
    # mostram a leitura anterior, que a nova troca no lugar.
    param ([switch]$Refresh)

    $steps = @(Get-WinForgeHomeSteps)

    $script:HomeRead = [PSCustomObject]@{
        Steps = $steps; Next = 0; Facts = @(); Notices = @(); Issues = @(); Unread = @(); Failed = $false
        Version = $script:HomeCacheVersion; Refresh = [bool]$Refresh; ScheduleSetup = $null
    }

    Set-GuiHomeStamp -Text (Get-GuiHomeReadingText -Refresh:$Refresh) -CanRefresh $false
    Invoke-GuiDeferred -Action { Step-GuiHomeRead }
}

function Step-GuiHomeRead {
    # A próxima etapa da leitura do Início: no leitor em segundo plano quando ele existe, senão aqui mesmo.
    $read = $script:HomeRead

    if ($null -eq $read) { return }

    if ($script:CurrentPage -ne "home") {
        # A pessoa saiu do Início no meio da leitura: a próxima visita começa outra.
        $script:HomeRead = $null
        return
    }

    try {
        if (Start-GuiHomeBackgroundStep -Read $read) { return }
    }
    catch {
        Stop-GuiHomeRead
        return
    }

    try {
        $result = Read-WinForgeHomeStep -Name ([string]$read.Steps[$read.Next])
    }
    catch {
        $result = $null
    }

    try {
        Receive-GuiHomeStep -Read $read -Result $result -Failed:($null -eq $result)
    }
    catch {
        Stop-GuiHomeRead
    }
}

function Receive-GuiHomeStep {
    # Uma etapa terminou: os cartões dela são preenchidos e a próxima começa (ou a leitura termina). O resultado de uma
    # leitura que não vale mais (a pessoa saiu do Início ou pediu outra) é descartado.
    param ($Read, $Result = $null, [switch]$Failed)

    if ($null -eq $Read -or -not [object]::ReferenceEquals($Read, $script:HomeRead)) { return }

    if ($script:CurrentPage -ne "home") {
        $script:HomeRead = $null
        return
    }

    if ($Failed -or $null -eq $Result) {
        $Read.Failed = $true
    }
    else {
        try {
            foreach ($fact in @($Result.Facts)) { Set-GuiHomeFact -Fact $fact }

            # Os avisos aparecem assim que a etapa deles termina (o da conta diferente vem da primeira), e não só no fim:
            # a página desce uma vez, logo no começo, em vez de empurrar tudo quando a pessoa já está lendo. Ao ler de
            # novo, o aviso da leitura anterior sai na primeira etapa, para não aparecer duas vezes.
            if ($Read.Next -eq 0) { $script:HomeBanner.Children.Clear() }
            Add-GuiHomeNotices -Notices $Result.Notices

            $Read.Facts += @($Result.Facts)
            $Read.Notices += @($Result.Notices)
            $Read.Issues += @($Result.Issues)
            $Read.Unread += @($Result.Unread)

            # A etapa da manutenção agendada diz também se ela está agendada para esta pasta: a configuração inicial
            # aparece agora, sem consultar o Agendador de Tarefas na thread da janela.
            if ($null -ne $Result.PSObject.Properties["ScheduleSetup"]) {
                $Read.ScheduleSetup = [bool]$Result.ScheduleSetup
                Update-GuiSetupCard -ScheduleDone $Read.ScheduleSetup
            }
        }
        catch {
            $Read.Failed = $true
        }
    }

    $Read.Next++

    if ($Read.Next -lt $Read.Steps.Count) {
        Invoke-GuiDeferred -Action { Step-GuiHomeRead }
        return
    }

    Complete-GuiHomeRead
}

function Start-GuiHomeBackgroundStep {
    # Entrega a próxima etapa ao leitor em segundo plano. $false quando não há leitor (ele não abriu neste PC): a etapa
    # roda na thread da janela.
    param ($Read)

    if ($script:HomeReaderBroken) { return $false }

    if ($null -eq $script:HomeReader) {
        try {
            $script:HomeReader = New-WinForgeGuiReader -ModuleRoot $moduleRoot -Modules @(Get-WinForgeHomeReaderModules)
        }
        catch {
            $script:HomeReaderBroken = $true
            return $false
        }
    }

    $script:HomeReaderWaiting = $Read
    Update-GuiHomeReader
    return $true
}

function Update-GuiHomeReader {
    # O temporizador do leitor: recolhe a etapa que terminou, começa a que está esperando e para quando não há nada. Uma
    # etapa presa (WMI que não responde) não segura o Início: passado o limite, o leitor é descartado (outro abre na
    # próxima etapa) e a etapa conta como não lida.
    $reader = $script:HomeReader
    $owner = $script:HomeReaderOwner

    if ($null -ne $owner -and $null -ne $reader) {
        $done = Receive-WinForgeGuiRead -Reader $reader

        if ($null -eq $done -and (Get-WinForgeGuiReadSeconds -Reader $reader) -ge $script:HomeStepTimeoutSeconds) {
            Close-WinForgeGuiReader -Reader $reader
            $script:HomeReader = $null
            $reader = $null
            $done = [PSCustomObject]@{ Output = @(New-WinForgeHomeStepFailure -Name $owner.Name); Failed = $false }
        }

        if ($null -ne $done) {
            $script:HomeReaderOwner = $null
            $result = @($done.Output | Where-Object { $null -ne $_ -and $null -ne $_.PSObject.Properties["Facts"] }) | Select-Object -Last 1

            if ($null -eq $result -and $null -ne $reader) {
                # O leitor terminou sem resultado: Read-WinForgeHomeStep nunca lança erro, então quem falhou foi o leitor
                # (os módulos não carregaram nele, por exemplo), e falharia igual nas outras etapas. Ele é descartado, e
                # esta etapa e as próximas rodam aqui mesmo, em vez de todos os cartões dizerem "Não foi possível ler".
                Close-WinForgeGuiReader -Reader $reader
                $script:HomeReader = $null
                $script:HomeReaderBroken = $true
                Invoke-GuiDeferred -Action { Step-GuiHomeRead }
            }
            else {
                Receive-GuiHomeStep -Read $owner.Read -Result $result -Failed:($done.Failed -or $null -eq $result)
            }
        }
    }

    $waiting = $script:HomeReaderWaiting

    if ($null -eq $script:HomeReaderOwner -and $null -ne $waiting) {
        $script:HomeReaderWaiting = $null

        if ([object]::ReferenceEquals($waiting, $script:HomeRead) -and $script:CurrentPage -eq "home" -and $waiting.Next -lt $waiting.Steps.Count) {
            $name = [string]$waiting.Steps[$waiting.Next]
            $started = $false

            try {
                if ($null -eq $script:HomeReader) {
                    $script:HomeReader = New-WinForgeGuiReader -ModuleRoot $moduleRoot -Modules @(Get-WinForgeHomeReaderModules)
                }

                $started = Start-WinForgeGuiRead -Reader $script:HomeReader -Command "Read-WinForgeHomeStep" -Arguments @{ Name = $name }
            }
            catch {
                $script:HomeReaderBroken = $true
            }

            if ($started) {
                $script:HomeReaderOwner = [PSCustomObject]@{ Read = $waiting; Name = $name }
            }
            else {
                # Sem leitor: a etapa roda aqui mesmo, no próximo tique.
                $script:HomeReaderBroken = $true
                Invoke-GuiDeferred -Action { Step-GuiHomeRead }
            }
        }
    }

    if ($null -eq $script:HomeReaderOwner) { $script:HomeReaderTimer.Stop() } else { $script:HomeReaderTimer.Start() }
}

function Complete-GuiHomeRead {
    $read = $script:HomeRead
    $script:HomeRead = $null

    if ($null -eq $read) { return }

    $built = $null

    try {
        # Um cartão cuja etapa falhou por inteiro não fica esperando para sempre (o da bateria, que só existe em
        # alguns PCs, continua escondido); se ele entra na nota, a nota diz que ele ficou de fora.
        $known = @($read.Facts | ForEach-Object { [string]$_.Id })
        $optional = @(Get-WinForgeHomeOptionalFacts)
        $scored = @(Get-WinForgeHomeScoredFacts)
        $unread = @($read.Unread)
        $missing = @()

        # Esses cartões também entram na leitura guardada: mostrada de novo (na volta ao Início ou na troca de tema), ela
        # diz "Não foi possível ler", e não volta a esperar.
        foreach ($id in @($script:HomeFacts.Keys)) {
            if ($id -notin $known) {
                $fact = [PSCustomObject]@{ Id = $id; Text = (Get-WinForgeText 'Não foi possível ler'); Level = "Muted"; Visible = ($id -notin $optional) }
                Set-GuiHomeFact -Fact $fact
                $missing += $fact
                if ($id -in $scored) { $unread += $script:HomeFactInfo[$id].Label }
            }
        }

        # Sem a etapa da manutenção agendada (falhou ou passou do prazo), ela conta como não agendada, como quando o
        # Agendador de Tarefas não responde.
        $snapshot = [PSCustomObject]@{
            Facts         = @(@($read.Facts) + $missing)
            Notices       = @($read.Notices)
            Health        = $null
            ReadAt        = (Get-Date)
            Failed        = $false
            ScheduleSetup = [bool]$read.ScheduleSetup
        }

        # Os cartões ficam guardados mesmo que a nota não possa ser montada: a troca de tema mostra de novo o que foi
        # lido (com a nota dizendo que falhou), em vez de ler o PC outra vez.
        $built = $snapshot
        $script:HomeLastSnapshot = $snapshot
        $snapshot.Health = Get-WinForgeHealthScore -Issues $read.Issues -Unread $unread

        Show-GuiHomeResult -Snapshot $snapshot

        # Só uma leitura que pôde ser mostrada fica guardada. Como a mais recente, sempre; como a que vale por 30
        # segundos, não quando houve falha inesperada, nem quando começou antes de o PC mudar (uma ação terminou no meio
        # dela e descartou o que estava guardado): a próxima visita lê de novo.
        $current = (-not $read.Failed -and $read.Version -eq $script:HomeCacheVersion)
        $script:HomeSnapshot = $(if ($current) { $snapshot } else { $null })
        $script:HomeLastSnapshot = $snapshot
    }
    catch {
        # A nota não pôde ser montada: o cartão diz isso e mantém a hora e o botão de ler de novo (ligado).
        $script:HomeSnapshot = $null
        if ($null -ne $built) { $built.Failed = $true; $built.Health = $null }

        Set-GuiHomeStamp -Text (Get-WinForgeText 'A leitura não terminou') -CanRefresh $true

        try { Update-GuiHealthCard -Failed } catch { Write-Verbose "Nota de saúde: $($_.Exception.Message)" }
    }

    # O leitor de tela ouve a frase nova da nota, que chegou sem a pessoa pedir. Só quando uma leitura termina: ao voltar
    # ao Início com a leitura guardada, a frase já está na tela, e anunciá-la de novo a cada visita repetiria a página.
    if ($null -ne $script:HomeHeadline) {
        try { Send-GuiAnnouncement -Element $script:HomeHeadline } catch { Write-Verbose "Leitor de tela: $($_.Exception.Message)" }
    }
}

function Request-GuiHomeRefresh {
    # Ler de novo (o botão ao lado da hora, ou F5): lê no lugar, sem refazer a página; os cartões mantêm o valor antigo
    # até a etapa deles terminar. Com uma leitura em andamento, o pedido é ignorado, a não ser com Force (uma ação acabou
    # de terminar).
    param ([switch]$Force)

    if ($script:CurrentPage -ne "home") { return }

    if ($null -ne $script:HomeRead -and -not $Force) { return }

    Clear-GuiHomeCache
    Start-GuiHomeRead -Refresh:($null -ne $script:HomeLastSnapshot)
}

function Get-GuiHomeFocusKey {
    # Como achar de novo um botão da nota de saúde depois de ela ser refeita: pelo item ou ponto que ele abre (Id), ou o
    # botão de ler de novo.
    param ($Element)

    if ($null -eq $Element) { return "" }
    if ([object]::ReferenceEquals($Element, $script:HomeRefreshButton)) { return "refresh" }

    $tag = $Element.Tag
    if ($null -ne $tag -and $null -ne $tag.PSObject.Properties["Id"] -and [string]$tag.Id) { return "id:$($tag.Id)" }

    return "first"
}

function Get-GuiHomeHealthFocus {
    # O botão da nota de saúde com o foco do teclado (Get-GuiHomeFocusKey), ou "" quando o foco está fora dela. O botão de
    # ler de novo desligado na leitura (HomeRefreshFocus) deixou o foco em nenhum elemento ou num que contém a nota: ele
    # volta a esse botão. Um foco que a pessoa levou para outro lugar fica onde está.
    try {
        $focused = [System.Windows.Input.Keyboard]::FocusedElement
        $lost = [bool]$script:HomeRefreshFocus
        $script:HomeRefreshFocus = $false

        if ($null -eq $script:HomeHealth) { return "" }
        if ($lost -and ($null -eq $focused -or ($focused -is [System.Windows.Media.Visual] -and $focused.IsAncestorOf($script:HomeHealth)))) { return "refresh" }
        if (-not ($focused -is [System.Windows.DependencyObject])) { return "" }
        if (-not $script:HomeHealth.IsAncestorOf($focused)) { return "" }

        return (Get-GuiHomeFocusKey -Element $focused)
    }
    catch {
        return ""
    }
}

function Restore-GuiHomeHealthFocus {
    # Põe o foco no botão da nota refeita que corresponde ao de antes; sem ele (o ponto foi resolvido), no primeiro botão
    # dela, para o teclado continuar ali, e não voltar ao começo da janela.
    param ([Parameter(Mandatory)][string]$Key)

    # Os botões na ordem da árvore, que é a do Tab: Verificar o PC, Otimizar, ler de novo e os dos pontos.
    $buttons = New-Object System.Collections.ArrayList
    $stack = New-Object System.Collections.Stack
    $stack.Push($script:HomeHealth)

    while ($stack.Count -gt 0) {
        $node = $stack.Pop()

        if ($node -is [System.Windows.Controls.Button]) { [void]$buttons.Add($node); continue }

        $next = @()
        if ($node -is [System.Windows.Controls.Panel]) { $next = @($node.Children | ForEach-Object { $_ }) }
        elseif ($node -is [System.Windows.Controls.Decorator]) { if ($null -ne $node.Child) { $next = @($node.Child) } }
        elseif ($node -is [System.Windows.Controls.ContentControl] -and $node.Content -is [System.Windows.UIElement]) { $next = @($node.Content) }

        for ($i = $next.Count - 1; $i -ge 0; $i--) { $stack.Push($next[$i]) }
    }

    $enabled = @($buttons | Where-Object { $_.IsEnabled })
    $target = $null

    foreach ($candidate in $enabled) {
        if ((Get-GuiHomeFocusKey -Element $candidate) -eq $Key) { $target = $candidate; break }
    }

    if ($null -eq $target -and $enabled.Count -gt 0) { $target = $enabled[0] }

    if ($null -ne $target) {
        try { [void]$target.Focus() } catch { Write-Verbose "Foco: $($_.Exception.Message)" }
    }
}
