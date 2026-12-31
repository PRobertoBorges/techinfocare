# SPDX-License-Identifier: GPL-3.0-only
# Copyright (C) 2026 Guilherme Henn

# Os cartões do Início: a nota de saúde com os botões, os do estado do PC e a configuração inicial. Quem lê o PC e os
# preenche é o MainWindow.Home.ps1.
#
# Uma parte do TechInfoCare.Gui.ps1, que a carrega: usa as variáveis dele (os elementos da janela e o estado).

function New-GuiHeroCard {
    <#
    O destaque de uma página: o caminho recomendado (o item com Accent), maior, com o ícone cheio na cor de destaque e, à
    direita, o botão que o faz, com o verbo do item (ButtonText: "Limpar agora", "Reparar"...), como nas Configurações do
    Windows. O botão é o principal da página; o resto vem em listas (New-GuiActionRow). Sem ButtonText, o cartão inteiro é
    o botão, com a etiqueta "Recomendado".
    #>
    param ([Parameter(Mandatory)]$Item)

    $needsAdmin = ([bool]$Item.RequiresAdmin -and -not $script:IsAdmin)
    $outside = ([string]$Item.Kind -eq "Shortcut")
    $about = [string]$Item.Description
    $detail = [string](Get-WinForgeJsonValue -Object $Item -Name "Detail" -Default "")
    $verb = [string](Get-WinForgeJsonValue -Object $Item -Name "ButtonText" -Default "")

    $note = $(if ($outside) { (Get-GuiOutsideNote -Item $Item) } elseif ($needsAdmin) { (Get-WinForgeText 'Pede Administrador ao executar') } else { "" })
    $tip = @(@($(if ($detail) { $detail } else { $about }), $note) | Where-Object { -not [string]::IsNullOrEmpty($_) })

    $row = New-Object System.Windows.Controls.DockPanel
    $row.LastChildFill = $true

    $tile = New-Object System.Windows.Controls.Border
    $tile.Width = 48
    $tile.Height = 48
    $tile.CornerRadius = New-Object System.Windows.CornerRadius 8
    $tile.Background = New-GuiBrush $script:Theme.Accent
    $tile.Margin = New-Object System.Windows.Thickness (0, 0, 18, 0)
    $tile.VerticalAlignment = "Center"
    $tile.SetResourceReference([System.Windows.FrameworkElement]::LayoutTransformProperty, "IconTransform")
    $tile.Child = New-GuiIcon -Name (Get-WinForgeIconName -Id ([string]$Item.Id)) -Size 24 -Color $script:Theme.OnAccent -Fixed
    Set-GuiDock -Element $tile -Side "Left"
    [void]$row.Children.Add($tile)

    $end = New-Object System.Windows.Controls.StackPanel
    $end.Orientation = "Horizontal"
    $end.VerticalAlignment = "Center"
    $end.Margin = New-Object System.Windows.Thickness (16, 0, 0, 0)

    if ($verb) {
        # O botão diz o que faz; o escudo (pede Administrador) ou o "abre fora" vêm nele, como nos botões do Windows.
        $go = New-GuiButton -Text $verb -Kind Primary -Icon $(if ($outside) { "external" } elseif ($needsAdmin) { "admin" } else { "" }) -Tag $Item
        $go.VerticalAlignment = "Center"
        if ($tip.Count -gt 0) { $go.ToolTip = ($tip -join "`n") }
        Set-GuiAutomationName -Element $go -Name "$($verb): $($Item.Label)$(if ($outside) { ". $(Get-GuiOutsideNote -Item $Item)" } elseif ($needsAdmin) { (Get-WinForgeText '. Pede Administrador ao executar') })"
        if ($detail) {
            try { [System.Windows.Automation.AutomationProperties]::SetHelpText($go, $detail) } catch { Write-Verbose "Leitor de tela: $($_.Exception.Message)" }
        }
        $go.Add_Click({
            param ($sender, $eventArgs)
            Invoke-GuiNavItem -Item $sender.Tag
        })
        [void]$end.Children.Add($go)
    }
    else {
        $chip = New-GuiChip -Text (Get-WinForgeText 'Recomendado')
        $chip.VerticalAlignment = "Center"
        $chip.Margin = New-Object System.Windows.Thickness (0, 0, 12, 0)
        [void]$end.Children.Add($chip)

        if ($needsAdmin) {
            $shield = New-GuiIcon -Name "admin" -Size 16 -Color $script:Theme.Muted
            $shield.Margin = New-Object System.Windows.Thickness (0, 0, 12, 0)
            [void]$end.Children.Add($shield)
        }

        [void]$end.Children.Add((New-GuiIcon -Name $(if ($outside) { "external" } else { "chevron-right" }) -Size 16 -Color $script:Theme.Muted))
    }

    Set-GuiDock -Element $end -Side "Right"
    [void]$row.Children.Add($end)

    $texts = New-Object System.Windows.Controls.StackPanel
    $texts.VerticalAlignment = "Center"

    # O nome em negrito, na fonte dos títulos, como a frase da nota de saúde no Início.
    $title = New-GuiText -Text ([string]$Item.Label) -Size $script:Type.Subtitle -Display
    [void]$texts.Children.Add($title)

    if (-not [string]::IsNullOrEmpty($about)) {
        [void]$texts.Children.Add((New-GuiText -Text $about -Size $script:Type.Body -Color $script:Theme.Muted))
    }

    [void]$row.Children.Add($texts)

    # Com o texto do Windows grande ou a janela estreita, o botão desce para baixo do texto, e o nome não fica espremido.
    # O ladrilho cresce com o texto do Windows só até onde a palavra mais comprida ainda cabe inteira ao lado dele.
    $row.Add_SizeChanged({
        Sync-GuiHeroTile -Row $this
        Update-GuiSideLayout -Row $this -Side $this.Children[1] -Taken 66
    })

    if ($verb) {
        # Um painel (o clique é no botão), na largura toda da página, no fundo do cartão da nota de saúde.
        $card = New-GuiPanelBorder -Background $script:Theme.Hero -Padding (New-Object System.Windows.Thickness (20, 18, 20, 18)) -Content $row
        $card.Margin = New-Object System.Windows.Thickness (0, 0, 12, 4)
        if ($tip.Count -gt 0) { $texts.ToolTip = ($tip -join "`n") }
        return $card
    }

    $button = New-Object System.Windows.Controls.Button
    $button.Style = $window.FindResource("CardButton")
    $button.Background = New-GuiBrush $script:Theme.Hero
    $button.Tag = $Item

    $button.HorizontalAlignment = "Stretch"
    $button.Margin = New-Object System.Windows.Thickness (0, 0, 12, 4)
    $button.Padding = New-Object System.Windows.Thickness (20, 18, 20, 18)
    $button.VerticalContentAlignment = "Center"
    $button.Content = $row

    if ($tip.Count -gt 0) { $button.ToolTip = ($tip -join "`n") }

    $spoken = "$($Item.Label). $about$(Get-WinForgeText '. Recomendado')"
    if ($outside) { $spoken += ". $(Get-GuiOutsideNote -Item $Item)" }
    elseif ($needsAdmin) { $spoken += (Get-WinForgeText '. Pede Administrador ao executar') }
    Set-GuiAutomationName -Element $button -Name $spoken

    if ($detail) {
        try { [System.Windows.Automation.AutomationProperties]::SetHelpText($button, $detail) } catch { Write-Verbose "Leitor de tela: $($_.Exception.Message)" }
    }

    $button.Add_Click({
        param ($sender, $eventArgs)
        Invoke-GuiNavItem -Item $sender.Tag
    })

    return $button
}

function Sync-GuiHeroTile {
    <#
    O ladrilho do destaque (48, mais a margem de 18) no tamanho do texto do Windows, ou no de 100% quando, crescido, partiria
    uma palavra do lado: "actualizaciones" com o texto em 225% na menor janela.
    #>
    param ([Parameter(Mandatory)]$Row)

    try {
        $tile = $Row.Children[0]
        $room = $Row.ActualWidth - (48 * $script:IconFactor) - 18
        $property = [System.Windows.FrameworkElement]::LayoutTransformProperty

        if ((Get-GuiWordWidth -Element $Row -Except $Row.Children[1] -Room $room) -gt $room) { $tile.ClearValue($property) }
        else { $tile.SetResourceReference($property, "IconTransform") }
    }
    catch {
        Write-Verbose "O ladrilho do destaque: $($_.Exception.Message)"
    }
}

