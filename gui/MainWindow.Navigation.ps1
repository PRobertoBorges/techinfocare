# SPDX-License-Identifier: GPL-3.0-only
# Copyright (C) 2026 Guilherme Henn

# A barra lateral e a busca.
#
# Uma parte do TechInfoCare.Gui.ps1, que a carrega: usa as variáveis dele (os elementos da janela e o estado).

function Set-GuiSelectedNav {
    # Destaca na barra lateral a página aberta: fundo cinza e o ícone na cor de destaque (a versão para texto e ícones, que
    # tem contraste suficiente nos dois temas).
    param ([string]$Id)

    $script:SelectedNav = $Id

    foreach ($key in @($script:NavParts.Keys)) {
        $part = $script:NavParts[$key]

        # Além do fundo e da barrinha, o nome em negrito e, para o leitor de tela, "página aberta".
        $selected = ($key -eq $Id)

        if ($selected) {
            $part.Button.Style = $window.FindResource("NavButtonSelected")
            Set-GuiIconColor -Icon $part.Icon -Color $script:Theme.AccentText
        }
        else {
            $part.Button.Style = $window.FindResource("NavButton")
            Set-GuiIconColor -Icon $part.Icon -Color $script:Theme.Muted
        }

        $part.Label.Foreground = New-GuiBrush $script:Theme.Text
        $part.Label.FontWeight = $(if ($selected) { "SemiBold" } else { "Normal" })

        try {
            [System.Windows.Automation.AutomationProperties]::SetItemStatus($part.Button, $(if ($selected) { (Get-WinForgeText 'página aberta') } else { "" }))
        }
        catch {
            Write-Verbose "Leitor de tela: $($_.Exception.Message)"
        }
    }
}

function Add-GuiNavButton {
    # Shortcut: a tecla que abre a página ("Ctrl+3"), mostrada ao passar o mouse e dita pelo leitor de tela. Note: uma
    # linha menor embaixo do nome (a versão e o Administrador, no Sobre o TechInfoCare), que o leitor de tela também ouve.
    # Hint: uma frase a mais na dica.
    param ([string]$Id, [string]$Title, [bool]$Footer = $false, [string]$Shortcut = "", [string]$Note = "", [string]$Hint = "")

    $button = New-Object System.Windows.Controls.Button
    $button.Style = $window.FindResource("NavButton")
    $button.Tag = $Id
    Set-GuiAutomationName -Element $button -Name $Title

    # O nome inteiro na dica, em todas as páginas: com o texto do Windows grande, uma palavra maior que a barra termina em
    # reticências (abaixo), e a dica mostra o que ficou de fora. A barra cresce com o texto para isso não acontecer com os
    # nomes de hoje (Get-WinForgeSidebarWidth).
    if ($Shortcut) {
        $button.ToolTip = "$Title ($Shortcut)"
        [System.Windows.Automation.AutomationProperties]::SetAcceleratorKey($button, $Shortcut)
    }
    else {
        $button.ToolTip = $Title
    }

    if ($Note) { $button.ToolTip = "$($button.ToolTip)`n$Note" }

    if ($Hint) {
        $button.ToolTip = "$($button.ToolTip)`n$Hint"
        [System.Windows.Automation.AutomationProperties]::SetHelpText($button, $Hint)
    }

    # O ícone à esquerda e o nome no resto da linha. Com o texto do Windows grande, o nome que não cabe na barra passa
    # para a linha de baixo, entre as palavras ("Ajustes do / Windows"); uma palavra maior que a barra inteira não é
    # partida no meio (WrapWithOverflow) e termina em reticências, em vez de cortada
    # na borda no meio de uma letra. Do tamanho normal, a linha fica como era.
    $row = New-Object System.Windows.Controls.DockPanel
    $row.LastChildFill = $true

    $icon = New-GuiIcon -Name (Get-WinForgeIconName -Id $Id) -Size 18 -Color $script:Theme.Muted
    $icon.Margin = New-Object System.Windows.Thickness (0, 0, 12, 0)
    Set-GuiDock -Element $icon -Side "Left"
    [void]$row.Children.Add($icon)

    $label = New-GuiText -Text $Title -Size $script:Type.Body
    $label.TextWrapping = "WrapWithOverflow"
    $label.TextTrimming = "CharacterEllipsis"
    $label.VerticalAlignment = "Center"
    # A barra lateral é montada uma vez: o tamanho acompanha o do texto do Windows pelo recurso, sem refazer o botão.
    $label.SetResourceReference([System.Windows.Controls.TextBlock]::FontSizeProperty, "BodySize")

    if ($Note) {
        # O nome e, embaixo, a linha menor, na cor discreta (pelo recurso, como o tamanho: acompanha o tema).
        $texts = New-Object System.Windows.Controls.StackPanel
        $texts.VerticalAlignment = "Center"
        $texts.Margin = New-Object System.Windows.Thickness (0, 4, 0, 4)
        [void]$texts.Children.Add($label)

        $small = New-Object System.Windows.Controls.TextBlock
        $small.Text = $Note
        $small.TextWrapping = "Wrap"
        $small.SetResourceReference([System.Windows.Controls.TextBlock]::FontSizeProperty, "CaptionSize")
        $small.SetResourceReference([System.Windows.Controls.TextBlock]::ForegroundProperty, "DimBrush")
        [void]$texts.Children.Add($small)
        [void]$row.Children.Add($texts)
        $script:NavNotes += $small
        Set-GuiAutomationName -Element $button -Name "$Title. $Note"
    }
    else {
        [void]$row.Children.Add($label)
    }

    $button.Content = $row
    $script:NavParts[$Id] = @{ Button = $button; Icon = $icon; Label = $label }

    $button.Add_Click({
        Show-GuiPage -Id ([string]$this.Tag)
    })

    if ($Footer) {
        [void]$footerNav.Children.Add($button)
    }
    else {
        [void]$navPanel.Children.Add($button)
    }
}

