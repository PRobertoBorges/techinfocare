# SPDX-License-Identifier: GPL-3.0-only
# Copyright (C) 2026 Guilherme Henn

# As perguntas de uma ação dentro da janela: botões, listas de marcação e texto, e a conta do tamanho delas
# (Update-GuiPromptFit), que deixa as respostas sempre à vista.
#
# Uma parte do TechInfoCare.Gui.ps1, que a carrega: usa as variáveis dele (os elementos da janela e o estado).

function Set-GuiPromptState {
    # Enquanto a ação espera uma resposta, a barra de progresso some e o status diz isso; o que a tela mostra em volta da
    # pergunta (o cartão do andamento, o resumo, a etapa no alto da pergunta) é decidido por Update-GuiPromptFit.
    param ([bool]$Shown)

    if ($Shown) {
        $runProgress.Visibility = "Collapsed"
        $progressText.Visibility = $(if ([string]::IsNullOrEmpty($progressText.Text)) { "Collapsed" } else { "Visible" })

        # Sem nada à vista no resumo (nada feito ainda, ou o que havia foi para dentro da pergunta) e sem andamento, o
        # cartão do andamento sai e a pergunta fica no alto.
        if (-not (Test-GuiSummaryHasVisibleRows) -and [string]::IsNullOrEmpty($progressText.Text)) {
            $runHero.Visibility = "Collapsed"
        }

        Set-GuiRunStatus -Text (Get-WinForgeText 'Esperando a sua resposta') -DotColor $script:Theme.Warn
    }
    else {
        Restore-GuiAroundPrompt
        Set-GuiRunStatus -Text (Get-WinForgeText 'Em execução') -DotColor $script:Theme.Accent
    }
}

function Restore-GuiAroundPrompt {
    # Desfaz o que a pergunta mudou em volta dela: o cartão do andamento, o resumo (inteiro de novo, com as linhas que
    # tinham ido para dentro da pergunta), a barra de progresso e a altura do cartão da pergunta.
    Clear-GuiPromptContext
    $promptStep.Visibility = "Collapsed"
    Resize-GuiPromptRoom
    Switch-GuiPromptBodyScroll -On $false
    $runProgress.Visibility = "Visible"
    $progressText.Visibility = "Visible"
    $runHero.Visibility = "Visible"
    $activityPanel.Visibility = $(if ($script:ActivityEntries.Count -gt 0) { "Visible" } else { "Collapsed" })
    $promptBar.MaxHeight = [double]::PositiveInfinity
    Update-GuiSummaryHeight

    try { $activityScroll.ScrollToEnd() } catch { Write-Verbose "Resumo: $($_.Exception.Message)" }
}

function Set-GuiPromptContext {
    # O contexto da pergunta: o que a ação disse desde o último título (a pasta e o tamanho dela, o que deixa de abrir com
    # o Windows, por que reiniciar), no máximo as 4 últimas linhas, vai para dentro do cartão, junto da pergunta. No
    # resumo, essas linhas ficam escondidas enquanto a pergunta está na tela (não aparecem duas vezes) e voltam depois.
    # Depois de uma lista longa de dados (o que o Verificar o PC encontrou), só as mensagens vão para o cartão: quatro
    # linhas soltas do fim da lista ("Reinício pendente: não") não explicam a pergunta, e a lista inteira fica no resumo.
    param ([string]$Label = "")

    Clear-GuiPromptContext
    Hide-GuiRepeatedNote -Label $Label
    $promptContext.Children.Clear()

    $entries = $script:ActivityEntries
    $count = $entries.Count
    $start = $count

    while ($start -gt 0 -and [string]$entries[$start - 1].Kind -notin @("Section", "Step", "Phase")) { $start-- }

    $picked = @(for ($i = $start; $i -lt $count; $i++) { $i })
    if ($picked.Count -gt 4) { $picked = @($picked | Where-Object { [string]$entries[$_].Kind -ne "Fact" }) }

    foreach ($i in @($picked | Select-Object -Last 4)) {
        [void]$promptContext.Children.Add((New-GuiActivityRow -Entry $entries[$i]))

        if ($i -lt $activityList.Children.Count) {
            $row = $activityList.Children[$i]
            $row.Visibility = "Collapsed"
            [void]$script:PromptContextHidden.Add(@{ Row = $row; Entry = $entries[$i] })
        }
    }

    $script:PromptNotes = @{
        Label   = $Label
        Entries = @($script:PromptContextHidden | ForEach-Object { $_.Entry } | Where-Object { [string]$_.Kind -in @("Warn", "Info") })
        Last    = $(if ($count -gt 0) { $entries[$count - 1] } else { $null })
    }

    $promptContext.Visibility = $(if ($promptContext.Children.Count -gt 0) { "Visible" } else { "Collapsed" })
}

function Hide-GuiRepeatedNote {
    # A mesma pergunta outra vez, com um aviso novo (Procurar de novo sem um pendrive, um caminho que não existe): o da vez
    # anterior sai do resumo, em vez de os dois se empilharem até empurrar as respostas. Os detalhes técnicos têm todos.
    param ([string]$Label = "")

    $last = $script:PromptNotes
    if ($null -eq $last -or -not $Label -or [string]$last.Label -ne $Label) { return }

    $entries = $script:ActivityEntries
    $fresh = @(for ($i = $entries.IndexOf($last.Last) + 1; $i -lt $entries.Count; $i++) { if ([string]$entries[$i].Kind -in @("Warn", "Info")) { $i } })
    if ($fresh.Count -eq 0) { return }

    foreach ($entry in @($last.Entries)) {
        $index = $entries.IndexOf($entry)
        if ($index -lt 0 -or $index -ge $activityList.Children.Count) { continue }

        $entries.RemoveAt($index)
        $activityList.Children.RemoveAt($index)
    }
}