function Invoke-GuiSetupStep {
    # Um passo da configuração inicial (no fim do Início): roda o item da navegação (ou o comando próprio do passo).
    param ([Parameter(Mandatory)]$Step)

    $item = Get-WinForgeNavItem -Id ([string]$Step.NavId)

    if ([string]$Step.Command) {
        Start-GuiAction -Label $(if ($null -ne $item) { [string]$item.Label } else { [string]$Step.Label }) -Command ([string]$Step.Command) -RequiresAdmin ([bool]$Step.Admin) -NavId ([string]$Step.NavId)
    }
    elseif ($null -ne $item) {
        Invoke-GuiNavItem -Item $item
    }
}

function New-GuiSetupCard {
    <#
    A configuração inicial, no fim do Início, enquanto faltar algum passo (Get-WinForgeSetupChecklist): o atalho, o monitor
    na bandeja e a manutenção agendada. Uma faixa de uma linha com o próximo passo (o ícone e o nome), quantos estão
    feitos, "Agora não" (fecha a faixa de vez; os três continuam em Sobre o TechInfoCare e em Manutenção) e o botão que faz o
    passo.
    Checklist: a lista já lida (Update-GuiSetupCard). $null quando a faixa não aparece.
    #>
    param ($Checklist)

    if ($null -eq $Checklist -or -not $Checklist.Visible) { return $null }

    $steps = @($Checklist.Steps)
    $done = @($steps | Where-Object { $_.Done }).Count
    $next = @($steps | Where-Object { -not $_.Done }) | Select-Object -First 1

    if ($null -eq $next) { return $null }

    $row = New-Object System.Windows.Controls.DockPanel
    $row.LastChildFill = $true

    $glyph = New-GuiIcon -Name ([string]$next.Icon) -Size 20 -Color $script:Theme.Muted
    $glyph.Margin = New-Object System.Windows.Thickness (0, 0, 16, 0)
    Set-GuiDock -Element $glyph -Side "Left"
    [void]$row.Children.Add($glyph)

    $end = New-Object System.Windows.Controls.StackPanel
    $end.Orientation = "Horizontal"
    $end.VerticalAlignment = "Center"
    $end.Margin = New-Object System.Windows.Thickness (16, 0, 0, 0)

    $later = New-GuiButton -Text (Get-WinForgeText 'Agora não') -Kind Ghost
    $later.VerticalAlignment = "Center"
    $later.Margin = New-Object System.Windows.Thickness (0, 0, 12, 0)
    $later.ToolTip = (Get-WinForgeText 'O cartão não volta; os três ficam em Sobre o TechInfoCare e em Manutenção.')
    $later.Add_Click({
        param ($sender, $eventArgs)
        Close-GuiSetupCard -Button $sender
    })
    [void]$end.Children.Add($later)

    $needsAdmin = ([bool]$next.Admin -and -not $script:IsAdmin)
    $button = New-GuiButton -Text ([string]$next.Button) -Icon $(if ($needsAdmin) { "admin" } else { "" }) -Tag $next
    $button.VerticalAlignment = "Center"
    $button.ToolTip = $(if ($needsAdmin) { (Get-WinForgeText "{0}`nPede Administrador ao executar." "$($next.Description)") } else { [string]$next.Description })
    Set-GuiAutomationName -Element $button -Name "$($next.Button): $($next.Label)"
    $button.Add_Click({
        param ($sender, $eventArgs)
        Invoke-GuiSetupStep -Step $sender.Tag
    })
    [void]$end.Children.Add($button)

    Set-GuiDock -Element $end -Side "Right"
    [void]$row.Children.Add($end)

    $texts = New-Object System.Windows.Controls.StackPanel
    $texts.VerticalAlignment = "Center"

    [void]$texts.Children.Add((New-GuiText -Text ([string]$next.Label) -Size $script:Type.Body -Bold $true))

    $progress = (Get-WinForgeText 'Configuração inicial · {0} de {1} etapas concluídas' "$done" "$($steps.Count)")
    [void]$texts.Children.Add((New-GuiText -Text $progress -Size $script:Type.Body -Color $script:Theme.Muted))

    [void]$row.Children.Add($texts)
    $row.Add_SizeChanged({ Update-GuiSideLayout -Row $this -Side $this.Children[1] -Taken 36 })

    $card = New-GuiPanelBorder -Padding (New-Object System.Windows.Thickness (20, 14, 16, 14)) -Content $row
    $card.Margin = New-Object System.Windows.Thickness (0, 32, 12, 0)
    $card.ToolTip = (@($steps | ForEach-Object { "$(if ($_.Done) { '✓' } else { '•' }) $($_.Label): $($_.Description)" }) -join "`n")
    Set-GuiAutomationName -Element $card -Name "$(Get-WinForgeText 'Configuração inicial'): $($next.Label). $progress"

    return $card
}

function Update-GuiSetupCard {
    <#
    Põe (ou tira) a configuração inicial no lugar dela, no fim do Início ($script:HomeSetup). ScheduleDone: se a tarefa
    da manutenção agendada roda esta pasta, o que vem da leitura do Início (Read-WinForgeHomeSchedule): ela consulta o
    Agendador de Tarefas fora da thread da janela, com prazo, e um Agendador travado não congela a janela. Os outros dois
    passos são leituras rápidas (arquivos e registro). Refaz a faixa só quando ela muda: um botão com o foco não some à toa.
    #>
    param ([bool]$ScheduleDone = $false)

    if ($null -eq $script:HomeSetup) { return }

    $checklist = $null

    try { $checklist = Get-WinForgeSetupChecklist -ScheduleDone $ScheduleDone } catch { $checklist = $null }

    $key = ""

    if ($null -ne $checklist -and $checklist.Visible) {
        $key = (@($checklist.Steps) | ForEach-Object { "$($_.Id)=$([bool]$_.Done)" }) -join ","
        $key += ";admin=$([bool]$script:IsAdmin)"
    }

    if ($key -eq $script:HomeSetupKey -and $script:HomeSetup.Children.Count -eq [int]($key -ne "")) { return }

    $script:HomeSetupKey = $key
    $script:HomeSetup.Children.Clear()

    $card = New-GuiSetupCard -Checklist $checklist
    if ($null -ne $card) { [void](Add-GuiHomePart -Element $card -Name (Get-WinForgeText 'Configuração inicial') -Panel $script:HomeSetup) }
}

function Close-GuiSetupCard {
    # "Agora não": a faixa fecha de vez e sai no lugar, sem refazer a página (o que leria o PC de novo, no meio de uma
    # leitura, e animaria a entrada). O foco do teclado vai para o que vem antes dela, em vez de se perder com o botão.
    param ($Button = $null)

    Close-WinForgeSetupCard

    if ($null -ne $Button) {
        try { [void]$Button.MoveFocus((New-Object System.Windows.Input.TraversalRequest ([System.Windows.Input.FocusNavigationDirection]::Previous))) } catch { Write-Verbose "Foco: $($_.Exception.Message)" }
    }

    $script:HomeSetupKey = ""
    if ($null -ne $script:HomeSetup) { $script:HomeSetup.Children.Clear() }
}

function New-GuiHomeSkeleton {
    # A barra cinza no lugar de um valor que ainda não chegou (sem texto piscando "Lendo..."): Set-GuiHomeCardText a
    # esconde quando o valor chega.
    param ([double]$Width, [double]$Height, $Margin = $null)

    $skeleton = New-Object System.Windows.Controls.Border
    $skeleton.Width = $Width
    $skeleton.Height = [Math]::Round($Height * $script:TextScale)
    $skeleton.CornerRadius = New-Object System.Windows.CornerRadius 4
    $skeleton.Background = New-GuiBrush $script:Theme.Line
    $skeleton.HorizontalAlignment = "Left"
    if ($null -ne $Margin) { $skeleton.Margin = $Margin }

    return $skeleton
}