function Sync-GuiNavNote {
    # Numa janela baixa para o tamanho do texto, a linha embaixo do nome no rodapé sai (a dica do botão a mostra): o lugar é
    # das páginas, que já rolam.
    $room = [double]$runView.Parent.ActualHeight / $script:TextScale
    if ($room -le 0) { return }

    foreach ($note in $script:NavNotes) { $note.Visibility = $(if ($room -lt 340) { "Collapsed" } else { "Visible" }) }
}

function Add-GuiNavHeading {
    # O título de um grupo da barra lateral (Cuidar, Consertar...): discreto, só organiza a lista. As cores e o tamanho vêm
    # dos recursos da janela, e acompanham o tema e o tamanho do texto sem refazer a barra.
    param ([Parameter(Mandatory)][string]$Text)

    $heading = New-Object System.Windows.Controls.TextBlock
    $heading.Text = $Text
    $heading.FontWeight = [System.Windows.FontWeights]::SemiBold
    $heading.SetResourceReference([System.Windows.Controls.TextBlock]::FontSizeProperty, "CaptionSize")
    $heading.SetResourceReference([System.Windows.Controls.TextBlock]::ForegroundProperty, "MutedBrush")
    $heading.Margin = New-Object System.Windows.Thickness (12, 10, 0, 2)
    Set-GuiAutomationName -Element $heading -Name (Get-WinForgeText 'Seção: {0}' "$Text")
    [void]$navPanel.Children.Add($heading)
}

function Clear-GuiSearch {
    # Esquece a busca e esvazia a caixa. A busca é dada como encerrada antes de a caixa mudar: o aviso de texto mudado que
    # isso dispara já não tem busca para fechar.
    $script:SearchActive = $false
    $script:SearchFirst = $null
    $script:SearchFirstCard = $null
    $script:SearchPanel = $null
    $script:SearchShownKey = ""
    $script:SearchSuggestionsRow = $null
    $script:SearchEnterOpens = $false
    $script:SearchEnterPending = $false
    $script:SearchTimer.Stop()
    $searchBox.Text = ""
    $searchHint.Visibility = "Visible"
    $searchKeys.Visibility = "Visible"
    $searchClear.Visibility = "Collapsed"
}