function Clear-GuiPromptContext {
    foreach ($hidden in @($script:PromptContextHidden)) { $hidden.Row.Visibility = "Visible" }
    $script:PromptContextHidden.Clear()
}

function Clear-GuiAnsweredWarning {
    # Respondida uma pergunta que apaga algo sem volta, os avisos dela ("os itens são removidos em definitivo", "para salvar
    # algo antes...") não voltam ao resumo: depois da resposta, eles não valem mais. Os dados ficam, e os detalhes técnicos
    # têm tudo.
    foreach ($hidden in @($script:PromptContextHidden)) {
        if ([string]$hidden.Entry.Kind -notin @("Warn", "Info")) { continue }

        $script:ActivityEntries.Remove($hidden.Entry)
        $activityList.Children.Remove($hidden.Row)
        $script:PromptContextHidden.Remove($hidden)
    }
}

function Close-GuiAnsweredPrompt {
    # A pergunta foi respondida: ela sai da tela, e o relógio da ação volta a andar.
    $script:RunWaited += (Get-Date) - $script:PromptShownAt
    $script:PromptShownAt = $null
    $script:ShownPrompt = $null
    $promptBar.Visibility = "Collapsed"
    $runElapsed.Visibility = "Visible"
}

function Test-GuiSummaryHasVisibleRows {
    # Sobrou alguma linha à vista no resumo (sem contar as que foram para dentro da pergunta)?
    return (($script:ActivityEntries.Count - $script:PromptContextHidden.Count) -gt 0)
}

function Get-GuiClosedDetailsHeight {
    # A altura que o cartão dos detalhes técnicos pede fechado. Com uma lista longa na pergunta, sobra pouco lugar para ele,
    # e a altura à vista já é a cortada: a medida livre diz quanto reservar para ele aparecer inteiro.
    if ($detailsCard.Visibility -ne "Visible") { return 0.0 }

    $height = [double]$detailsCard.ActualHeight

    try {
        if ([double]$runView.ActualWidth -gt 0) {
            $detailsCard.Measure((New-Object System.Windows.Size ([double]$runView.ActualWidth, [double]::PositiveInfinity)))
            $height = [Math]::Max($height, [double]$detailsCard.DesiredSize.Height)
            $detailsCard.InvalidateMeasure()
        }
    }
    catch {
        Write-Verbose "Altura dos detalhes técnicos: $($_.Exception.Message)"
    }

    return $height
}