function New-GuiHomeCard {
    <#
    Um cartão de "Seu PC" no Início: o ícone e o nome no alto, com a seta quando o cartão leva a uma tela; o valor grande
    (na cor do nível, e que diminui até caber, sem cortar); embaixo, o complemento. O do disco tem também quanto está em
    uso, à direita, e a barra de uso (Bar: o espaço usado; o resto, o trilho). Enquanto o valor não chega, uma barra cinza
    no lugar dele. A largura é a da coluna (Set-GuiHomeColumns), e a altura, a do maior cartão da fileira. Devolve as
    partes que Set-GuiHomeCardText preenche, com as linhas de texto (Rows) que Get-GuiHomeFitWidth mede.
    #>
    param (
        [Parameter(Mandatory)][string]$Id,
        [Parameter(Mandatory)][string]$Label
    )

    $stack = New-Object System.Windows.Controls.StackPanel

    $head = New-Object System.Windows.Controls.DockPanel
    $icon = New-GuiIcon -Name (Get-WinForgeIconName -Id "fact.$Id") -Size 18 -Color $script:Theme.Muted
    $icon.Margin = New-Object System.Windows.Thickness (0, 0, 10, 0)
    Set-GuiDock -Element $icon -Side "Left"
    [void]$head.Children.Add($icon)

    $target = Get-WinForgeHomeFactTarget -Id $Id
    $item = $null

    if (-not [string]::IsNullOrEmpty($target)) { $item = Get-WinForgeNavItem -Id $target }

    if ($null -ne $item) {
        $chevron = New-GuiIcon -Name "chevron-right" -Size 14 -Color $script:Theme.Dim
        $chevron.Margin = New-Object System.Windows.Thickness (8, 0, 0, 0)
        Set-GuiDock -Element $chevron -Side "Right"
        [void]$head.Children.Add($chevron)
    }

    $name = New-GuiText -Text $Label -Size $script:Type.Body -Color $script:Theme.Muted
    $name.TextWrapping = "NoWrap"
    $name.TextTrimming = "CharacterEllipsis"
    $name.VerticalAlignment = "Center"
    [void]$head.Children.Add($name)
    [void]$stack.Children.Add($head)

    $skeleton = New-GuiHomeSkeleton -Width 120 -Height 22 -Margin (New-Object System.Windows.Thickness (0, 18, 0, 8))
    [void]$stack.Children.Add($skeleton)

    $value = New-GuiText -Text "" -Size $script:Type.Title -Display
    $valueBox = New-GuiValueBox -Text $value
    $valueBox.Margin = New-Object System.Windows.Thickness (0, 12, 0, 0)
    $valueBox.Visibility = "Collapsed"
    [void]$stack.Children.Add($valueBox)

    # O complemento à esquerda e, no disco, quanto está em uso à direita, na mesma linha.
    $foot = New-Object System.Windows.Controls.DockPanel
    $foot.Margin = New-Object System.Windows.Thickness (0, 4, 0, 0)

    $extra = New-GuiText -Text "" -Size $script:Type.Body -Color $script:Theme.Muted
    $extra.TextWrapping = "NoWrap"
    $extra.Margin = New-Object System.Windows.Thickness (12, 0, 0, 0)
    $extra.Visibility = "Collapsed"
    Set-GuiDock -Element $extra -Side "Right"
    [void]$foot.Children.Add($extra)

    $detail = New-GuiText -Text "" -Size $script:Type.Body -Color $script:Theme.Muted
    $detail.TextWrapping = "NoWrap"
    $detail.TextTrimming = "CharacterEllipsis"
    $detail.Visibility = "Collapsed"
    [void]$foot.Children.Add($detail)
    [void]$stack.Children.Add($foot)

    $track = $null
    $usedColumn = $null
    $freeColumn = $null
    $fill = $null

    if ($Id -eq "disk") {
        # A barra de uso: duas colunas proporcionais (o usado e o livre), sem medir a largura na tela.
        $track = New-Object System.Windows.Controls.Grid
        $track.Height = [Math]::Max(4, [Math]::Round(6 * [Math]::Sqrt($script:TextScale)))
        $track.Margin = New-Object System.Windows.Thickness (0, 14, 0, 0)
        $track.Visibility = "Collapsed"
        $track.IsHitTestVisible = $false

        $usedColumn = New-Object System.Windows.Controls.ColumnDefinition
        $freeColumn = New-Object System.Windows.Controls.ColumnDefinition
        [void]$track.ColumnDefinitions.Add($usedColumn)
        [void]$track.ColumnDefinitions.Add($freeColumn)

        $rail = New-Object System.Windows.Controls.Border
        $rail.CornerRadius = New-Object System.Windows.CornerRadius 3
        $rail.Background = New-GuiBrush $script:Theme.Track
        [System.Windows.Controls.Grid]::SetColumnSpan($rail, 2)
        [void]$track.Children.Add($rail)

        $fill = New-Object System.Windows.Controls.Border
        $fill.CornerRadius = New-Object System.Windows.CornerRadius 3
        $fill.Background = New-GuiBrush $script:Theme.Bar
        [void]$track.Children.Add($fill)

        [void]$stack.Children.Add($track)
    }

    if ($null -ne $item) {
        $card = New-Object System.Windows.Controls.Button
        $card.Style = $window.FindResource("CardButton")
        $card.Tag = $item
        $card.Content = $stack
        Set-GuiAutomationName -Element $card -Name (Get-WinForgeText '{0}: lendo. Abre: {1}' "$($Label)" "$($item.Label)")
        $card.Add_Click({
            param ($sender, $eventArgs)
            Invoke-GuiNavItem -Item $sender.Tag
        })
    }
    else {
        $card = New-GuiPanelBorder -Padding (New-Object System.Windows.Thickness (20, 18, 20, 18)) -Content $stack
        Set-GuiAutomationName -Element $card -Name (Get-WinForgeText '{0}: lendo' "$($Label)")
    }

    $card.HorizontalAlignment = "Stretch"
    $card.Margin = New-Object System.Windows.Thickness (0, 0, 12, 12)
    if ($card -is [System.Windows.Controls.Button]) { $card.Padding = New-Object System.Windows.Thickness (20, 18, 20, 18) }

    return [PSCustomObject]@{
        Kind = "Card"; Id = $Id; Label = $Label; Holder = $card; Card = $card; Value = $value; ValueBox = $valueBox; Skeleton = $skeleton
        Detail = $detail; Extra = $extra; Track = $track; UsedColumn = $usedColumn; FreeColumn = $freeColumn; Fill = $fill
        Opens = $(if ($null -ne $item) { [string]$item.Label } else { "" }); Strip = $null
        Content = $stack; Rows = @($head, $foot); Grid = $null
    }
}

function New-GuiHomeStrip {
    <#
    A linha do Início com a última manutenção, o reinício pendente e, num notebook, a bateria: um cartão dividido em partes
    iguais, cada uma com o ícone, o nome e o valor à direita; o clique leva à tela do assunto. Uma parte que só existe em
    alguns PCs (a bateria) só aparece quando a leitura confirma, e as colunas se refazem (Update-GuiHomeStripLayout).
    Numa janela estreita, as partes ficam uma embaixo da outra. Devolve o cartão (Card) e as partes de cada fato (Parts).
    #>
    param (
        [Parameter(Mandatory)][string[]]$Ids,
        [Parameter(Mandatory)]$Labels,
        [string[]]$Optional = @()
    )

    $grid = New-Object System.Windows.Controls.Primitives.UniformGrid
    $grid.Rows = 0
    $grid.Columns = $Ids.Count
    $strip = [PSCustomObject]@{ Grid = $grid; Cells = @() }
    $parts = @{}

    foreach ($id in $Ids) {
        $label = [string]$Labels[$id]
        $target = Get-WinForgeHomeFactTarget -Id $id
        $item = $null
        if (-not [string]::IsNullOrEmpty($target)) { $item = Get-WinForgeNavItem -Id $target }

        $row = New-Object System.Windows.Controls.DockPanel
        $row.LastChildFill = $true

        $icon = New-GuiIcon -Name (Get-WinForgeIconName -Id "fact.$id") -Size 18 -Color $script:Theme.Muted
        $icon.Margin = New-Object System.Windows.Thickness (0, 0, 12, 0)
        Set-GuiDock -Element $icon -Side "Left"
        [void]$row.Children.Add($icon)

        # O valor à direita, em seminegrito; enquanto não chega, a barra cinza no lugar dele.
        $end = New-Object System.Windows.Controls.Grid
        $end.VerticalAlignment = "Center"
        $end.Margin = New-Object System.Windows.Thickness (12, 0, 0, 0)
        $skeleton = New-GuiHomeSkeleton -Width 64 -Height 12
        $skeleton.HorizontalAlignment = "Right"
        [void]$end.Children.Add($skeleton)

        $value = New-GuiText -Text "" -Size $script:Type.Body -Bold $true
        $value.TextWrapping = "NoWrap"
        $value.HorizontalAlignment = "Right"
        $value.Visibility = "Collapsed"
        [void]$end.Children.Add($value)
        Set-GuiDock -Element $end -Side "Right"
        [void]$row.Children.Add($end)

        $name = New-GuiText -Text $label -Size $script:Type.Body -Color $script:Theme.Muted
        $name.VerticalAlignment = "Center"
        [void]$row.Children.Add($name)

        # O valor chega com a leitura: a conta é refeita também quando ele muda de tamanho.
        $row.Add_SizeChanged({ Update-GuiSideLayout -Row $this -Side $this.Children[1] -MinText 130 -Taken 32 -Gap 12 })
        $end.Add_SizeChanged({ Update-GuiSideLayout -Row $this.Parent -Side $this -MinText 130 -Taken 32 -Gap 12 })

        $cell = New-Object System.Windows.Controls.Button
        $cell.Style = $window.FindResource("RowButton")
        $cell.MinHeight = 0
        $cell.Padding = New-Object System.Windows.Thickness (20, 16, 20, 16)
        $cell.HorizontalContentAlignment = "Stretch"
        $cell.Tag = $item
        $cell.Content = $row
        Set-GuiAutomationName -Element $cell -Name $(if ($null -ne $item) { (Get-WinForgeText '{0}: lendo. Abre: {1}' "$label" "$($item.Label)") } else { (Get-WinForgeText '{0}: lendo' "$label") })
        $cell.Add_Click({
            param ($sender, $eventArgs)
            if ($null -ne $sender.Tag) { Invoke-GuiNavItem -Item $sender.Tag }
        })

        # O traço entre as partes fica na moldura de cada uma (à esquerda, lado a lado; em cima, uma embaixo da outra).
        $holder = New-Object System.Windows.Controls.Border
        $holder.BorderBrush = New-GuiBrush $script:Theme.Line
        $holder.Child = $cell
        if ($id -in $Optional) { $holder.Visibility = "Collapsed" }
        [void]$grid.Children.Add($holder)
        $strip.Cells += $holder

        $parts[$id] = [PSCustomObject]@{
            Kind = "Cell"; Id = $id; Label = $label; Holder = $holder; Card = $cell; Value = $value; ValueBox = $value; Skeleton = $skeleton
            Detail = $null; Extra = $null; Track = $null; UsedColumn = $null; FreeColumn = $null; Fill = $null
            Opens = $(if ($null -ne $item) { [string]$item.Label } else { "" }); Strip = $strip
            Content = $row; Rows = @($row); Grid = $null
        }
    }

    # As partes ficam dentro dos cantos arredondados do cartão.
    $grid.Add_SizeChanged({
        param ($sender, $eventArgs)

        try {
            $sender.Clip = New-Object System.Windows.Media.RectangleGeometry ((New-Object System.Windows.Rect (0, 0, $sender.ActualWidth, $sender.ActualHeight)), 7, 7)
            if ($eventArgs.WidthChanged) { Update-GuiHomeStripLayout -Strip $sender.Tag }
        }
        catch {
            Write-Verbose "Linha do Início: $($_.Exception.Message)"
        }
    })
    $grid.Tag = $strip

    $card = New-GuiPanelBorder -Padding (New-Object System.Windows.Thickness 0) -Content $grid
    $card.Margin = New-Object System.Windows.Thickness (0, 0, 12, 0)
    Update-GuiHomeStripLayout -Strip $strip

    return [PSCustomObject]@{ Card = $card; Parts = $parts }
}