function Get-GuiHiddenItemState {
    # O que o Início leu e decide os itens que saem das páginas e da busca (Test-WinForgeNavItemHidden): quem protege o PC
    # e se ele tem bateria. Antes da leitura, "" e $null: nada sai.
    return @{
        AntivirusMode = [string](Get-Variable -Name AntivirusMode -Scope Script -ValueOnly -ErrorAction SilentlyContinue)
        HasBattery    = (Get-Variable -Name HasBattery -Scope Script -ValueOnly -ErrorAction SilentlyContinue)
    }
}

function Show-GuiSearchResults {
    param (
        [string]$Query,

        # A mesma busca, refeita no lugar (troca de tema): os cartões são refeitos nas cores novas e a rolagem fica onde estava.
        [switch]$Rerender
    )

    $offset = $(if ($Rerender) { $pageScroll.VerticalOffset } else { 0 })

    if (-not $script:SearchActive) {
        # Guarda a página de onde a busca começou, para o Esc voltar a ela.
        $script:SearchBack = $script:CurrentPage
        $script:SearchActive = $true
    }

    # Nenhuma página fica marcada na barra lateral (o Ver da faixa de execução pode ter marcado uma no meio da busca).
    if ($script:SelectedNav) { Set-GuiSelectedNav -Id "" }

    $script:CurrentPage = "search"
    Hide-GuiRunView

    # O que a página tira neste PC (as ações do Defender com outro antivírus, a bateria num PC sem ela) também não aparece
    # aqui, e o resumo conta só o que aparece.
    $hidden = Get-GuiHiddenItemState
    $hits = @(Search-WinForgeNavigation -Query $Query | Where-Object { -not ($_.Kind -eq "Item" -and (Test-WinForgeNavItemHidden -Id ([string]$_.Item.Id) @hidden)) -and -not ($_.Kind -eq "Tweak" -and (Test-WinForgeServerProfile)) })
    $shown = @($hits | Select-Object -First $script:SearchMaxCards)
    $partial = ($hits.Count -gt 0 -and [bool]$hits[0].Partial)
    $corrected = $(if ($hits.Count -gt 0) { [string]$hits[0].Corrected } else { "" })
    $script:SearchFirst = $(if ($hits.Count -gt 0) { $hits[0] } else { $null })
    $script:SearchEnterOpens = Test-WinForgeSearchEnterOpens -Hit $script:SearchFirst

    $pageTitle.Text = (Get-WinForgeText 'Busca')
    $summary = Get-WinForgeSearchSummary -Query $Query -Total $hits.Count -Shown $shown.Count -Partial:$partial -Corrected $corrected `
        -EnterSelects:(-not $script:SearchEnterOpens)

    # O leitor de tela ouve o resumo quando ele muda: uma pausa na digitação que não muda nada (um espaço, um sinal) e a
    # mesma busca refeita (o tema, a volta da tela de execução) não o repetem.
    if ($summary -cne $pageSubtitle.Text) {
        $pageSubtitle.Text = $summary
        Send-GuiAnnouncement -Element $pageSubtitle
    }

    # Mais uma letra que não muda a lista: os cartões na tela ficam como estão (só o resumo muda), sem refazer nada.
    $key = (@($shown | ForEach-Object { "$($_.Kind)|$($_.PageId)|$($_.Section)|$($_.Label)" }) -join "`n") + "`n$($script:ThemeName)|$($script:SearchEnterOpens)"

    if (-not $Rerender -and $shown.Count -gt 0 -and $key -eq $script:SearchShownKey -and $null -ne $script:SearchPanel -and
        $contentPanel.Children.Contains($script:SearchPanel)) {
        return
    }

    $script:SearchPanel = $null
    $script:SearchShownKey = ""
    $script:SearchFirstCard = $null
    $script:SearchSuggestionsRow = $null
    $contentPanel.Children.Clear()

    if (-not $Rerender) { $pageScroll.ScrollToTop() }

    if ($hits.Count -eq 0) {
        # Uma letra só: o resumo já pede a segunda. Sem resultado: buscas que funcionam, como botões.
        if (-not (Test-WinForgeSearchTooShort -Query $Query)) { Add-GuiSearchSuggestions }
        return
    }

    # Os resultados numa lista só, como as páginas: de onde vem cada um em cima do nome.
    $results = New-GuiRowGroup

    foreach ($hit in $shown) {
        $first = ($null -eq $script:SearchFirstCard)
        $card = New-GuiActionRow -Item (Get-WinForgeSearchCardItem -Hit $hit) -Context (Get-WinForgeSearchContext -Hit $hit) -EnterHint:($first -and $script:SearchEnterOpens)

        if ($first) {
            # O primeiro é o que o Enter abre (ou seleciona): ganha o fundo de destaque e, quando abre, a tecla "Enter".
            $script:SearchFirstCard = $card
            $card.Background = New-GuiBrush $script:Theme.AccentCard
        }

        Add-GuiRowToGroup -Group $results -Row $card
    }

    # A seta para cima na primeira linha volta para a caixa de busca (SearchCardsKeyDown olha as linhas da lista).
    $results.Rows.Add_PreviewKeyDown($script:SearchCardsKeyDown)
    [void]$contentPanel.Children.Add($results.Element)
    $script:SearchPanel = $results.Element
    $script:SearchShownKey = $key

    if ($Rerender) {
        $pageScroll.UpdateLayout()
        $pageScroll.ScrollToVerticalOffset($offset)
    }
}

function Add-GuiSearchSuggestions {
    # Nada encontrado: buscas que funcionam, do jeito que a pessoa diria, como botões que buscam na hora. Pelo teclado, a
    # seta para baixo na caixa vai até eles, e a seta para cima na fileira volta à caixa (como nos resultados).
    [void]$contentPanel.Children.Add((New-GuiText -Text (Get-WinForgeText 'Busque pelo que está acontecendo com o PC ou pelo nome do que procura. Por exemplo:') -Color $script:Theme.Muted))

    $row = New-Object System.Windows.Controls.WrapPanel
    $row.Margin = New-Object System.Windows.Thickness (0, 12, 0, 0)

    foreach ($tip in @(Get-WinForgeSearchSuggestions)) {
        $button = New-GuiButton -Text $tip -Tag $tip
        $button.Margin = New-Object System.Windows.Thickness (0, 0, 8, 8)
        $button.Add_Click({
            $searchBox.Text = [string]$this.Tag
            $searchBox.CaretIndex = $searchBox.Text.Length
            [void]$searchBox.Focus()
            Update-GuiSearch
        })
        [void]$row.Children.Add($button)
    }

    $row.Add_PreviewKeyDown($script:SearchCardsKeyDown)
    [void]$contentPanel.Children.Add($row)
    $script:SearchSuggestionsRow = $row
}

function Update-GuiSearch {
    # Roda agora a busca do texto que está na caixa (o temporizador da digitação, ou o Enter, que não espera). Uma letra só
    # ainda não troca a página pela busca; com a busca já na tela, o resumo pede a segunda letra.
    $script:SearchTimer.Stop()

    $query = $searchBox.Text

    if ([string]::IsNullOrWhiteSpace($query)) { return }
    if (-not $script:SearchActive -and (Test-WinForgeSearchTooShort -Query $query)) { return }

    Show-GuiSearchResults -Query $query
}

function Exit-GuiSearch {
    # Esc ou a caixa esvaziada: a busca acaba e volta a página de onde ela começou. Com a tela de execução na frente (uma
    # ação aberta pela busca), ela continua lá e só a busca é esquecida. Sem busca na tela, só a caixa se esvazia.
    if (-not $script:SearchActive) {
        Clear-GuiSearch
        return
    }

    $back = $script:SearchBack

    if ($runView.Visibility -eq "Visible") {
        Clear-GuiSearch
        $script:CurrentPage = $back
        return
    }

    Show-GuiPage -Id $back
}