function Get-GuiPromptLayoutNow {
    <#
    As medidas da tela agora em Get-WinForgePromptLayout. Uma lista (ou opções em linha) pede pelo menos 40% da altura da
    tela, e o resumo cede antes dela. Abertos, os detalhes técnicos ficam com o cabeçalho e um pedaço da saída, que cede
    espaço antes do resumo e da lista; fechados, só com o cabeçalho.
    O painel em volta já limita o cartão ao fim da tela; a conta precisa das medidas sem limite: o cartão é medido de
    novo com altura livre (e volta a ser medido pelo painel na próxima passada), e a lista conta inteira (a altura do
    conteúdo dela, ExtentHeight). O resto do cartão (a pergunta, o filtro, os botões) é o cartão menos a lista. O que está
    à vista é lido em Visibility, que muda na hora, e não em IsVisible, que depende da tela já desenhada: uma lista medida
    como vazia faria o cartão inteiro parecer "a pergunta sem a lista", e ele ficaria do tamanho da lista, sem rolar.
    #>
    $details = $(if ($script:DetailsOpen) { [double]$detailsToggle.ActualHeight + 18 + 150 } else { Get-GuiClosedDetailsHeight })
    $detailsMin = $(if ($script:DetailsOpen) { [double]$detailsToggle.ActualHeight + 26 } else { $details })
    if ($detailsCard.Visibility -ne "Visible") { $details = 0.0; $detailsMin = 0.0 }

    $scroll = $null
    if ($promptListScroll.Visibility -eq "Visible") { $scroll = $promptListScroll }
    elseif ($promptOptionsScroll.Visibility -eq "Visible") { $scroll = $promptOptionsScroll }

    $prompt = [double]$promptBar.ActualHeight
    $list = 0.0
    $rows = 0.0

    if ($promptBodyScroll.Focusable) {
        # A pergunta inteira rola: quem encolhe é ela, e a lista aparece inteira lá dentro.
        $list = [Math]::Max([double]$promptBodyScroll.ExtentHeight, [double]$promptBodyScroll.ActualHeight)
    }
    elseif ($null -ne $scroll) {
        $list = [Math]::Max([double]$scroll.ExtentHeight, [double]$scroll.ActualHeight)

        # As duas primeiras linhas inteiras, com a margem do alto da lista: menos que isso não deixa ver que é uma lista. Uma
        # lista de até duas linhas aparece inteira.
        $panel = $(if ($scroll -eq $promptListScroll) { $promptList } else { $promptOptions })
        $first = @($panel.Children | Where-Object { $_.Visibility -eq "Visible" } | Select-Object -First 3)
        $rows = $(if ($first.Count -le 2) { $list } else { [double]$panel.Margin.Top + [double]$first[0].DesiredSize.Height + [double]$first[1].DesiredSize.Height })

        $prompt = $prompt - [double]$scroll.ActualHeight + $list
    }

    # Espremido abaixo da pergunta sem a lista (janela baixa), o cartão à vista esconde o tamanho do resto: a altura livre
    # diz. Sem conseguir medir, fica a conta acima.
    try {
        if ([double]$promptBar.ActualWidth -gt 0) {
            $promptBar.Measure((New-Object System.Windows.Size ([double]$promptBar.ActualWidth, [double]::PositiveInfinity)))
            $free = [double]$promptBar.DesiredSize.Height - [double]$promptBar.Margin.Top - [double]$promptBar.Margin.Bottom
            $promptBar.InvalidateMeasure()
            if ($free -gt $prompt) { $prompt = $free }
        }
    }
    catch {
        Write-Verbose "Altura livre da pergunta: $($_.Exception.Message)"
    }

    $view = Get-GuiRunViewHeight
    $minList = $(if ($list -gt 0) { [Math]::Max(160.0, [Math]::Floor(0.4 * $view)) } else { 160.0 })
    $summary = $(if ($runHero.Visibility -eq "Visible" -and $activityPanel.Visibility -eq "Visible") { [double]$activityScroll.ActualHeight } else { 0.0 })

    return (Get-WinForgePromptLayout -ViewHeight $view `
        -PromptTop $promptBar.TranslatePoint((New-Object System.Windows.Point (0, 0)), $runView).Y `
        -Margin $promptBar.Margin.Bottom -DetailsHeight $details -DetailsMinHeight $detailsMin -PromptHeight $prompt `
        -ListHeight $list -SummaryHeight $summary -MinList $minList -MinRows $rows)
}

function Resize-GuiPromptRoom {
    <#
    O que sai do caminho da pergunta numa janela pequena para ela (Update-GuiPromptFit). HideDetails: os detalhes técnicos
    (abertos à mão com a pergunta na tela, eles ficam). Title: o nome da ação no tamanho dele (0), no de subtítulo (1) ou no
    do texto (2), sem a linha "Esperando a sua resposta". HideRows: quantas linhas repetidas do resumo saem, da mais antiga
    para a mais nova; os avisos ficam, porque a resposta depende deles. Tight: a pergunta no tamanho do texto comum e a tela
    com metade das margens. Sem parâmetros, tudo volta.
    #>
    param ([bool]$HideDetails = $false, [int]$Title = 0, [int]$HideRows = 0, [bool]$Tight = $false)

    $detailsCard.Visibility = $(if ($HideDetails -and -not ($script:DetailsOpen -and $script:DetailsByHand)) { "Collapsed" } else { "Visible" })
    Resize-GuiRunTitle -Size $(@("TitleSize", "SubtitleSize", "BodySize")[$Title])

    if ($Tight -ne $script:PromptTight) {
        $script:PromptTight = $Tight
        $promptLabel.SetResourceReference([System.Windows.Controls.TextBlock]::FontSizeProperty, $(if ($Tight) { "BodySize" } else { "BodyLargeSize" }))
        $runView.Margin = $(if ($Tight) { New-Object System.Windows.Thickness (36, 14, 36, 8) } else { New-Object System.Windows.Thickness (36, 28, 36, 24) })
        $promptBar.Margin = New-Object System.Windows.Thickness (0, 0, 0, $(if ($Tight) { 0 } else { 14 }))
    }

    $shown = 0

    foreach ($row in @($promptContext.Children)) {
        $hide = ($HideRows -gt 0 -and [string]$row.Tag -notin @("Warn", "Bad"))
        $row.Visibility = $(if ($hide) { "Collapsed" } else { "Visible" })
        if ($hide) { $HideRows-- } else { $shown++ }
    }

    $promptContext.Visibility = $(if ($shown -gt 0) { "Visible" } else { "Collapsed" })
}

function Resize-GuiRunTitle {
    # O nome da ação no alto da tela de execução: no tamanho dele, ou menor, enquanto uma pergunta precisa do espaço.
    param ([ValidateSet("TitleSize", "SubtitleSize", "BodySize")][string]$Size)

    if ($Size -eq $script:RunTitleSize) { return }

    $script:RunTitleSize = $Size
    $full = ($Size -eq "TitleSize")
    $runTitle.SetResourceReference([System.Windows.Controls.TextBlock]::FontSizeProperty, $Size)
    $runStatusRow.Visibility = $(if ($full) { "Visible" } else { "Collapsed" })
    $runHeader.Margin = New-Object System.Windows.Thickness (0, 0, 0, $(if ($full) { 18 } else { 10 }))
    Resize-GuiRunHeader
}

function Resize-GuiRunHeader {
    # Os botões do alto da tela de execução: ao lado do nome da ação ou embaixo dele.
    Update-GuiSideLayout -Row $runHeader -Side $runHeaderButtons -Top 4 -MinText 130
}

function Resize-GuiResultBody {
    # O botão do próximo passo, no resultado: ao lado da frase ou embaixo dela.
    Update-GuiSideLayout -Row $resultBody -Side $resultAction
}

function Switch-GuiPromptBodyScroll {
    # O último recurso da pergunta: ela rola inteira (a lista aparece toda lá dentro), também com o teclado, e só a caixa de
    # texto e as respostas ficam paradas. Marcar todos e Desmarcar tudo, que são da lista, rolam com ela.
    param ([bool]$On)

    $from = $(if ($On) { $promptButtons } else { $promptListTools })
    $to = $(if ($On) { $promptListTools } else { $promptButtons })
    $focused = [System.Windows.Input.Keyboard]::FocusedElement

    foreach ($button in @($from.Children | Where-Object { [string]$_.Tag.Role -in @("all", "none") })) {
        [void]$from.Children.Remove($button)

        # De volta, no lugar delas: logo depois do botão que confirma (e uma da outra).
        if ($On) { [void]$to.Children.Add($button) } else { $to.Children.Insert($(if ([string]$button.Tag.Role -eq "none" -and $to.Children.Count -gt 2) { 2 } else { 1 }), $button) }

        # Fora do painel por um instante, o botão perde o foco do teclado: quem estava nele continua nele.
        if ($button -eq $focused) { [void]$button.Focus() }
    }

    $promptBodyScroll.VerticalScrollBarVisibility = $(if ($On) { "Auto" } else { "Disabled" })
    $promptBodyScroll.Focusable = $On
    $promptBodyScroll.Margin = New-Object System.Windows.Thickness (-4, -4, -4, $(if ($On) { 10 } else { -4 }))
}

function Request-GuiPromptFit {
    # Refaz a conta do tamanho da pergunta logo depois de a tela ser desenhada (um instante depois): o que muda em volta
    # dela depois de ela aparecer (linhas novas no resumo, a lista desenhada por inteiro) não deixa o cartão passar do fim.
    if ($null -eq $script:PromptFitTimer) { return }

    $script:PromptFitTimer.Stop()
    $script:PromptFitTimer.Start()
}

function Get-GuiPromptLayoutIn {
    # As medidas da pergunta com o que Room tira do caminho (os parâmetros de Resize-GuiPromptRoom).
    param ([hashtable]$Room = @{})

    Resize-GuiPromptRoom @Room
    Sync-GuiRunViewLayout

    return (Get-GuiPromptLayoutNow)
}

function Test-GuiPromptFit {
    # Se a pergunta cabe: os botões, duas linhas da lista e o cartão dos detalhes, que cortado na borda não serve.
    param ([Parameter(Mandatory)]$Layout)

    return (-not $Layout.Cramped -and -not $Layout.Tight -and -not ($Layout.DetailsCut -and $detailsCard.Visibility -eq "Visible"))
}

function Update-GuiPromptFit {
    <#
    A tela de execução não rola, e os botões da pergunta têm de ficar sempre à vista, em qualquer tamanho de janela: o
    cartão da pergunta fica limitado ao espaço que sobra até os detalhes técnicos (dentro dele, só a lista encolhe e
    rola), e o resumo acima encolhe antes quando a lista ficaria apertada (Get-WinForgePromptLayout). Um resumo com menos
    de três linhas à vista não ajuda: ele some, e com ele o cartão do andamento, e a etapa vai para o alto da pergunta, em
    letra pequena. O que a pergunta precisa do resumo já está dentro dela (Set-GuiPromptContext). Roda quando a pergunta
    aparece, quando a janela muda de tamanho e quando os detalhes abrem ou fecham.
    Numa janela baixa, ou com o texto grande, em que nem assim os botões e duas linhas da lista cabem, sai uma coisa de cada
    vez, até caber (Resize-GuiPromptRoom); por último, a pergunta inteira rola, com a caixa de texto e os botões parados
    embaixo.
    #>
    if ($promptBar.Visibility -ne "Visible") { return }

    try {
        # Primeiro, as medidas sem limite nenhum, com o cartão do andamento e o resumo como ficariam sem a pergunta.
        $hasStep = ($script:RunStepSeen -and -not [string]::IsNullOrWhiteSpace($runStepText.Text))
        $hasRows = Test-GuiSummaryHasVisibleRows
        $promptBar.MaxHeight = [double]::PositiveInfinity
        $promptStep.Visibility = "Collapsed"
        Resize-GuiPromptRoom
        Switch-GuiPromptBodyScroll -On $false
        $activityPanel.Visibility = $(if ($hasRows) { "Visible" } else { "Collapsed" })
        $runHero.Visibility = $(if ($hasRows) { "Visible" } else { "Collapsed" })
        Update-GuiSummaryHeight
        Sync-GuiRunViewLayout

        $layout = Get-GuiPromptLayoutNow

        if (-not $hasRows -or ($layout.SummaryMaxHeight -ge 0 -and $layout.SummaryMaxHeight -lt 72)) {
            $activityPanel.Visibility = "Collapsed"
            $runHero.Visibility = "Collapsed"

            if ($hasStep) {
                $promptStep.Text = $runStepText.Text
                $promptStep.Visibility = "Visible"
            }

            Sync-GuiRunViewLayout
            $layout = Get-GuiPromptLayoutNow
        }
        elseif ($layout.SummaryMaxHeight -ge 0) {
            $activityScroll.MaxHeight = $layout.SummaryMaxHeight
        }

        # Do que faz menos falta ao que faz mais: os detalhes técnicos, o tamanho do nome da ação, as linhas do resumo e, por
        # último, o tamanho da própria pergunta.
        $rows = @($promptContext.Children | Where-Object { [string]$_.Tag -notin @("Warn", "Bad") }).Count
        $steps = @(@{ HideDetails = $true }, @{ HideDetails = $true; Title = 1 }, @{ HideDetails = $true; Title = 2 })
        for ($i = 1; $i -le $rows; $i++) { $steps += @{ HideDetails = $true; Title = 2; HideRows = $i } }
        $steps += @{ HideDetails = $true; Title = 2; HideRows = $rows; Tight = $true }

        $room = @{}

        foreach ($step in $steps) {
            if (Test-GuiPromptFit -Layout $layout) { break }

            $room = $step
            $layout = Get-GuiPromptLayoutIn -Room $room
        }

        if (-not (Test-GuiPromptFit -Layout $layout)) {
            Switch-GuiPromptBodyScroll -On $true
            $layout = Get-GuiPromptLayoutIn -Room $room
        }
        elseif ($room.Count -gt 1) {
            # O último passo pode ter aberto mais lugar do que faltava: o que ainda cabe volta.
            foreach ($back in @(@{ Title = 0 }, @{ Title = 1 }, @{ HideDetails = $false })) {
                $try = $room.Clone()
                foreach ($key in $back.Keys) { $try[$key] = $back[$key] }
                if ([int]$try["Title"] -gt [int]$room["Title"]) { continue }

                if (Test-GuiPromptFit -Layout (Get-GuiPromptLayoutIn -Room $try)) { $room = $try }
            }

            $layout = Get-GuiPromptLayoutIn -Room $room
        }

        $promptBar.MaxHeight = $layout.PromptMaxHeight

        # Encolhido, o resumo continua mostrando as últimas linhas, e não as do começo da execução.
        if ($activityPanel.Visibility -eq "Visible") {
            $activityScroll.UpdateLayout()
            $activityScroll.ScrollToEnd()
        }
    }
    catch {
        Write-Verbose "Tamanho da pergunta: $($_.Exception.Message)"

        # Sem a conta, o cartão nunca fica sem limite: vai, no máximo, até o fim da tela (a lista rola e os botões ficam à
        # vista; os detalhes técnicos podem ficar abaixo).
        try {
            $top = $promptBar.TranslatePoint((New-Object System.Windows.Point (0, 0)), $runView).Y
            $promptBar.MaxHeight = [Math]::Max(160.0, [Math]::Floor((Get-GuiRunViewHeight) - $top - $promptBar.Margin.Bottom))
        }
        catch {
            $promptBar.MaxHeight = 420
        }
    }
}

function Submit-GuiPrompt {
    param ([string]$Answer, [int]$Index = -1)

    $prompt = $script:ShownPrompt

    if ($null -eq $prompt) { return }

    Close-GuiAnsweredPrompt
    if (@($prompt.Options | Where-Object { $null -ne $_ -and [bool]$_.Danger }).Count -gt 0) { Clear-GuiAnsweredWarning }
    Set-GuiPromptState -Shown $false
    Complete-WinForgeGuiPrompt -Session $script:GuiSession -Prompt $prompt -Answer $Answer -ChoiceIndex $Index
}

function Submit-GuiMultiPrompt {
    param ([bool]$Accepted)

    $prompt = $script:ShownPrompt

    if ($null -eq $prompt) { return }

    $keys = @()

    if ($Accepted) {
        $keys = @($promptList.Children | Where-Object { $_.IsChecked } | ForEach-Object { [string]$_.Tag })
    }

    Close-GuiAnsweredPrompt
    Set-GuiPromptState -Shown $false
    Complete-WinForgeGuiPrompt -Session $script:GuiSession -Prompt $prompt -Keys $keys -Accepted:$Accepted
}

function Update-GuiPromptTheme {
    # Refaz a pergunta que está na tela (troca de tema), mantendo as marcações, o filtro e o texto digitado.
    $prompt = $script:ShownPrompt
    if ($null -eq $prompt) { return }

    $checked = @($promptList.Children | Where-Object { $_.IsChecked } | ForEach-Object { [string]$_.Tag })
    $hadList = ($promptList.Children.Count -gt 0)
    $filterText = [string]$promptFilter.Text
    $typed = [string]$promptInput.Text

    Show-GuiPromptBar -Prompt $prompt

    if ($hadList) {
        foreach ($child in $promptList.Children) { $child.IsChecked = ($checked -contains [string]$child.Tag) }
        Update-GuiMultiPromptCount
    }

    if ($promptFilterRow.Visibility -eq "Visible" -and $filterText) {
        $promptFilter.Text = $filterText
        Update-GuiPromptFilter
    }

    if ($promptTextRow.Visibility -eq "Visible") { $promptInput.Text = $typed }
}

function Update-GuiPromptFilter {
    # O filtro das listas de marcação longas: mostra só os itens com todas as palavras digitadas (sem diferença de
    # maiúsculas nem de acentos). O que já está marcado continua marcado mesmo escondido, e conta no Continuar; "Marcar
    # todos" e "Limpar" valem para os itens à vista.
    $typed = [string]$promptFilter.Text
    $words = @((ConvertTo-WinForgeSearchText -Text $typed) -split '\s+' | Where-Object { $_ })
    $shown = 0

    foreach ($child in $promptList.Children) {
        $text = [string]$script:PromptFilterTexts[[string]$child.Tag]
        $match = $true

        foreach ($word in $words) {
            if (-not $text.Contains($word)) { $match = $false; break }
        }

        $child.Visibility = $(if ($match) { "Visible" } else { "Collapsed" })
        if ($match) { $shown++ }
    }

    $promptFilterHint.Visibility = $(if ([string]::IsNullOrEmpty($typed)) { "Visible" } else { "Collapsed" })
    $promptFilterEmpty.Visibility = $(if ($shown -eq 0 -and $promptList.Children.Count -gt 0) { "Visible" } else { "Collapsed" })

    foreach ($child in @($promptButtons.Children) + @($promptListTools.Children)) {
        if ($child.Tag -is [hashtable] -and $child.Tag.Role -eq "all") {
            $child.Content = $(if ($words.Count -gt 0) { (Get-WinForgeText 'Marcar os {0} à vista' "$shown") } else { (Get-WinForgeText 'Marcar todos') })
        }
    }
}

function Update-GuiMultiPromptCount {
    # O botão de confirmar conta o que vai acontecer: numa lista comum, os itens marcados ("Desinstalar (2)", desligado sem
    # nenhum); numa revisão (a lista veio com o estado de agora já marcado), as mudanças ("Aplicar (3)"), e "Continuar"
    # quando nada mudou. Na revisão ele nunca fica desligado: desmarcar tudo também é uma resposta.
    $checkedKeys = @($promptList.Children | Where-Object { $_.IsChecked } | ForEach-Object { [string]$_.Tag })
    $review = [bool]$script:PromptReview
    $changes = @($promptList.Children | Where-Object { [bool]$_.IsChecked -ne (@($script:PromptInitialKeys) -contains [string]$_.Tag) }).Count

    foreach ($child in $promptButtons.Children) {
        if ($child.Tag -is [hashtable] -and $child.Tag.Role -eq "confirm") {
            $label = [string]$child.Tag.Label

            if ($review) {
                $child.Content = $(if ($changes -gt 0) { "$label ($changes)" } else { (Get-WinForgeText 'Continuar') })
                $child.IsEnabled = $true
            }
            else {
                $child.Content = "$label ($($checkedKeys.Count))"
                $child.IsEnabled = ($checkedKeys.Count -gt 0)
            }
        }
    }
}

function New-GuiPromptButton {
    # Danger: a resposta apaga algo sem volta (o Sim de esvaziar a Lixeira): o botão de perigo, mesmo sendo o padrão.
    param (
        [string]$Text,
        [string]$Description = "",
        [bool]$Accent = $false,
        [bool]$Exit = $false,
        [bool]$Danger = $false,
        $Tag
    )

    $kind = $(if ($Danger -and -not $Exit) { "Danger" } elseif ($Accent -and -not $Exit) { "Primary" } else { "Secondary" })
    $button = New-GuiButton -Text $Text -Kind $kind -Tag $Tag
    $button.Margin = New-Object System.Windows.Thickness (0, 0, 10, 8)

    if (-not [string]::IsNullOrWhiteSpace($Description)) {
        $button.ToolTip = $Description
    }

    return $button
}

function New-GuiPromptOption {
    # Uma opção da pergunta em linha, como nas listas de escolha dos sistemas atuais: título, descrição e a seta. A
    # opção recomendada vem destacada; a que apaga algo sem volta (Danger), com o título e o contorno na cor de perigo.
    param (
        [string]$Text,
        [string]$Description = "",
        [bool]$Accent = $false,
        [bool]$Danger = $false,
        $Tag
    )

    $button = New-Object System.Windows.Controls.Button
    $button.Style = $window.FindResource("OptionButton")
    $button.Tag = $Tag
    Set-GuiAutomationName -Element $button -Name $(if ([string]::IsNullOrWhiteSpace($Description)) { $Text } else { "$Text. $Description" })

    $row = New-Object System.Windows.Controls.DockPanel

    $chevron = New-GuiIcon -Name "chevron-right" -Size 16 -Color $script:Theme.Dim
    $chevron.Margin = New-Object System.Windows.Thickness (12, 0, 0, 0)
    Set-GuiDock -Element $chevron -Side "Right"
    [void]$row.Children.Add($chevron)

    $stack = New-Object System.Windows.Controls.StackPanel
    $stack.VerticalAlignment = "Center"
    [void]$stack.Children.Add((New-GuiText -Text $Text -Size $script:Type.Body -Bold $true -Color $(if ($Danger) { $script:Theme.Danger } else { $script:Theme.Text })))

    if (-not [string]::IsNullOrWhiteSpace($Description)) {
        $detail = New-GuiText -Text $Description -Size $script:Type.Caption -Color $script:Theme.Muted
        $detail.Margin = New-Object System.Windows.Thickness (0, 2, 0, 0)
        [void]$stack.Children.Add($detail)
    }

    [void]$row.Children.Add($stack)
    $button.Content = $row

    # A borda na cor do texto de destaque, que passa de 3:1 sobre o fundo do cartão nos dois temas (é a mesma do anel de
    # foco).
    if ($Accent) {
        $button.Background = New-GuiBrush $script:Theme.AccentCard
        $button.BorderBrush = New-GuiBrush $script:Theme.AccentText
    }
    elseif ($Danger) {
        $button.BorderBrush = New-GuiBrush $script:Theme.Danger
    }

    return $button
}

function Show-GuiPromptBar {
    param ($Prompt)

    $plan = Get-WinForgePromptPlan -Prompt $Prompt

    $promptLabel.Text = $plan.Label
    $promptButtons.Children.Clear()
    $promptListTools.Children.Clear()
    $promptOptions.Children.Clear()
    $promptList.Children.Clear()
    $promptListScroll.Visibility = "Collapsed"
    $promptOptionsScroll.Visibility = "Collapsed"
    $promptTextRow.Visibility = "Collapsed"
    $promptFilterRow.Visibility = "Collapsed"
    $promptFilterEmpty.Visibility = "Collapsed"
    $script:PromptFilterTexts = @{}
    $script:PromptInitialKeys = @()
    $script:PromptReview = $false

    # O que a ação acabou de dizer sobre a pergunta fica junto dela, dentro do cartão.
    Set-GuiPromptContext -Label ([string]$Prompt.Label)

    # Quem recebe o foco do teclado quando a pergunta aparece (sem isso ele ficaria na tela, e o primeiro Tab cairia em
    # "Parar"): a primeira linha de uma lista de marcação; a resposta padrão, quando a ação deu uma (Enter = a padrão, como
    # no console), mesmo que seja a saída e outra opção esteja em destaque; sem padrão, a saída que não muda nada
    # (Cancelar, Voltar, Não), para um Enter a mais não confirmar nada.
    $focusTarget = $null
    $safeTarget = $null
    $hasDefault = -not [string]::IsNullOrEmpty([string]$Prompt.DefaultKey)

    if ($plan.Kind -eq "multi") {
        # Com descrições curtas (a versão de cada programa), cada item fica numa linha só, e cabe quase o dobro deles à vista.
        $short = Test-WinForgeShortOptionList -Options $plan.Options -TextScale $script:TextScale

        foreach ($option in $plan.Options) {
            # O texto em que o filtro procura: o nome e a descrição do item, sem acentos.
            $script:PromptFilterTexts[[string]$option.Key] = ConvertTo-WinForgeSearchText -Text "$($option.Label) $($option.Description)"

            $box = New-Object System.Windows.Controls.CheckBox
            $box.Style = $window.FindResource("ListCheckBox")
            $box.Tag = [string]$option.Key
            $box.IsChecked = [bool]$option.Selected

            $stack = New-Object System.Windows.Controls.StackPanel
            [void]$stack.Children.Add((New-GuiText -Text ([string]$option.Label) -Size $script:Type.Body))

            if (-not [string]::IsNullOrWhiteSpace([string]$option.Description)) {
                $about = New-GuiText -Text ([string]$option.Description) -Size $script:Type.Caption -Color $script:Theme.Muted

                if ($short) {
                    $stack.Orientation = "Horizontal"
                    $about.Margin = New-Object System.Windows.Thickness (10, 0, 0, 0)
                    $about.VerticalAlignment = "Center"
                }

                [void]$stack.Children.Add($about)
            }

            $box.Content = $stack

            # O conteúdo é um painel: sem nome próprio, o leitor de tela anunciaria só "caixa de seleção".
            Set-GuiAutomationName -Element $box -Name $(if ([string]::IsNullOrWhiteSpace([string]$option.Description)) { [string]$option.Label } else { "$($option.Label). $($option.Description)" })
            $box.Add_Click({ Update-GuiMultiPromptCount })
            [void]$promptList.Children.Add($box)

            if ($null -eq $focusTarget) { $focusTarget = $box }
        }

        $promptListScroll.Visibility = "Visible"

        # Numa revisão (a ação pediu -AllowNone: a lista vem com o estado de agora marcado, como o que abre com o Windows e
        # os ajustes em uso), o botão conta as mudanças, e não há "Desmarcar tudo" (seria o espelho do "Marcar todos" que a
        # revisão já não tem). Uma lista comum com itens já marcados (os recomendados) conta os marcados, como sempre.
        $review = ($null -ne $Prompt.PSObject.Properties["AllowNone"] -and [bool]$Prompt.AllowNone)
        $script:PromptReview = $review
        $script:PromptInitialKeys = $(if ($review) { @($plan.Options | Where-Object { [bool]$_.Selected } | ForEach-Object { [string]$_.Key }) } else { @() })

        # Quase toda lista leva a mais uma pergunta, com o que foi marcado: sem um verbo próprio, o botão diz Continuar.
        $confirmLabel = $(if ($null -ne $Prompt.PSObject.Properties["ConfirmLabel"] -and -not [string]::IsNullOrWhiteSpace([string]$Prompt.ConfirmLabel)) { [string]$Prompt.ConfirmLabel } elseif ($review) { (Get-WinForgeText 'Aplicar') } else { (Get-WinForgeText 'Continuar') })
        $cancelLabel = $(if ($null -ne $Prompt.PSObject.Properties["CancelLabel"] -and -not [string]::IsNullOrWhiteSpace([string]$Prompt.CancelLabel)) { [string]$Prompt.CancelLabel } else { (Get-WinForgeText 'Cancelar') })

        $confirm = New-GuiPromptButton -Text "$confirmLabel (0)" -Accent $true -Tag @{ Role = "confirm"; Label = $confirmLabel }
        $confirm.Add_Click({ Submit-GuiMultiPrompt -Accepted $true })
        [void]$promptButtons.Children.Add($confirm)

        # Sem "Marcar todos" onde marcar tudo de uma vez seria um desastre (desinstalar programas, remover aplicativos).
        $noSelectAll = ($null -ne $Prompt.PSObject.Properties["NoSelectAll"] -and [bool]$Prompt.NoSelectAll)

        if (-not $noSelectAll) {
            $all = New-GuiPromptButton -Text (Get-WinForgeText 'Marcar todos') -Tag @{ Role = "all" }
            $all.Add_Click({
                foreach ($child in $promptList.Children) { if ($child.Visibility -eq "Visible") { $child.IsChecked = $true } }
                Update-GuiMultiPromptCount
            })
            [void]$promptButtons.Children.Add($all)
        }

        if (-not $review) {
            $none = New-GuiPromptButton -Text (Get-WinForgeText 'Desmarcar tudo') -Tag @{ Role = "none" }
            $none.Add_Click({
                foreach ($child in $promptList.Children) { if ($child.Visibility -eq "Visible") { $child.IsChecked = $false } }
                Update-GuiMultiPromptCount
            })
            [void]$promptButtons.Children.Add($none)
        }

        $cancel = New-GuiPromptButton -Text $cancelLabel -Exit $true -Tag @{ Role = "cancel" }
        $cancel.Add_Click({ Submit-GuiMultiPrompt -Accepted $false })
        [void]$promptButtons.Children.Add($cancel)

        Update-GuiMultiPromptCount

        # Uma lista longa (programas instalados, itens de inicialização, duplicados) ganha um filtro, já com o foco: é só
        # digitar parte do nome.
        if (@($plan.Options).Count -gt 10) {
            $promptFilterRow.Visibility = "Visible"
            $promptFilter.Text = ""
            Update-GuiPromptFilter
        }
    }
    else {
        # Opções com descrição (ou muitas opções) viram linhas; as de sair (Cancelar, Voltar) ficam como botões embaixo.
        $answers = @($plan.Buttons | Where-Object { -not $_.Exit })
        $asRows = ($answers.Count -gt 3) -or (@($answers | Where-Object { -not [string]::IsNullOrWhiteSpace([string]$_.Description) }).Count -gt 0)

        $firstControl = $null

        foreach ($definition in $plan.Buttons) {
            $tag = @{ Answer = $definition.Answer; Index = $definition.Index; Role = "answer" }

            # Com a caixa de texto, o botão principal é o dela: nenhum outro fica destacado ao lado dele.
            $accent = ([bool]$definition.Accent -and -not $plan.ShowText)

            if ($asRows -and -not $definition.Exit) {
                $control = New-GuiPromptOption -Text $definition.Text -Description $definition.Description -Accent $accent -Danger ([bool](Get-WinForgeJsonValue -Object $definition -Name "Danger" -Default $false)) -Tag $tag
            }
            else {
                $control = New-GuiPromptButton -Text $definition.Text -Description $definition.Description -Accent $accent -Exit ([bool]$definition.Exit) -Danger ([bool](Get-WinForgeJsonValue -Object $definition -Name "Danger" -Default $false)) -Tag $tag
            }

            if ($null -eq $firstControl) { $firstControl = $control }
            if ($hasDefault -and $null -eq $focusTarget -and [string]$definition.Answer -ieq [string]$Prompt.DefaultKey) { $focusTarget = $control }
            if ($null -eq $safeTarget -and ([bool]$definition.Exit -or [string]$definition.Answer -eq "N")) { $safeTarget = $control }

            $control.Add_Click({
                param ($sender, $eventArgs)
                Submit-GuiPrompt -Answer ([string]$sender.Tag.Answer) -Index ([int]$sender.Tag.Index)
            })

            if ($asRows -and -not $definition.Exit) {
                [void]$promptOptions.Children.Add($control)
            }
            else {
                [void]$promptButtons.Children.Add($control)
            }
        }

        if ($promptOptions.Children.Count -gt 0) {
            $promptOptionsScroll.Visibility = "Visible"
            $firstControl = $promptOptions.Children[0]
        }

        if ($null -eq $focusTarget) { $focusTarget = $safeTarget }
        if ($null -eq $focusTarget) { $focusTarget = $firstControl }

        if ($plan.ShowText) {
            # O botão que manda o texto é o primeiro da linha dos botões, como nas outras perguntas.
            $send = New-GuiPromptButton -Text $(if ([string](Get-WinForgeJsonValue -Object $Prompt -Name "ConfirmLabel" -Default "")) { [string]$Prompt.ConfirmLabel } else { (Get-WinForgeText 'Continuar') }) -Accent $true -Tag @{ Role = "send" }
            $send.Add_Click({ Submit-GuiPrompt -Answer $promptInput.Text })
            $promptButtons.Children.Insert(0, $send)

            # A resposta padrão (o "ENTER = 30" do console) já vem escrita e selecionada: Enter aceita, digitar troca.
            $promptTextRow.Visibility = "Visible"
            $promptInput.Text = [string]$plan.DefaultText
            $promptInput.SelectAll()
        }
    }

    if ($promptButtons.Children.Count -eq 0) {
        $promptButtons.Visibility = "Collapsed"
    }
    else {
        $promptButtons.Visibility = "Visible"
    }

    # O relógio da ação para enquanto ela espera pela pessoa (a pergunta refeita na troca de tema continua a mesma).
    if ($null -eq $script:PromptShownAt) { $script:PromptShownAt = Get-Date }
    $runElapsed.Visibility = "Collapsed"

    $script:ShownPrompt = $Prompt
    $script:DetailsByHand = $false
    $promptBar.Visibility = "Visible"
    Set-GuiPromptState -Shown $true

    # Sim/Não, "pressione Enter" e texto livre costumam falar do que acabou de aparecer na saída: sem nenhuma linha do
    # resumo dentro da pergunta, os detalhes técnicos se abrem para a pessoa ver do que se trata. Listas de escolha e de
    # marcação já dizem tudo nelas mesmas, e uma saída ainda vazia não tem o que mostrar.
    if ($plan.Kind -ne "choice" -and $plan.Kind -ne "multi" -and $promptContext.Children.Count -eq 0 -and (Test-GuiOutputHasText)) {
        Set-GuiDetailsOpen -Open $true
    }

    # A pergunta inteira tem de caber na janela; e o leitor de tela lê a pergunta assim que ela aparece. A conta é
    # refeita um instante depois, com a tela já desenhada (a lista inteira medida).
    Update-GuiPromptFit
    Request-GuiPromptFit
    Send-GuiAnnouncement -Element $promptLabel

    # Quem está digitando na busca continua lá: as teclas seguintes (e o Enter) não vão parar na resposta da pergunta.
    if ($searchBox.IsKeyboardFocusWithin) { return }

    if ($plan.ShowText) {
        [void]$promptInput.Focus()
    }
    elseif ($promptFilterRow.Visibility -eq "Visible") {
        [void]$promptFilter.Focus()
    }
    elseif ($null -ne $focusTarget) {
        [void]$focusTarget.Focus()
    }
}