function Update-GuiHomeStripLayout {
    # As colunas da linha do Início: as partes visíveis lado a lado, ou uma embaixo da outra quando alguma não cabe
    # inteira (Get-WinForgeHomeColumns), com o traço entre elas do lado certo.
    param ([Parameter(Mandatory)]$Strip)

    $visible = @($Strip.Cells | Where-Object { $_.Visibility -ne "Collapsed" })

    # Lado a lado só quando cada parte cabe inteira (o nome sem reticências e o valor), nunca abaixo de 240. O nome de
    # cada parte e o valor mudam com o idioma e com a leitura, então a medida é a do texto de agora, mais o traço (1).
    $need = 240 * $script:TextScale

    if ($Strip.Grid.ActualWidth -gt 0) {
        foreach ($holder in $visible) { $need = [Math]::Max($need, (Measure-GuiNaturalWidth -Element $holder.Child) + 1) }
    }

    $columns = Get-WinForgeHomeColumns -Width $Strip.Grid.ActualWidth -Count $visible.Count -MinWidth $need
    $Strip.Grid.Columns = [Math]::Max(1, $columns)

    $first = $true

    foreach ($holder in $visible) {
        if ($first) { $holder.BorderThickness = New-Object System.Windows.Thickness 0 }
        elseif ($columns -gt 1) { $holder.BorderThickness = New-Object System.Windows.Thickness (1, 0, 0, 0) }
        else { $holder.BorderThickness = New-Object System.Windows.Thickness (0, 1, 0, 0) }

        $first = $false
    }
}

function Measure-GuiNaturalWidth {
    # A largura que um elemento pede sem limite: o texto numa linha só e inteiro (sem as reticências), com as margens.
    # É só a pergunta "quanto ele quer?": no passo seguinte do layout, o WPF mede de novo com a largura de verdade.
    param ([Parameter(Mandatory)][System.Windows.UIElement]$Element)

    if ($Element.Visibility -eq "Collapsed") { return 0.0 }

    $Element.Measure((New-Object System.Windows.Size ([double]::PositiveInfinity, [double]::PositiveInfinity)))
    return [double]$Element.DesiredSize.Width
}

function Get-GuiWordWidth {
    <#
    A largura da palavra mais comprida dos textos à vista em Element (menos os de Except): num espaço menor que ela, o WPF
    parte a palavra no meio. Só mede a palavra que pode passar de Room; se nenhuma pode, devolve 0.
    #>
    param (
        [Parameter(Mandatory)]$Element,
        $Except = $null,
        [double]$Room = 0
    )

    $widest = 0.0
    $pending = New-Object System.Collections.Stack
    $pending.Push($Element)

    while ($pending.Count -gt 0) {
        $item = $pending.Pop()

        if ($null -eq $item -or $item -eq $Except -or $item.Visibility -eq "Collapsed") { continue }

        if ($item -is [System.Windows.Controls.Panel]) {
            foreach ($child in $item.Children) { $pending.Push($child) }
            continue
        }

        if ($item -isnot [System.Windows.Controls.TextBlock]) { continue }

        foreach ($word in @(([string]$item.Text) -split '\s+' | Where-Object { ($_.Length * [double]$item.FontSize) -gt $Room } | Sort-Object -Property Length -Descending | Select-Object -First 3)) {
            $key = "{0}|{1}|{2}|{3}" -f $word, $item.FontSize, $item.FontWeight, $item.FontFamily

            if (-not $script:WordWidths.ContainsKey($key)) {
                $probe = New-Object System.Windows.Controls.TextBlock
                $probe.Text = $word
                $probe.FontSize = $item.FontSize
                $probe.FontWeight = $item.FontWeight
                $probe.FontFamily = $item.FontFamily
                $script:WordWidths[$key] = Measure-GuiNaturalWidth -Element $probe
            }

            $widest = [Math]::Max($widest, [double]$script:WordWidths[$key])
        }
    }

    return $widest
}

function Get-GuiHomeFitWidth {
    <#
    A largura que um cartão do Início precisa para não cortar texto: a linha mais larga dele (Rows: o nome com a seta, o
    complemento com o "em uso"), mais o que a moldura põe em volta (o recuo, o contorno e a margem, medidos como a
    diferença entre o cartão e o conteúdo, ou Frame, quando a parte o traz: nos números do histórico, o recuo e o traço
    mudam com as colunas, e vale o de lado a lado). O valor grande não entra: ele diminui até caber (New-GuiValueBox).
    #>
    param ([Parameter(Mandatory)]$Part)

    $rows = 0.0

    foreach ($row in @($Part.Rows)) {
        if ($null -ne $row) { $rows = [Math]::Max($rows, (Measure-GuiNaturalWidth -Element $row)) }
    }

    if ($null -ne $Part.PSObject.Properties["Frame"]) { $frame = [double]$Part.Frame }
    else { $frame = (Measure-GuiNaturalWidth -Element $Part.Card) - (Measure-GuiNaturalWidth -Element $Part.Content) }

    return ([Math]::Max(0.0, $frame) + $rows)
}

function Update-GuiHomeColumns {
    # As colunas de uma fileira do Início (Set-GuiHomeColumns): Count lado a lado quando cada um fica com MinWidth, ou
    # com o que o texto do cartão mais largo pede (Get-GuiHomeFitWidth); senão, um embaixo do outro.
    param ([Parameter(Mandatory)]$Grid)

    $rule = $Grid.Tag
    $need = [double]$rule.MinWidth

    if ($Grid.ActualWidth -gt 0) {
        foreach ($part in @($rule.Fit)) {
            if ($null -ne $part -and $part.Holder.Visibility -ne "Collapsed") { $need = [Math]::Max($need, (Get-GuiHomeFitWidth -Part $part)) }
        }
    }

    $columns = Get-WinForgeHomeColumns -Width $Grid.ActualWidth -Count $rule.Count -MinWidth $need
    if ($Grid.Columns -ne $columns) { $Grid.Columns = $columns }
    Set-GuiHomeDividers -Holders $rule.Divided -Columns $columns
}

function Set-GuiHomeDividers {
    # O traço entre os números do histórico: lado a lado, à esquerda de cada um depois do primeiro, com o recuo; um
    # embaixo do outro, sem traço e sem recuo (rentes à página, como o primeiro).
    param (
        [object[]]$Holders = @(),
        [int]$Columns
    )

    $index = 0

    foreach ($holder in @($Holders)) {
        if ($null -eq $holder) { continue }

        $side = ($Columns -gt 1 -and $index -gt 0)
        $holder.BorderThickness = New-Object System.Windows.Thickness ($(if ($side) { 1 } else { 0 }), 0, 0, 0)
        $padding = $holder.Child.Padding
        $holder.Child.Padding = New-Object System.Windows.Thickness ($(if ($side) { 20 } else { 0 }), $padding.Top, $padding.Right, $padding.Bottom)
        $index++
    }
}

function Set-GuiHomeColumns {
    # Liga as colunas de uma fileira do Início (UniformGrid) à largura dela: Count lado a lado quando cada um fica com
    # MinWidth (já com o tamanho do texto) e, com Fit (as partes dos cartões), sem cortar o texto de nenhum; senão, um
    # embaixo do outro (Update-GuiHomeColumns). O texto que chega depois (Set-GuiHomeCardText) refaz a conta. Divided:
    # as molduras com o traço entre elas, que acompanham as colunas (Set-GuiHomeDividers).
    param (
        [Parameter(Mandatory)]$Grid,
        [int]$Count,
        [double]$MinWidth,
        [object[]]$Fit = @(),
        [object[]]$Divided = @()
    )

    $Grid.Rows = 0
    $Grid.Columns = [Math]::Max(1, $Count)
    $Grid.Tag = [PSCustomObject]@{ Count = $Count; MinWidth = $MinWidth; Fit = @($Fit); Divided = @($Divided) }
    Set-GuiHomeDividers -Holders $Divided -Columns $Grid.Columns

    foreach ($part in @($Fit)) {
        if ($null -ne $part) { $part.Grid = $Grid }
    }

    $Grid.Add_SizeChanged({
        param ($sender, $eventArgs)

        if (-not $eventArgs.WidthChanged) { return }

        try {
            Update-GuiHomeColumns -Grid $sender
        }
        catch {
            Write-Verbose "Colunas do Início: $($_.Exception.Message)"
        }
    })
}

function New-GuiValueSummary {
    <#
    "Histórico neste PC", no fim do Início: o que o TechInfoCare já fez aqui, só com o que ele anota
    (Get-WinForgeHomeValueSummary): o espaço que as manutenções liberaram, quantas foram feitas e as mudanças anotadas (com
    quantas têm desfazer). Os números ficam grandes, direto na página, com um traço entre eles; cada um leva à tela de onde
    vem. Lado a lado só quando o nome e o número com a nota de cada um cabem inteiros, como nos cartões de "Seu PC"; senão,
    um embaixo do outro. Só os números que existem aparecem; sem nenhum, $null. Devolve o título, o traço e a fileira numa
    peça só.
    #>
    $summary = $null

    try { $summary = Get-WinForgeHomeValueSummary } catch { return $null }

    if ($null -eq $summary -or -not $summary.Visible) { return $null }

    $cells = @()

    if ($null -ne $summary.Freed) {
        $cells += [PSCustomObject]@{ Label = (Get-WinForgeText 'Liberado nas manutenções'); Value = (Format-WinForgeBytes -Bytes ([int64]$summary.Freed)); Note = ""; Opens = "maintenance.history" }
    }

    # Com o histórico cheio, ele guarda só as últimas: "20+".
    if ([int]$summary.Runs -gt 0) {
        $cells += [PSCustomObject]@{ Label = (Get-WinForgeText 'Manutenções feitas'); Value = "$($summary.Runs)$(if ($summary.Full) { '+' })"; Note = ""; Opens = "maintenance.history" }
    }

    if ([int]$summary.Changes -gt 0) {
        $cells += [PSCustomObject]@{ Label = (Get-WinForgeText 'Mudanças anotadas'); Value = "$($summary.Changes)"; Note = $(if ([int]$summary.Undoable -gt 0) { (Get-WinForgeText '{0} com desfazer' "$($summary.Undoable)") } else { "" }); Opens = "maintenance.changes" }
    }

    if ($cells.Count -eq 0) { return $null }

    $heading = New-GuiSectionHeading -Text (Get-WinForgeText 'Histórico neste PC')
    $heading.Margin = New-Object System.Windows.Thickness (0, 30, 12, 12)

    $rule = New-Object System.Windows.Controls.Border
    $rule.Height = 1
    $rule.Background = New-GuiBrush $script:Theme.Line
    $rule.Margin = New-Object System.Windows.Thickness (0, 0, 12, 6)

    $grid = New-Object System.Windows.Controls.Primitives.UniformGrid
    $grid.Margin = New-Object System.Windows.Thickness (0, 0, 12, 0)
    $holders = @()
    $fit = @()

    foreach ($cell in $cells) {
        $item = Get-WinForgeNavItem -Id $cell.Opens

        $button = New-Object System.Windows.Controls.Button
        $button.Style = $window.FindResource("RowButton")
        $button.Padding = New-Object System.Windows.Thickness (0, 12, 16, 12)
        $button.MinHeight = 0
        $button.Tag = $item
        $button.HorizontalContentAlignment = "Left"

        $stack = New-Object System.Windows.Controls.StackPanel
        $name = New-GuiText -Text $cell.Label -Size $script:Type.Body -Color $script:Theme.Muted
        [void]$stack.Children.Add($name)

        # O número grande (diminui até caber na coluna) e, logo ao lado, embaixo, a nota ("27 com desfazer").
        $value = New-Object System.Windows.Controls.DockPanel
        $value.Margin = New-Object System.Windows.Thickness (0, 6, 0, 0)
        $value.LastChildFill = $true

        $number = New-GuiValueBox -Text (New-GuiText -Text $cell.Value -Size $script:Type.TitleLarge -Display)
        $number.VerticalAlignment = "Bottom"
        Set-GuiDock -Element $number -Side "Left"
        [void]$value.Children.Add($number)

        if ($cell.Note) {
            $note = New-GuiText -Text $cell.Note -Size $script:Type.Body -Color $script:Theme.Muted
            $note.TextWrapping = "NoWrap"
            $note.TextTrimming = "CharacterEllipsis"
            $note.VerticalAlignment = "Bottom"
            $note.HorizontalAlignment = "Left"
            $note.Margin = New-Object System.Windows.Thickness (12, 0, 0, 8)
            [void]$value.Children.Add($note)
        }

        [void]$stack.Children.Add($value)
        $button.Content = $stack

        $spoken = "$($cell.Label): $($cell.Value)$(if ($cell.Note) { " $($cell.Note)" })"
        if ($null -ne $item) { $spoken += (Get-WinForgeText '. Abre: {0}' "$($item.Label)") }
        Set-GuiAutomationName -Element $button -Name $spoken
        if ($null -ne $item) { $button.ToolTip = [string]$item.Label }

        $button.Add_Click({
            param ($sender, $eventArgs)
            if ($null -ne $sender.Tag) { Invoke-GuiNavItem -Item $sender.Tag }
        })

        # O traço fino entre os números fica na moldura de cada um (Set-GuiHomeDividers).
        $holder = New-Object System.Windows.Controls.Border
        $holder.BorderBrush = New-GuiBrush $script:Theme.Line
        $holder.Child = $button
        [void]$grid.Children.Add($holder)

        # O que precisa caber inteiro (Get-GuiHomeFitWidth): o nome e o número com a nota. Lado a lado, o primeiro tem só o
        # recuo da direita; os outros, também o da esquerda e o traço (Set-GuiHomeDividers).
        $frame = $(if ($holders.Count -eq 0) { $button.Padding.Right } else { 20 + $button.Padding.Right + 1 })
        $fit += [PSCustomObject]@{ Holder = $holder; Card = $button; Content = $stack; Rows = @($name, $value); Frame = $frame; Grid = $null }
        $holders += $holder
    }

    Set-GuiHomeColumns -Grid $grid -Count $cells.Count -MinWidth (200 * $script:TextScale) -Fit $fit -Divided $holders

    # O título, o traço e os números numa peça só: a parte entra (ou fica de fora) inteira (Add-GuiHomePart).
    $section = New-Object System.Windows.Controls.StackPanel
    foreach ($part in @($heading, $rule, $grid)) { [void]$section.Children.Add($part) }

    return $section
}

function Add-GuiHomePart {
    <#
    Põe uma parte do Início na tela (em Panel; sem ele, na página). Cada parte vem numa peça só ("Seu PC" com o título, os
    cartões e a linha; o histórico com o título, o traço e os números) e entra inteira. Se o WPF recusar a entrada (um valor
    que ele não aceita só aparece quando a parte entra na tela), ela fica de fora inteira, sem um título ou um traço
    sobrando; o alto da página diz qual parte faltou, e o motivo vai para o log da janela (Add-WinForgeWindowProblem), que
    o Pacote de suporte leva. Sem isso, a janela, que roda sem console, perderia a parte sem deixar rastro. $true quando entrou.
    #>
    param (
        [Parameter(Mandatory)]$Element,
        [Parameter(Mandatory)][string]$Name,
        $Panel = $null
    )

    if ($null -eq $Panel) { $Panel = $contentPanel }

    try {
        [void]$Panel.Children.Add($Element)
        return $true
    }
    catch {
        $reasons = @()
        $exception = $_.Exception

        # O erro de verdade costuma vir por dentro (a chamada do .NET embrulha o do WPF).
        while ($null -ne $exception -and $reasons.Count -lt 4) {
            $reasons += "$($exception.GetType().FullName): $($exception.Message)"
            $exception = $exception.InnerException
        }

        Add-WinForgeWindowProblem -Part "$(Get-WinForgeText 'Início') > $Name ($($Element.GetType().Name))" -Reason $reasons
        Show-GuiHomeProblem -Name $Name
        return $false
    }
}

function Show-GuiHomeProblem {
    # O aviso no alto do Início quando uma parte não pôde ser mostrada (Add-GuiHomePart): quais faltaram e onde ficou o
    # motivo. Um aviso só, com todas as partes, refeito a cada uma.
    param ([Parameter(Mandatory)][string]$Name)

    if ($null -eq $script:HomeProblems) { return }

    if ($Name -notin @($script:HomeProblemParts)) { $script:HomeProblemParts = @($script:HomeProblemParts) + $Name }

    $script:HomeProblems.Children.Clear()
    $text = (Get-WinForgeText 'Parte do Início não pôde ser mostrada: {0}. O motivo vai no Pacote de suporte (Sobre o TechInfoCare).' "$(Join-WinForgeList -Items @($script:HomeProblemParts))")

    try { [void]$script:HomeProblems.Children.Add((New-GuiNotice -Text $text)) } catch { Write-Verbose "Aviso do Início: $($_.Exception.Message)" }
}

function New-GuiScoreBlock {
    <#
    A nota de saúde, à direita do cartão: o número grande com "/ 100" na mesma linha de base, os dez traços
    (Get-WinForgeScoreMarks: cheios na cor da nota, vazios no trilho) e, embaixo, a hora da leitura com o botão de ler de
    novo. Score negativo = ainda sem nota (um traço no lugar do número, os traços vazios). A largura (Width) acompanha o
    tamanho do texto do Windows, e o número diminui até caber nela.
    #>
    param (
        [int]$Score,
        [string]$Color,
        [double]$Width
    )

    $block = New-Object System.Windows.Controls.StackPanel
    $block.Width = $Width
    $block.VerticalAlignment = "Center"

    # O número e "/ 100" num texto só, para ficarem na mesma linha de base.
    $number = New-Object System.Windows.Controls.TextBlock
    $number.TextWrapping = "NoWrap"
    Set-GuiDisplayFont -Element $number

    $big = New-Object System.Windows.Documents.Run
    $big.Text = $(if ($Score -lt 0) { "–" } else { "$Score" })
    $big.FontSize = $script:Type.Display
    $big.FontWeight = [System.Windows.FontWeights]::Bold
    $big.Foreground = New-GuiBrush $script:Theme.Text
    [void]$number.Inlines.Add($big)

    # O espaço entre os dois no tamanho do número, como no desenho.
    $gap = New-Object System.Windows.Documents.Run
    $gap.Text = " "
    $gap.FontSize = $script:Type.Display
    [void]$number.Inlines.Add($gap)

    $of = New-Object System.Windows.Documents.Run
    $of.Text = "/ 100"
    $of.FontSize = $script:Type.Subtitle
    $of.Foreground = New-GuiBrush $script:Theme.Muted
    [void]$number.Inlines.Add($of)

    [void]$block.Children.Add((New-GuiValueBox -Text $number))

    $marks = New-Object System.Windows.Controls.Primitives.UniformGrid
    $marks.Rows = 1
    $marks.Columns = 10
    $marks.Height = [Math]::Max(4, [Math]::Round(5 * [Math]::Sqrt($script:TextScale)))
    $marks.Margin = New-Object System.Windows.Thickness (0, 8, -4, 0)
    $marks.IsHitTestVisible = $false
    $filled = Get-WinForgeScoreMarks -Score $Score -Count 10

    for ($i = 0; $i -lt 10; $i++) {
        $mark = New-Object System.Windows.Controls.Border
        $mark.CornerRadius = New-Object System.Windows.CornerRadius 2
        $mark.Margin = New-Object System.Windows.Thickness (0, 0, 4, 0)
        $mark.Background = New-GuiBrush $(if ($i -lt $filled) { $Color } else { $script:Theme.Track })
        [void]$marks.Children.Add($mark)
    }

    [void]$block.Children.Add($marks)

    $stamp = New-GuiHomeStampBar
    $stamp.Margin = New-Object System.Windows.Thickness (0, 10, 0, 0)
    [void]$block.Children.Add($stamp)

    return $block
}

function New-GuiHealthButtons {
    # Os dois caminhos para cuidar do PC, sempre à mão: Verificar o PC (que confere e corrige num clique o que é seguro) e
    # o Otimizar (a manutenção guiada, em três níveis), nessa ordem, do mais leve ao mais completo. Eles não dependem da
    # leitura: aparecem também enquanto a nota é calculada e quando ela não pôde ser calculada. PrimaryId é o que fica em
    # destaque (Update-GuiHealthCard decide): o Otimizar sem pontos de atenção; com pontos, o que resolve o mais pesado,
    # que pode ser um destes ("" quando é o botão do próprio ponto). Verificar vírus fica na página Segurança, aonde o
    # cartão Proteção leva. Os dois são maiores que os botões comuns: são o caminho principal da tela. Com a janela sem
    # Administrador, cada um traz o escudo no lugar do ícone e diz, na dica e ao Narrador, que pede Administrador, como o
    # botão do destaque das páginas (New-GuiHeroCard) e o da configuração inicial: o clique pede para reabrir a janela.
    param ([AllowEmptyString()][string]$PrimaryId = "maintenance.recommended")

    $buttons = New-Object System.Windows.Controls.WrapPanel

    # O ícone de cada botão é o do item na navegação (Get-WinForgeIconName), o mesmo da página Manutenção: um ícone para
    # cada ação, em todas as telas.
    foreach ($id in @("maintenance.checkup", "maintenance.recommended")) {
        $navItem = Get-WinForgeNavItem -Id $id

        if ($null -eq $navItem) { continue }

        $needsAdmin = ([bool]$navItem.RequiresAdmin -and -not $script:IsAdmin)
        $go = New-GuiButton -Text $navItem.Label -Kind $(if ($id -eq $PrimaryId) { "Primary" } else { "Secondary" }) -Icon $(if ($needsAdmin) { "admin" } else { Get-WinForgeIconName -Id $id }) -Tag $navItem
        $tip = @(@([string]$navItem.Description, $(if ($needsAdmin) { (Get-WinForgeText 'Pede Administrador ao executar') } else { "" })) | Where-Object { -not [string]::IsNullOrEmpty($_) })
        if ($tip.Count -gt 0) { $go.ToolTip = ($tip -join "`n") }
        if ($needsAdmin) { Set-GuiAutomationName -Element $go -Name "$($navItem.Label)$(Get-WinForgeText '. Pede Administrador ao executar')" }
        $go.Padding = New-Object System.Windows.Thickness (16, 10, 18, 10)
        $go.Margin = New-Object System.Windows.Thickness (0, 0, 12, 4)
        $go.Add_Click({
            param ($sender, $eventArgs)
            Invoke-GuiNavItem -Item $sender.Tag
        })
        [void]$buttons.Children.Add($go)
    }

    return $buttons
}

function Set-GuiHeroLayout {
    # A nota à direita da frase (Wide), numa faixa inclinada, ou embaixo dos botões, sem a faixa; muda só quando o arranjo
    # muda.
    param (
        [Parameter(Mandatory)]$Grid,
        [bool]$Wide
    )

    $parts = $Grid.Tag
    if ($parts.Wide -eq $Wide) { return }
    $parts.Wide = $Wide

    $score = $parts.Score

    if ($Wide) {
        [System.Windows.Controls.Grid]::SetColumn($score, 1)
        [System.Windows.Controls.Grid]::SetRow($score, 0)
        $score.Margin = New-Object System.Windows.Thickness (52, 0, 0, 0)
        $score.HorizontalAlignment = "Right"
    }
    else {
        [System.Windows.Controls.Grid]::SetColumn($score, 0)
        [System.Windows.Controls.Grid]::SetRow($score, 1)
        $score.Margin = New-Object System.Windows.Thickness (0, 24, 0, 0)
        $score.HorizontalAlignment = "Left"
    }

    Update-GuiHeroBand -Parts $parts
}

function Update-GuiHeroBand {
    <#
    A faixa inclinada atrás da nota (Get-WinForgeHeroBand), com uma linha fina no lado inclinado e outra paralela a ele. Na
    altura da frase em letras grandes, ela passa no vão entre a frase e a nota (24 pixels à esquerda da nota), e as linhas não
    cortam nenhuma das duas. Só com a nota ao lado da frase e fora do contraste alto; refeita quando o cartão muda de tamanho.
    Com pontos de atenção embaixo, ela fica só na parte de cima, até o traço que os separa (Get-GuiHeroBandHeight).
    #>
    param ([Parameter(Mandatory)]$Parts)

    $frame = $Parts.Frame
    $band = $null

    if ($Parts.Wide -and $script:ThemeName -ne "Contrast") {
        $width = [double]$frame.ActualWidth
        $height = Get-GuiHeroBandHeight -Parts $Parts
        $middle = $Parts.Headline.TranslatePoint((New-Object System.Windows.Point (0, ([double]$Parts.Headline.ActualHeight / 2))), $frame).Y
        $start = $width - $Parts.Inset - $Parts.ScoreWidth - 24 + [Math]::Round(0.9 * $middle)
        $band = Get-WinForgeHeroBand -Width $width -Height $height -Start $start -Slant ([Math]::Round(0.9 * $height)) -Gap 12
    }

    if ($null -eq $band) {
        foreach ($shape in @($Parts.Band, $Parts.Edge, $Parts.Trail)) { $shape.Visibility = "Collapsed" }
        return
    }

    $points = New-Object System.Windows.Media.PointCollection
    foreach ($point in $band.Points) { [void]$points.Add((New-Object System.Windows.Point ($point[0], $point[1]))) }
    $Parts.Band.Points = $points

    foreach ($pair in @(@($Parts.Edge, $band.Edge), @($Parts.Trail, $band.Trail))) {
        $pair[0].X1 = $pair[1][0][0]; $pair[0].Y1 = $pair[1][0][1]
        $pair[0].X2 = $pair[1][1][0]; $pair[0].Y2 = $pair[1][1][1]
    }

    foreach ($shape in @($Parts.Band, $Parts.Edge, $Parts.Trail)) { $shape.Visibility = "Visible" }
}

function Get-GuiHeroBandHeight {
    <#
    A altura da faixa inclinada da nota: o cartão inteiro sem pontos de atenção; com eles, só até o traço que os separa da
    frase e da nota. Atravessando a lista, as duas linhas finas da faixa cortariam o texto e os botões dos pontos, e o
    lado inclinado ficaria tão comprido quanto a lista.
    #>
    param ([Parameter(Mandatory)]$Parts)

    $height = [double]$Parts.Frame.ActualHeight

    if ($null -ne $Parts.Rule -and $null -ne $Parts.Grid -and $null -ne $Parts.Content) {
        $top = [double]$Parts.Content.Margin.Top + [double]$Parts.Grid.ActualHeight + [double]$Parts.Rule.Margin.Top
        if ($top -gt 0 -and $top -lt $height) { $height = $top }
    }

    return $height
}

function Update-GuiHealthCard {
    <#
    O cartão da nota de saúde, no alto do Início. À esquerda: "Saúde do PC" com o ícone do estado, a frase do estado (grande,
    e que diminui até caber, sem cortar), o resumo e os botões Verificar o PC e Otimizar. À direita, numa faixa inclinada: a
    nota, os dez traços e a hora da leitura com o botão de ler de novo (New-GuiScoreBlock). Embaixo, cada ponto de atenção
    com o botão que o resolve. Numa janela estreita (ou com o texto do Windows grande), a nota desce para baixo dos botões e
    a faixa some (Test-WinForgeHeroWide). Sem nota (Health $null), o cartão mostra que a leitura está em andamento; com
    -Failed, que a nota não pôde ser montada.
    #>
    param (
        $Health,
        [switch]$Failed
    )

    # A nota é refeita quando a leitura termina: quem estava num botão dela com o teclado continua nele.
    $focus = Get-GuiHomeHealthFocus
    $script:HomeHealth.Children.Clear()

    $issues = @()
    $line = ""
    $score = -1
    $tone = "Muted"

    # Nada do que forma a nota foi lido, e nenhum ponto apareceu: um "100" não diria nada sobre o PC.
    $unknown = ($null -ne $Health -and -not (Test-WinForgeHealthKnown -Health $Health))

    if ($Failed -or $unknown -or $null -eq $Health) {
        if ($Failed) {
            $title = (Get-WinForgeText 'Não foi possível calcular a nota')
            $line = (Get-WinForgeText 'Os cartões abaixo mostram o que foi lido. Tente ler de novo.')
            $spoken = (Get-WinForgeText 'Saúde do PC: não foi possível calcular a nota')
        }
        elseif ($unknown) {
            $title = (Get-WinForgeText 'Não foi possível avaliar o PC')
            $line = (Get-WinForgeText 'Nenhuma das leituras que formam a nota respondeu. Tente ler de novo.')
            $spoken = (Get-WinForgeText 'Saúde do PC: não foi possível avaliar')
        }
        else {
            # "Lendo", e não "Verificando": verificar é com Verificar o PC e Verificar vírus, que mudam o PC.
            $title = (Get-WinForgeText 'Lendo o estado do PC...')
            $line = (Get-WinForgeText 'Cada cartão abaixo aparece assim que é lido.')
            $spoken = (Get-WinForgeText 'Saúde do PC: lendo o estado do PC')
        }
    }
    else {
        $tone = $(if ($Health.Level -eq "Bad") { "Bad" } elseif ($Health.Level -eq "Warn") { "Warn" } else { "Ok" })
        $score = [int]$Health.Score
        $issues = @($Health.Issues | Where-Object { $null -ne $_ })

        $title = Get-WinForgeHealthHeadline -Health $Health

        # Com os pontos à vista logo abaixo, a frase não os conta de novo: fica só o que não pôde ser lido.
        $line = Get-WinForgeHealthSummary -Health $Health -WithoutCount:($issues.Count -gt 0)
        $spoken = (Get-WinForgeText 'Saúde do PC: nota {0} de 100, {1}. {2}' "$($Health.Score)" "$($Health.Label)" "$(Get-WinForgeHealthSummary -Health $Health)")
    }

    $colors = $script:LevelColors[$tone]

    # Um botão por ação e um destaque só (Get-WinForgeHealthActionPlan): o ponto que se resolve com Verificar o PC não
    # ganha outro botão igual, e, sendo o mais pesado, é o da nota que fica em destaque.
    $plan = Get-WinForgeHealthActionPlan -Issues $issues
    $primaryId = [string]$plan.PrimaryId

    # Enquanto o PC é lido, nenhum botão fica em destaque: qual deles merece só se sabe no fim, e a cor não pula de um para
    # outro.
    if ($null -eq $Health -and -not $Failed) { $primaryId = "" }

    # A frase, o resumo e os botões (coluna 0) | a nota (coluna 1, ou embaixo, na linha 1, quando não cabe ao lado).
    $grid = New-Object System.Windows.Controls.Grid
    $textColumn = New-Object System.Windows.Controls.ColumnDefinition
    $scoreColumn = New-Object System.Windows.Controls.ColumnDefinition
    $scoreColumn.Width = [System.Windows.GridLength]::Auto
    [void]$grid.ColumnDefinitions.Add($textColumn)
    [void]$grid.ColumnDefinitions.Add($scoreColumn)
    [void]$grid.RowDefinitions.Add((New-Object System.Windows.Controls.RowDefinition))
    $scoreRow = New-Object System.Windows.Controls.RowDefinition
    $scoreRow.Height = [System.Windows.GridLength]::Auto
    [void]$grid.RowDefinitions.Add($scoreRow)

    $text = New-Object System.Windows.Controls.StackPanel
    $text.VerticalAlignment = "Center"

    $kicker = New-Object System.Windows.Controls.StackPanel
    $kicker.Orientation = "Horizontal"
    $glyph = New-GuiIcon -Name $colors.Icon -Size 18 -Color $colors.Dot
    $glyph.Margin = New-Object System.Windows.Thickness (0, 0, 8, 0)
    [void]$kicker.Children.Add($glyph)
    $kickerText = New-GuiText -Text (Get-WinForgeText 'Saúde do PC') -Size $script:Type.Body -Color $colors.Dot -Bold $true
    $kickerText.VerticalAlignment = "Center"
    [void]$kicker.Children.Add($kickerText)
    [void]$text.Children.Add($kicker)

    $headline = New-GuiText -Text $title -Size $script:Type.TitleLarge -Display
    Set-GuiAutomationName -Element $headline -Name $spoken
    try { [System.Windows.Automation.AutomationProperties]::SetLiveSetting($headline, [System.Windows.Automation.AutomationLiveSetting]::Polite) } catch { Write-Verbose "Leitor de tela: $($_.Exception.Message)" }
    # Com o texto do Windows grande, a frase quebra em linhas, no tamanho pedido; no normal, ela fica numa linha só.
    $headlineBox = $(if ($script:TextScale -gt 1) { $headline } else { New-GuiValueBox -Text $headline })
    $headlineBox.Margin = New-Object System.Windows.Thickness (0, 10, 0, 0)
    [void]$text.Children.Add($headlineBox)
    $script:HomeHeadline = $headline

    if (-not [string]::IsNullOrEmpty($line)) {
        $lineText = New-GuiText -Text $line -Size $script:Type.Body -Color $script:Theme.Muted
        $lineText.Margin = New-Object System.Windows.Thickness (0, 6, 0, 0)
        [void]$text.Children.Add($lineText)
    }

    $buttonRow = New-GuiHealthButtons -PrimaryId $primaryId
    $buttonRow.Margin = New-Object System.Windows.Thickness (0, 22, 0, 0)
    [void]$text.Children.Add($buttonRow)

    [System.Windows.Controls.Grid]::SetColumn($text, 0)
    [void]$grid.Children.Add($text)

    # O leitor de tela e o Tab chegam à nota (e ao botão de ler de novo) depois dos botões, nos dois arranjos.
    $scoreWidth = [Math]::Round(216.0 * [Math]::Sqrt($script:TextScale))
    $scoreBlock = New-GuiScoreBlock -Score $score -Color $colors.Dot -Width $scoreWidth
    [void]$grid.Children.Add($scoreBlock)

    $content = New-Object System.Windows.Controls.StackPanel
    $content.Margin = New-Object System.Windows.Thickness (28, 24, 28, 24)
    [void]$content.Children.Add($grid)
    $rule = $null

    if ($issues.Count -gt 0) {
        $rule = New-Object System.Windows.Controls.Border
        $rule.Height = 1
        $rule.Background = New-GuiBrush $script:Theme.Line
        $rule.Margin = New-Object System.Windows.Thickness (0, 22, 0, 6)
        [void]$content.Children.Add($rule)
    }

    $index = 0

    foreach ($issue in $issues) {
        $rowPlan = @($plan.Rows)[$index]
        $index++

        $row = New-Object System.Windows.Controls.DockPanel
        $row.Margin = New-Object System.Windows.Thickness (0, 6, 0, 0)
        # Sem botão na linha, a altura de um botão mantém o espaço entre os pontos igual.
        $row.MinHeight = 32 * $script:TextScale

        # O botão do primeiro ponto (o mais pesado) é o principal da tela; os outros, comuns. Um ponto que se resolve com um
        # dos botões da nota (Verificar o PC) fica sem botão: o da nota faz o mesmo, logo acima.
        if ([bool]$rowPlan.Button) {
            # O que pede Administrador, com a janela sem ele, traz o escudo, como os botões da nota (New-GuiHealthButtons).
            $fixItem = Get-WinForgeNavItem -Id ([string]$issue.Target)
            $fixAdmin = ($null -ne $fixItem -and [bool]$fixItem.RequiresAdmin -and -not $script:IsAdmin)
            $fix = New-GuiButton -Text $issue.ButtonText -Kind $(if ([bool]$rowPlan.Primary) { "Primary" } else { "Secondary" }) -Icon $(if ($fixAdmin) { "admin" } else { "" }) -Tag $issue
            $fix.Margin = New-Object System.Windows.Thickness (12, 0, 0, 0)
            $fix.VerticalAlignment = "Center"
            if ($fixAdmin) { $fix.ToolTip = (Get-WinForgeText 'Pede Administrador ao executar') }
            Set-GuiDock -Element $fix -Side "Right"
            # A gravidade não fica só na cor e no desenho do ícone: o leitor de tela ouve "(grave)".
            Set-GuiAutomationName -Element $fix -Name "$($issue.ButtonText): $($issue.Text)$(if ($issue.Severe) { (Get-WinForgeText ' (grave)') })$(if ($fixAdmin) { (Get-WinForgeText '. Pede Administrador ao executar') })"
            $fix.Add_Click({
                param ($sender, $eventArgs)
                Invoke-GuiNextStep -Next ([string]$sender.Tag.Target) -Title ([string]$sender.Tag.ButtonText)
            })
            [void]$row.Children.Add($fix)
        }

        # Um ponto grave (que limita a nota) tem o círculo vermelho; os demais, o triângulo amarelo.
        $issueGlyph = New-GuiIcon -Name $(if ($issue.Severe) { "error-circle" } else { "warning" }) -Size 18 -Color $(if ($issue.Severe) { $script:Theme.Bad } else { $script:Theme.Warn })
        $issueGlyph.Margin = New-Object System.Windows.Thickness (0, 0, 12, 0)
        Set-GuiDock -Element $issueGlyph -Side "Left"
        [void]$row.Children.Add($issueGlyph)

        $issueText = New-GuiText -Text $issue.Text -Size $script:Type.Body
        $issueText.VerticalAlignment = "Center"
        [void]$row.Children.Add($issueText)
        if ([bool]$rowPlan.Button) { $row.Add_SizeChanged({ Update-GuiSideLayout -Row $this -Side $this.Children[0] -MinText 130 -Taken 30 -Gap 12 }) }

        [void]$content.Children.Add($row)
    }

    # A faixa inclinada fica atrás do conteúdo, no cartão inteiro (sem o espaçamento), e os cantos a cortam. Num Canvas,
    # que não pede tamanho: a faixa de uma largura anterior não segura o cartão largo quando a janela diminui.
    $frame = New-Object System.Windows.Controls.Grid
    $decor = New-Object System.Windows.Controls.Canvas
    $decor.IsHitTestVisible = $false

    $band = New-Object System.Windows.Shapes.Polygon
    $band.Fill = New-GuiBrush $script:Theme.HeroPanel
    $band.Visibility = "Collapsed"
    [void]$decor.Children.Add($band)

    $edge = New-Object System.Windows.Shapes.Line
    $trail = New-Object System.Windows.Shapes.Line

    foreach ($stroke in @($edge, $trail)) {
        $stroke.Stroke = New-GuiBrush $script:Theme.Line
        $stroke.StrokeThickness = 1
        $stroke.Visibility = "Collapsed"
        [void]$decor.Children.Add($stroke)
    }

    [void]$frame.Children.Add($decor)
    [void]$frame.Children.Add($content)

    $parts = @{
        Score = $scoreBlock; Wide = $null; Frame = $frame; Band = $band; Edge = $edge; Trail = $trail
        ScoreWidth = $scoreWidth; Inset = $content.Margin.Right; Content = $content; Grid = $grid; Rule = $rule; Headline = $headlineBox
    }
    $grid.Tag = $parts
    Set-GuiHeroLayout -Grid $grid -Wide $true

    $grid.Add_SizeChanged({
        param ($sender, $eventArgs)

        if (-not $eventArgs.WidthChanged) { return }

        try {
            Set-GuiHeroLayout -Grid $sender -Wide (Test-WinForgeHeroWide -Width $sender.ActualWidth -ScoreWidth ($sender.Tag.ScoreWidth + 52) -MinText (320 * $script:TextScale))
        }
        catch {
            Write-Verbose "Arranjo da nota: $($_.Exception.Message)"
        }
    })

    $frame.Tag = $parts
    $frame.Add_SizeChanged({
        param ($sender, $eventArgs)

        try {
            $sender.Clip = New-Object System.Windows.Media.RectangleGeometry ((New-Object System.Windows.Rect (0, 0, $sender.ActualWidth, $sender.ActualHeight)), 8, 8)
            Update-GuiHeroBand -Parts $sender.Tag
        }
        catch {
            Write-Verbose "Faixa da nota: $($_.Exception.Message)"
        }
    })

    $border = New-GuiOutlinedBorder -Background $script:Theme.Hero -BorderColor $script:Theme.Line -Radius 8 -Padding (New-Object System.Windows.Thickness 0)
    Set-GuiPanelContent -Panel $border -Content $frame
    Set-GuiAutomationName -Element $border -Name $spoken

    if ((Add-GuiHomePart -Element $border -Name (Get-WinForgeText 'Saúde do PC') -Panel $script:HomeHealth) -and $focus) {
        Restore-GuiHomeHealthFocus -Key $focus
    }
}
