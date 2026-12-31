# SPDX-License-Identifier: GPL-3.0-only
# Copyright (C) 2026 Guilherme Henn

# As páginas Ajustes do Windows e Personalização: a lista de chaves, a mudança na própria linha e o Atualizar estado.
#
# Uma parte do TechInfoCare.Gui.ps1, que a carrega: usa as variáveis dele (os elementos da janela e o estado).

function New-GuiTweakRow {
    # Uma linha de ajuste dentro do grupo da categoria: nome, descrição e avisos, o estado e a chave liga/desliga.
    param ([Parameter(Mandatory)]$Tweak)

    # Fundo e contorno transparentes; ganham cor quando a busca traz a pessoa até este ajuste (Set-GuiTweakFocus).
    $border = New-GuiOutlinedBorder -Radius 4 -Padding (New-Object System.Windows.Thickness (10, 11, 10, 11))
    $border.Margin = New-Object System.Windows.Thickness (-10, 2, -10, 2)
    $border.Tag = [string]$Tweak.Id

    $grid = New-Object System.Windows.Controls.Grid
    $textColumn = New-Object System.Windows.Controls.ColumnDefinition
    $captionColumn = New-Object System.Windows.Controls.ColumnDefinition
    $captionColumn.Width = [System.Windows.GridLength]::Auto
    $captionColumn.MinWidth = 120
    $switchColumn = New-Object System.Windows.Controls.ColumnDefinition
    $switchColumn.Width = [System.Windows.GridLength]::Auto
    [void]$grid.ColumnDefinitions.Add($textColumn)
    [void]$grid.ColumnDefinitions.Add($captionColumn)
    [void]$grid.ColumnDefinitions.Add($switchColumn)

    $text = New-Object System.Windows.Controls.StackPanel
    [void]$text.Children.Add((New-GuiText -Text $Tweak.Name -Size $script:Type.Body -Bold $true))

    # A frase curta (até 60 letras); a inteira, quando é outra, aparece ao passar o mouse.
    $detail = [string](Get-WinForgeTweakField -Entry $Tweak -Name "Detail" -Default $Tweak.Description)
    $description = New-GuiText -Text $Tweak.Description -Size $script:Type.Caption -Color $script:Theme.Muted
    $description.Margin = New-Object System.Windows.Thickness (0, 2, 0, 0)
    [void]$text.Children.Add($description)
    if ($detail -and $detail -ne [string]$Tweak.Description) { $text.ToolTip = $detail }

    $catalogWarning = [string](Get-WinForgeTweakField -Entry $Tweak -Name "CatalogWarning" -Default "")
    if (-not [string]::IsNullOrWhiteSpace($catalogWarning)) {
        # Aviso reforçado do catálogo (lote 8): energia, hibernação, GPU e estabilidade, em qualquer perfil.
        $warning = New-GuiText -Text $catalogWarning -Size $script:Type.Caption -Color $script:Theme.Warn
        $warning.Margin = New-Object System.Windows.Thickness (0, 2, 0, 0)
        [void]$text.Children.Add($warning)
    }

    if (-not [string]::IsNullOrWhiteSpace($Tweak.LaptopNote)) {
        # O aviso já começa com "Em notebook" ("Em notebook, consome mais bateria..."): vai como está, na cor de atenção.
        $warning = New-GuiText -Text ([string]$Tweak.LaptopNote) -Size $script:Type.Caption -Color $script:Theme.Warn
        $warning.Margin = New-Object System.Windows.Thickness (0, 2, 0, 0)
        [void]$text.Children.Add($warning)
    }

    # Uma política decide a opção: a chave mostra como ela a deixou e fica desligada, como nas Configurações do Windows.
    $byPolicy = [bool](Get-WinForgeTweakField -Entry $Tweak -Name "ByPolicy" -Default $false)

    if ($byPolicy) {
        $ruled = New-GuiText -Text (Get-WinForgeText 'Uma política deste PC decide esta opção') -Size $script:Type.Caption -Color $script:Theme.Muted
        $ruled.Margin = New-Object System.Windows.Thickness (0, 2, 0, 0)
        [void]$text.Children.Add($ruled)
    }

    $needsAdmin = ([bool]$Tweak.RequiresAdmin -and -not $script:IsAdmin)

    [System.Windows.Controls.Grid]::SetColumn($text, 0)
    [void]$grid.Children.Add($text)

    # A chave mostra o recurso do Windows como ele está agora (lido na abertura da página): ativado ou desativado.
    $inverted = [bool](Get-WinForgeTweakField -Entry $Tweak -Name "Inverted" -Default $false)
    $state = Get-WinForgeTweakSwitchState -Status $Tweak.Status -Inverted $inverted
    $colors = @{ Normal = $script:Theme.Text; Warn = $script:Theme.Warn; Muted = $script:Theme.Muted }

    # Elevado com outra conta, o estado lido de um ajuste do perfil do usuário seria o dessa conta, e a chave não o muda: a
    # linha diz "Outra conta", e a chave fica desligada (o resumo do alto diz por quê).
    $otherAccount = [bool](Get-WinForgeTweakField -Entry $Tweak -Name "OtherAccount" -Default $false)
    $captionText = $(if ($otherAccount) { (Get-WinForgeText 'Outra conta') } else { $state.Caption })
    $captionColor = $(if ($otherAccount) { $script:Theme.Muted } else { $colors[[string]$state.Level] })

    $caption = New-GuiText -Text $captionText -Size $script:Type.Caption -Color $captionColor -Bold $true
    $caption.VerticalAlignment = "Center"
    $caption.TextAlignment = "Right"

    # Pede Administrador: o escudo antes do estado, como nos botões do Windows (a frase fica na dica da chave).
    $status = New-Object System.Windows.Controls.StackPanel
    $status.Orientation = "Horizontal"
    $status.HorizontalAlignment = "Right"
    $status.VerticalAlignment = "Center"
    $status.Margin = New-Object System.Windows.Thickness (16, 0, 14, 0)

    if ($needsAdmin) {
        $shield = New-GuiIcon -Name "admin" -Size 16 -Color $script:Theme.Muted
        $shield.Margin = New-Object System.Windows.Thickness (0, 0, 8, 0)
        $shield.ToolTip = (Get-WinForgeText 'Pede Administrador ao executar')
        $shield.IsHitTestVisible = $true
        [void]$status.Children.Add($shield)
    }

    [void]$status.Children.Add($caption)
    [System.Windows.Controls.Grid]::SetColumn($status, 1)
    [void]$grid.Children.Add($status)

    $toggle = New-Object System.Windows.Controls.Primitives.ToggleButton
    $toggle.Style = $window.FindResource("SwitchToggle")
    $toggle.IsChecked = $state.IsOn
    $toggle.Tag = $Tweak
    $toggle.VerticalAlignment = "Center"
    $toggle.ToolTip = $(if ($otherAccount) { (Get-WinForgeText 'Vale para o perfil do usuário, e o TechInfoCare está elevado com outra conta.') } elseif ($byPolicy) { (Get-WinForgeText 'Quem decide é uma política da empresa ou de outro programa: o Windows ignora esta chave.') } elseif ($needsAdmin) { (Get-WinForgeText 'Ligue para ativar e desligue para desativar. Pede Administrador ao executar.') } else { (Get-WinForgeText 'Ligue para ativar e desligue para desativar.') })
    if ($otherAccount -or $byPolicy) { $toggle.IsEnabled = $false }
    if (Test-WinForgeServerProfile) {
        $toggle.IsEnabled = $false
        $toggle.ToolTip = (Get-WinForgeText 'Perfil Servidor: somente leitura; ajustes não são alterados aqui.')
    }
    Set-GuiAutomationName -Element $toggle -Name $Tweak.Name

    # O leitor de tela lê também o que o ajuste faz (a frase inteira), não só o nome.
    try { [System.Windows.Automation.AutomationProperties]::SetHelpText($toggle, $detail) } catch { Write-Verbose "Leitor de tela: $($_.Exception.Message)" }

    $toggle.Add_Click({
        param ($sender, $eventArgs)
        $tweak = $sender.Tag

        # A chave só mostra o estado real: volta ao que era e deixa a ação decidir (o novo estado aparece lido de novo do
        # Windows, na linha ou ao voltar da tela de execução). Assim, uma ação cancelada ou que falha nunca deixa a chave
        # mentindo.
        $shown = (Get-WinForgeTweakSwitchState -Status $tweak.Status -Inverted ([bool](Get-WinForgeTweakField -Entry $tweak -Name "Inverted" -Default $false))).IsOn
        $sender.IsChecked = $shown

        # Com o estado não identificado, a ação pergunta o que fazer (a chave não diz se vai ativar ou desativar). Com ele,
        # a ação recebe o estado pedido (o oposto do que a chave mostrava): se o Windows mudou depois que a página foi
        # aberta e já está assim, nada muda.
        $known = ([string]$tweak.Status -in @("Aplicado", "Padrão"))
        $want = $(if (-not $known) { "" } elseif ($shown) { "Off" } else { "On" })

        try {
            # A chave muda na própria linha: a tela de execução só abre se a ação perguntar algo ou terminar com
            # algo a ler.
            Start-GuiAction -Label $tweak.Name -Command (Get-GuiTweakCommand -Id $tweak.Id -Ask:(-not $known) -Want $want) -RequiresAdmin ([bool]$tweak.RequiresAdmin) -FocusTweak ([string]$tweak.Id) -InPlace
        }
        catch {
            [void](Show-GuiMessage -Icon Error -Title (Get-WinForgeText "`"{0}`" não começou" "$($tweak.Name)") -Text (Get-WinForgeText "Tente de novo. Se continuar, feche e abra o TechInfoCare.`n`nDetalhe técnico: {0}" "$(ConvertTo-WinForgeReadableError -Text $_.Exception.Message)"))
        }
    })

    [System.Windows.Controls.Grid]::SetColumn($toggle, 2)
    [void]$grid.Children.Add($toggle)

    foreach ($part in 1, 2) {
        $line = New-Object System.Windows.Controls.RowDefinition
        $line.Height = [System.Windows.GridLength]::Auto
        [void]$grid.RowDefinitions.Add($line)
    }

    $grid.Add_SizeChanged({ Resize-GuiTweakRow -Grid $this })
    Set-GuiPanelContent -Panel $border -Content $grid

    # As partes que mudam depois que a chave muda na própria linha (Update-GuiTweakRow); a página refeita no meio de uma
    # mudança mostra a linha ainda mudando.
    $script:TweakRows[[string]$Tweak.Id] = @{ Kind = "tweak"; Row = $border; Caption = $caption; Toggle = $toggle; Tweak = $Tweak }
    if ($null -ne $script:InPlaceRun -and [string]$script:InPlaceRun.Id -eq [string]$Tweak.Id -and $script:Running) { [void](Set-GuiTweakRowBusy -Id ([string]$Tweak.Id)) }

    return $border
}

function Resize-GuiTweakRow {
    # O estado e a chave ao lado do nome do ajuste ou, com o texto do Windows grande numa janela estreita, na linha de baixo
    # dele: ao lado, o nome ficaria numa coluna em que uma palavra não cabe.
    param ([Parameter(Mandatory)]$Grid)

    try {
        $text = $Grid.Children[0]
        $status = $Grid.Children[1]
        $toggle = $Grid.Children[2]
        # O estado sem a margem de agora, que muda com o lado, e com a de quando ele fica ao lado (30): contada a de agora, a
        # linha trocava de lado sem parar em algumas larguras.
        $need = [Math]::Max(120.0, (Measure-GuiNaturalWidth -Element $status) - $status.Margin.Left - $status.Margin.Right + 30) + (Measure-GuiNaturalWidth -Element $toggle)
        $wide = Test-WinForgeHeroWide -Width $Grid.ActualWidth -ScoreWidth $need -MinText (130 * $script:TextScale)
        $line = $(if ($wide) { 0 } else { 1 })

        [System.Windows.Controls.Grid]::SetColumnSpan($text, $(if ($wide) { 1 } else { 3 }))
        [System.Windows.Controls.Grid]::SetRow($status, $line)
        [System.Windows.Controls.Grid]::SetRow($toggle, $line)
        [System.Windows.Controls.Grid]::SetColumn($status, $(if ($wide) { 1 } else { 0 }))
        $status.HorizontalAlignment = $(if ($wide) { "Right" } else { "Left" })
        $status.Margin = $(if ($wide) { New-Object System.Windows.Thickness (16, 0, 14, 0) } else { New-Object System.Windows.Thickness (0, 8, 14, 0) })
        $toggle.Margin = New-Object System.Windows.Thickness (0, $(if ($wide) { 0 } else { 8 }), 0, 0)
    }
    catch {
        Write-Verbose "Linha do ajuste: $($_.Exception.Message)"
    }
}

function Set-GuiTweakRowBusy {
    # A linha enquanto a ação dela roda na própria página: "Alterando…" no lugar do estado, e a chave desligada para outro
    # clique (a ação já está a caminho). Devolve se o foco do teclado estava nela, para ele voltar depois.
    param ([Parameter(Mandatory)][string]$Id)

    $parts = $script:TweakRows[$Id]
    if ($null -eq $parts) { return $false }

    $focused = $false
    try { $focused = [bool]$parts.Toggle.IsKeyboardFocusWithin } catch { $focused = $false }

    $parts.Caption.Text = (Get-WinForgeText 'Alterando…')
    $parts.Caption.Foreground = New-GuiBrush $script:Theme.Muted
    $parts.Toggle.IsEnabled = $false

    return $focused
}

function Update-GuiTweakRow {
    <#
    A linha de um ajuste depois que a chave mudou na própria página: o estado lido de novo do Windows, só desse ajuste, e o
    resumo do alto refeito com ele. O leitor de tela ouve como o recurso ficou. Sem a linha na tela (outra página aberta),
    nada a fazer: a página lê tudo quando abre. Refocus: o foco do teclado volta para a chave.
    #>
    param (
        [Parameter(Mandatory)][string]$Id,
        [bool]$Refocus = $false
    )

    $parts = $script:TweakRows[$Id]
    if ($null -eq $parts) { return }

    $tweak = $parts.Tweak
    $catalogTweak = Get-WinForgeTweakById -Id $Id
    if ($null -ne $catalogTweak) { $tweak.Status = [string](Get-WinForgeTweakEffectiveStatus -Tweak $catalogTweak) }

    $state = Get-WinForgeTweakSwitchState -Status ([string]$tweak.Status) -Inverted ([bool](Get-WinForgeTweakField -Entry $tweak -Name "Inverted" -Default $false))
    $colors = @{ Normal = $script:Theme.Text; Warn = $script:Theme.Warn; Muted = $script:Theme.Muted }

    $parts.Caption.Text = $state.Caption
    $parts.Caption.Foreground = New-GuiBrush $colors[[string]$state.Level]
    $parts.Toggle.IsChecked = $state.IsOn
    $parts.Toggle.IsEnabled = -not ([bool](Get-WinForgeTweakField -Entry $tweak -Name "OtherAccount" -Default $false) -or [bool](Get-WinForgeTweakField -Entry $tweak -Name "ByPolicy" -Default $false))

    Send-GuiTweakRowNews -Id $Id -Refocus $Refocus
    Set-GuiTweaksStatus
}

function Send-GuiTweakRowNews {
    <#
    Depois que uma linha mudou na própria página: o foco do teclado volta para ela (Refocus: a chave) e o leitor de tela
    ouve como o recurso ficou. Serve também para a linha nova, quando a página foi refeita pelo tema (TweakRefocus).
    #>
    param (
        [Parameter(Mandatory)][string]$Id,
        [bool]$Refocus = $false
    )

    $parts = $script:TweakRows[$Id]
    if ($null -eq $parts) { return }

    if ($Refocus -and $null -ne $parts.Toggle) { [void]$parts.Toggle.Focus() }

    # "Modo escuro: Ativado".
    $spoken = "$($parts.Tweak.Name): $($parts.Caption.Text)"

    try {
        Set-GuiAutomationName -Element $parts.Caption -Name $spoken
        [System.Windows.Automation.AutomationProperties]::SetLiveSetting($parts.Caption, [System.Windows.Automation.AutomationLiveSetting]::Polite)
    }
    catch {
        Write-Verbose "Leitor de tela: $($_.Exception.Message)"
    }

    Send-GuiAnnouncement -Element $parts.Caption
}

function Set-GuiTweaksStatus {
    # O resumo no alto da página de ajustes aberta (Get-WinForgeTweaksPageStatus), logo abaixo dos botões, feito da lista
    # lida (TweaksOverview). Refeito no lugar depois que uma chave muda; se a leitura falhar, a página segue sem ele.
    $navPage = Get-WinForgeNavPage -Id $script:CurrentPage
    if ($null -eq $navPage -or $navPage.Kind -ne "Tweaks") { return }

    $status = $null

    try {
        $status = New-GuiPageStatus -Page $navPage -Rows @(Get-WinForgeTweaksPageStatus -Page ([string]$navPage.Id) -Overview @($script:TweaksOverview))
    }
    catch {
        Write-Verbose "Resumo dos ajustes: $($_.Exception.Message)"
        $status = $null
    }

    $old = $null
    $index = 0
    $position = 0

    foreach ($child in @($contentPanel.Children)) {
        $position++
        if ([string]$child.Tag -eq "tweaks-status") { $old = $child }
        elseif ([string]$child.Tag -eq "tweaks-bar") { $index = $position }
    }

    if ($null -ne $old) {
        $index = $contentPanel.Children.IndexOf($old)
        $contentPanel.Children.Remove($old)
    }

    if ($null -ne $status) {
        $status.Tag = "tweaks-status"
        $contentPanel.Children.Insert($index, $status)
    }
}

function New-GuiTweaksSkeleton {
    # Enquanto a página lê o Windows: um cartão com linhas-esqueleto do tamanho das linhas de ajuste (como os cartões do
    # Início), no lugar de um texto. O leitor de tela ouve que a página está lendo.
    $holder = New-Object System.Windows.Controls.StackPanel
    $holder.Tag = "loading"
    Set-GuiAutomationName -Element $holder -Name (Get-WinForgeText 'Lendo o estado atual dos ajustes...')

    [void]$holder.Children.Add((New-GuiHomeSkeleton -Width 140 -Height 16 -Margin (New-Object System.Windows.Thickness (0, 18, 0, 10))))

    $rows = New-Object System.Windows.Controls.StackPanel

    foreach ($width in @(240, 200, 280)) {
        $row = New-Object System.Windows.Controls.DockPanel
        $row.Margin = New-Object System.Windows.Thickness (0, 13, 0, 13)

        $switch = New-GuiHomeSkeleton -Width 40 -Height 20
        $switch.VerticalAlignment = "Center"
        Set-GuiDock -Element $switch -Side "Right"
        [void]$row.Children.Add($switch)

        $text = New-Object System.Windows.Controls.StackPanel
        [void]$text.Children.Add((New-GuiHomeSkeleton -Width $width -Height 14))
        [void]$text.Children.Add((New-GuiHomeSkeleton -Width ($width + 140) -Height 10 -Margin (New-Object System.Windows.Thickness (0, 6, 0, 0))))
        [void]$row.Children.Add($text)

        [void]$rows.Children.Add($row)
    }

    $card = New-GuiPanelBorder -Padding (New-Object System.Windows.Thickness (18, 4, 18, 4)) -Content $rows
    $card.Margin = New-Object System.Windows.Thickness (0, 0, 12, 0)
    [void]$holder.Children.Add($card)

    return $holder
}

function New-GuiTweakGroup {
    # O cartão de uma categoria de ajustes, com o título acima. Devolve Category, Heading, Card e Rows (onde entram as
    # linhas).
    param ([Parameter(Mandatory)][string]$Category)

    # O mesmo título das seções das outras páginas (tamanho, cor e o nome "Seção: ..." para o leitor de tela).
    $heading = New-GuiGroupHeading -Text $Category
    $heading.Margin = New-Object System.Windows.Thickness (0, 18, 0, 10)

    $rows = New-Object System.Windows.Controls.StackPanel
    $card = New-GuiPanelBorder -Padding (New-Object System.Windows.Thickness (18, 4, 18, 4)) -Content $rows
    $card.Margin = New-Object System.Windows.Thickness (0, 0, 12, 0)

    return [PSCustomObject]@{ Category = $Category; Heading = $heading; Card = $card; Rows = $rows }
}

function Add-GuiTweakToGroup {
    # Põe a linha no grupo, com uma linha fina separando-a da anterior.
    param (
        [Parameter(Mandatory)]$Group,
        [Parameter(Mandatory)]$Row
    )

    if ($Group.Rows.Children.Count -gt 0) {
        $line = New-Object System.Windows.Controls.Border
        $line.Height = 1
        $line.Background = New-GuiBrush $script:Theme.Line
        [void]$Group.Rows.Children.Add($line)
    }

    [void]$Group.Rows.Children.Add($Row)
}

function New-GuiPageActionButton {
    <#
    Um botão do alto de uma página de ajustes, para um item da navegação: Primary no caminho recomendado. Pede
    Administrador: o escudo antes do nome, como nos botões do Windows; abre uma tela do Windows: o ícone de "abre fora".
    #>
    param (
        [Parameter(Mandatory)]$Item,
        [ValidateSet("Secondary", "Primary")][string]$Kind = "Secondary"
    )

    $needsAdmin = ([bool]$Item.RequiresAdmin -and -not $script:IsAdmin)
    $icon = $(if ($Item.Kind -eq "Shortcut") { "external" } elseif ($needsAdmin) { "admin" } elseif ($Kind -eq "Primary") { "sparkles" } else { "" })

    $button = New-GuiButton -Text $Item.Label -Kind $Kind -Icon $icon -Tag $Item
    $button.Margin = New-Object System.Windows.Thickness (0, 0, 8, 8)

    $about = $(if ([string](Get-WinForgeJsonValue -Object $Item -Name "Detail" -Default "")) { [string]$Item.Detail } else { [string]$Item.Description })
    $button.ToolTip = $(if ($needsAdmin) { (Get-WinForgeText "{0}`nPede Administrador ao executar." "$about") } else { $about })
    if ($needsAdmin) { Set-GuiAutomationName -Element $button -Name "$($Item.Label)$(Get-WinForgeText '. Pede Administrador ao executar')" }

    $button.Add_Click({
        param ($sender, $eventArgs)
        Invoke-GuiNavItem -Item $sender.Tag
    })

    return $button
}

function Show-GuiMoreMenu {
    <#
    O menu "Mais opções" de uma página de ajustes: uma lista que abre embaixo do botão, com as outras ações da página. As
    setas andam entre elas, Enter abre, Esc ou um clique fora fecha, e o foco volta ao botão. O menu entra no mesmo painel
    do botão (sem ocupar espaço): assim usa as cores e os estilos da janela. Enquanto o menu está aberto, o botão não
    recebe o mouse: o clique nele só fecha o menu (o clique fora fecha o Popup e chegaria ao botão, que o abriria de novo).
    #>
    param (
        [Parameter(Mandatory)]$Anchor,
        [Parameter(Mandatory)][object[]]$Items
    )

    $list = New-Object System.Windows.Controls.StackPanel
    [System.Windows.Input.KeyboardNavigation]::SetDirectionalNavigation($list, [System.Windows.Input.KeyboardNavigationMode]::Cycle)
    [System.Windows.Input.KeyboardNavigation]::SetTabNavigation($list, [System.Windows.Input.KeyboardNavigationMode]::Cycle)

    $frame = New-GuiPanelBorder -Padding (New-Object System.Windows.Thickness 4) -Content $list
    $frame.Margin = New-Object System.Windows.Thickness (10, 2, 10, 14)

    try {
        $shadow = New-Object System.Windows.Media.Effects.DropShadowEffect
        $shadow.BlurRadius = 18
        $shadow.ShadowDepth = 4
        $shadow.Direction = 270
        $shadow.Opacity = 0.18
        $shadow.Color = [System.Windows.Media.Colors]::Black
        $frame.Effect = $shadow
    }
    catch {
        Write-Verbose "Sombra do menu: $($_.Exception.Message)"
    }

    $popup = New-Object System.Windows.Controls.Primitives.Popup
    $popup.AllowsTransparency = $true
    $popup.StaysOpen = $false
    $popup.PlacementTarget = $Anchor
    $popup.Placement = [System.Windows.Controls.Primitives.PlacementMode]::Bottom
    $popup.HorizontalOffset = -10
    $popup.Child = $frame
    $popup.Tag = $Anchor

    foreach ($item in $Items) {
        $needsAdmin = ([bool]$item.RequiresAdmin -and -not $script:IsAdmin)
        $outside = ([string]$item.Kind -eq "Shortcut")

        $entry = New-Object System.Windows.Controls.Button
        $entry.Style = $window.FindResource("MenuItemButton")
        $entry.Foreground = New-GuiBrush $script:Theme.Text
        $entry.Tag = @{ Item = $item; Popup = $popup }

        $row = New-Object System.Windows.Controls.DockPanel

        if ($outside -or $needsAdmin) {
            $mark = New-GuiIcon -Name $(if ($outside) { "external" } else { "admin" }) -Size 16 -Color $script:Theme.Muted
            $mark.Margin = New-Object System.Windows.Thickness (16, 0, 0, 0)
            Set-GuiDock -Element $mark -Side "Right"
            [void]$row.Children.Add($mark)
        }

        $label = New-GuiText -Text ([string]$item.Label) -Size $script:Type.Body
        $label.TextWrapping = "NoWrap"
        $label.VerticalAlignment = "Center"
        [void]$row.Children.Add($label)

        $entry.Content = $row

        $about = $(if ([string](Get-WinForgeJsonValue -Object $item -Name "Detail" -Default "")) { [string]$item.Detail } else { [string]$item.Description })
        $note = $(if ($outside) { (Get-GuiOutsideNote -Item $item) } elseif ($needsAdmin) { (Get-WinForgeText 'Pede Administrador ao executar') } else { "" })
        $entry.ToolTip = (@($about, $note) | Where-Object { -not [string]::IsNullOrEmpty($_) }) -join "`n"
        Set-GuiAutomationName -Element $entry -Name "$($item.Label)$(if ($outside) { ". $(Get-GuiOutsideNote -Item $item)" } elseif ($needsAdmin) { (Get-WinForgeText '. Pede Administrador ao executar') })"

        $entry.Add_Click({
            param ($sender, $eventArgs)

            $sender.Tag.Popup.IsOpen = $false
            Invoke-GuiNavItem -Item $sender.Tag.Item
        })

        [void]$list.Children.Add($entry)
    }

    $frame.Add_PreviewKeyDown({
        param ($sender, $eventArgs)

        if ($eventArgs.Key -eq "Escape") {
            $eventArgs.Handled = $true
            $sender.Parent.IsOpen = $false
        }
    })

    $popup.Add_Opened({
        param ($sender, $eventArgs)

        try {
            $first = $sender.Child.Child.Child.Children[0]
            if ($null -ne $first) { [void][System.Windows.Input.Keyboard]::Focus($first) }
        }
        catch {
            Write-Verbose "Foco do menu: $($_.Exception.Message)"
        }
    })

    $popup.Add_Closed({
        param ($sender, $eventArgs)

        try {
            $anchor = $sender.Tag
            if ($null -ne $anchor) { $anchor.IsHitTestVisible = $true }
            $holder = $sender.Parent
            if ($null -ne $holder -and $holder.Children.Contains($sender)) { $holder.Children.Remove($sender) }
            if ($null -ne $anchor -and $anchor.IsVisible) { [void]$anchor.Focus() }
        }
        catch {
            Write-Verbose "Menu fechado: $($_.Exception.Message)"
        }
    })

    # No mesmo painel do botão: o menu fica na árvore da janela (cores e estilos) e não ocupa lugar na página.
    $holder = $Anchor.Parent
    if ($holder -is [System.Windows.Controls.Panel]) { [void]$holder.Children.Add($popup) }

    $popup.IsOpen = $true
    if ($popup.IsOpen) { $Anchor.IsHitTestVisible = $false }
}

function New-GuiTweakActionRow {
    <#
    Uma ação da página dentro do grupo de ajustes da categoria dela (ListCategory): a linha de lista, sem o ícone, com a
    medida das chaves do grupo (New-GuiTweakRow, 1 de contorno e 10 e 11 de espaço por dentro, numa faixa 10 mais larga que
    o texto): o nome e a frase começam onde os delas começam, o ícone de abrir fora termina onde a chave termina, e a linha
    tem a mesma altura, também com o texto do Windows maior. O fundo sob o mouse continua de uma borda à outra do grupo.
    #>
    param ([Parameter(Mandatory)]$Item)

    $row = New-GuiActionRow -Item $Item -NoIcon
    $row.Margin = New-Object System.Windows.Thickness (-14, 2, -14, 2)
    $row.Padding = New-Object System.Windows.Thickness (15, 12, 15, 12)
    $row.MinHeight = 62

    return $row
}

function Show-GuiTweaksPage {
    param (
        [Parameter(Mandatory)]$Page,
        [string]$FocusTweak = ""
    )

    # Cada visita à página define de novo o ajuste a destacar (vazio fora da busca).
    $script:FocusTweakId = $FocusTweak
    $pageTitle.Text = $Page.Title
    $pageSubtitle.Text = $Page.Summary
    $contentPanel.Children.Clear()

    $bar = New-Object System.Windows.Controls.WrapPanel
    $bar.Margin = New-Object System.Windows.Thickness (0, 0, 0, 10)
    $bar.Tag = "tweaks-bar"

    # As ações da página vêm da tabela de navegação. No alto, só o caminho recomendado (Accent) e "Mais opções" com as
    # outras; as que têm ListCategory viram linhas no grupo da categoria (Update-GuiTweaksList). Sem destaque, a primeira
    # vira o botão; uma ação sozinha no menu também fica como botão.
    $others = @()

    foreach ($item in $Page.Items) {
        if (-not [string]::IsNullOrEmpty([string](Get-WinForgeJsonValue -Object $item -Name "ListCategory" -Default ""))) { continue }

        if ($item.Accent -and $bar.Children.Count -eq 0) {
            [void]$bar.Children.Add((New-GuiPageActionButton -Item $item -Kind Primary))
        }
        else {
            $others += $item
        }
    }

    if ($bar.Children.Count -eq 0 -and $others.Count -gt 0) {
        [void]$bar.Children.Add((New-GuiPageActionButton -Item $others[0]))
        $others = @($others | Select-Object -Skip 1)
    }

    if ($others.Count -eq 1) {
        [void]$bar.Children.Add((New-GuiPageActionButton -Item $others[0]))
    }
    elseif ($others.Count -gt 1) {
        $more = New-GuiButton -Text (Get-WinForgeText 'Mais opções') -Icon "dots" -Tag @($others)
        $more.Margin = New-Object System.Windows.Thickness (0, 0, 8, 8)
        $more.ToolTip = (@($others | ForEach-Object { [string]$_.Label }) -join "`n")
        try { [System.Windows.Automation.AutomationProperties]::SetHelpText($more, (Join-WinForgeList -Items @($others | ForEach-Object { [string]$_.Label }))) } catch { Write-Verbose "Leitor de tela: $($_.Exception.Message)" }
        $more.Add_Click({
            param ($sender, $eventArgs)
            Show-GuiMoreMenu -Anchor $sender -Items @($sender.Tag)
        })
        [void]$bar.Children.Add($more)
    }

    $refresh = New-GuiButton -Text (Get-WinForgeText 'Atualizar estado') -Kind Ghost -Icon "refresh"
    $refresh.Margin = New-Object System.Windows.Thickness (0, 0, 0, 8)
    # O atalho, como no botão de ler de novo do Início: na dica e para o leitor de tela.
    $refresh.ToolTip = (Get-WinForgeText 'Ler os ajustes do Windows de novo (F5)')
    try { [System.Windows.Automation.AutomationProperties]::SetAcceleratorKey($refresh, "F5") } catch { Write-Verbose "Leitor de tela: $($_.Exception.Message)" }
    # Atualizar estado relê os ajustes sem perder o lugar (Request-GuiTweaksRefresh). A página é a aberta (Ajustes do
    # Windows ou Personalização).
    $refresh.Add_Click({ Request-GuiTweaksRefresh -Page $script:CurrentPage })
    $script:TweaksRefreshButton = $refresh
    [void]$bar.Children.Add($refresh)

    [void]$contentPanel.Children.Add($bar)

    # O que a chave faz fica na dica dela; o resumo do alto (os recomendados em uso e o que o TechInfoCare mudou) entra logo
    # abaixo dos botões depois da leitura.
    [void]$contentPanel.Children.Add((New-GuiTweaksSkeleton))

    Invoke-GuiDeferred -Action { Update-GuiTweaksList }
}

function Request-GuiTweaksRefresh {
    <#
    Atualizar estado (o botão ou o F5) numa página de ajustes: lê tudo de novo sem perder o lugar. A rolagem volta ao ponto
    de antes, e o foco do teclado, para onde estava (o próprio botão, ou a chave em que ele estava), quando a lista fica
    pronta (Update-GuiTweaksList).
    #>
    param ([Parameter(Mandatory)][string]$Page)

    $script:TweaksScrollBack = $pageScroll.VerticalOffset
    $script:TweaksRefreshFocus = ""

    try {
        if ($null -ne $script:TweaksRefreshButton -and $script:TweaksRefreshButton.IsKeyboardFocusWithin) {
            $script:TweaksRefreshFocus = "refresh"
        }
        else {
            foreach ($id in @($script:TweakRows.Keys)) {
                $toggle = $script:TweakRows[$id].Toggle
                if ($null -ne $toggle -and $toggle.IsKeyboardFocusWithin) { $script:TweaksRefreshFocus = [string]$id; break }
            }
        }
    }
    catch {
        Write-Verbose "Foco antes de atualizar: $($_.Exception.Message)"
    }

    Show-GuiPage -Id $Page
}

function Restore-GuiTweaksRefreshFocus {
    # Depois de Atualizar estado, o foco do teclado volta ao botão ou à chave nova do mesmo ajuste (TweaksRefreshFocus).
    $target = [string]$script:TweaksRefreshFocus
    $script:TweaksRefreshFocus = ""

    if (-not $target) { return }

    try {
        if ($target -eq "refresh") {
            if ($null -ne $script:TweaksRefreshButton) { [void]$script:TweaksRefreshButton.Focus() }
        }
        elseif ($script:TweakRows.ContainsKey($target) -and $script:TweakRows[$target].Toggle.IsEnabled) {
            [void]$script:TweakRows[$target].Toggle.Focus()
        }
    }
    catch {
        Write-Verbose "Foco depois de atualizar: $($_.Exception.Message)"
    }
}

function Set-GuiTweakFocus {
    <#
    Destaca a linha do ajuste que a pessoa achou na busca (ou cuja chave abriu a tela de execução, na volta dela), a traz
    para a vista e põe nela o foco do teclado: na chave, como na volta de uma chave que mudou na própria linha.
    #>
    param ($Row)

    if ($null -eq $Row) { return }

    Set-GuiPanelOutline -Panel $Row -Color $script:Theme.Accent
    $Row.Background = New-GuiBrush $script:Theme.AccentCard
    $script:FocusRow = $Row

    Invoke-GuiDeferred -Action {
        try { if ($null -ne $script:FocusRow) { $script:FocusRow.BringIntoView() } } catch { Write-Verbose "Linha do ajuste na vista: $($_.Exception.Message)" }

        try {
            $parts = $(if ($null -ne $script:FocusRow) { $script:TweakRows[[string]$script:FocusRow.Tag] } else { $null })
            if ($null -ne $parts -and $null -ne $parts.Toggle -and $parts.Toggle.IsEnabled) { [void]$parts.Toggle.Focus() }
        }
        catch {
            Write-Verbose "Foco na chave: $($_.Exception.Message)"
        }

        $script:FocusRow = $null
    }
}

function Update-GuiTweaksList {
    # A lista da página de ajustes aberta (Ajustes do Windows ou Personalização). Saiu dela antes de a lista ficar pronta:
    # a rolagem pedida pelo Atualizar estado não vale mais.
    $navPage = Get-WinForgeNavPage -Id $script:CurrentPage

    if ($null -eq $navPage -or $navPage.Kind -ne "Tweaks") {
        $script:TweaksScrollBack = $null
        $script:TweaksRefreshFocus = ""
        return
    }

    # Tira o esqueleto do carregamento e desenha a lista agrupada por categoria.
    foreach ($child in @($contentPanel.Children)) {
        if ([string]$child.Tag -eq "loading") {
            $contentPanel.Children.Remove($child)
        }
    }

    $script:TweakRows = @{}

    try {
        $overview = @(Get-WinForgeTweakOverview -Page $navPage.Id)
        $script:TweaksOverview = $overview
        $group = $null
        $rows = @{}

        # O resumo do alto: os recomendados em uso e quantos ajustes da página o TechInfoCare mudou. As chaves mostram o estado
        # do Windows, e não o que o TechInfoCare fez.
        Set-GuiTweaksStatus

        $groups = @{}

        # Os ajustes de energia e desempenho ficam recolhidos em "Avançados": mudam o comportamento do PC.
        foreach ($tweak in @($overview | Where-Object { -not $_.Advanced })) {
            if ($null -eq $group -or $tweak.Category -ne $group.Category) {
                $group = New-GuiTweakGroup -Category $tweak.Category
                $groups[[string]$tweak.Category] = $group
                [void]$contentPanel.Children.Add($group.Heading)
                [void]$contentPanel.Children.Add($group.Card)
            }

            $rows[[string]$tweak.Id] = New-GuiTweakRow -Tweak $tweak
            Add-GuiTweakToGroup -Group $group -Row $rows[[string]$tweak.Id]
        }

        # As ações e os atalhos da página que pertencem a uma categoria (as teclas do teclado, a cor de destaque) entram no
        # fim do grupo dela, como uma linha com a seta; sem o grupo na tela (nenhum ajuste dele neste Windows), num grupo
        # só delas.
        foreach ($item in @($navPage.Items | Where-Object { -not [string]::IsNullOrEmpty([string](Get-WinForgeJsonValue -Object $_ -Name "ListCategory" -Default "")) })) {
            $category = [string]$item.ListCategory

            if (-not $groups.ContainsKey($category)) {
                $groups[$category] = New-GuiTweakGroup -Category $category
                [void]$contentPanel.Children.Add($groups[$category].Heading)
                [void]$contentPanel.Children.Add($groups[$category].Card)
            }

            # Como as chaves, a linha mostra o estado de agora embaixo do nome ("Agora: Alt + Shift e Ctrl + Shift"), no
            # lugar da frase curta; a frase inteira continua na dica. A cópia não muda o item da tabela de navegação.
            $shown = $item
            $state = ""
            try { $state = [string](Get-WinForgeTweakActionState -Id ([string]$item.Id)) } catch { Write-Verbose "Estado da linha: $($_.Exception.Message)" }

            if (-not [string]::IsNullOrEmpty($state)) {
                $shown = $item.PSObject.Copy()
                $shown.Description = $state
            }

            Add-GuiTweakToGroup -Group $groups[$category] -Row (New-GuiTweakActionRow -Item $shown)
        }

        $advancedTweaks = @($overview | Where-Object { $_.Advanced })

        if ($advancedTweaks.Count -gt 0) {
            $advancedPanel = New-Object System.Windows.Controls.StackPanel
            $advancedPanel.Visibility = $(if ($script:TweaksAdvancedOpen) { "Visible" } else { "Collapsed" })

            $note = New-GuiText -Text (Get-WinForgeText 'Mudam energia e desempenho do PC; em notebook podem gastar bateria. Cada um pode ser desfeito.') -Size $script:Type.Caption -Color $script:Theme.Muted
            $note.Margin = New-Object System.Windows.Thickness (4, 4, 0, 0)
            [void]$advancedPanel.Children.Add($note)

            $group = $null

            foreach ($tweak in $advancedTweaks) {
                if ($null -eq $group -or $tweak.Category -ne $group.Category) {
                    $group = New-GuiTweakGroup -Category $tweak.Category
                    [void]$advancedPanel.Children.Add($group.Heading)
                    [void]$advancedPanel.Children.Add($group.Card)
                }

                $rows[[string]$tweak.Id] = New-GuiTweakRow -Tweak $tweak
                Add-GuiTweakToGroup -Group $group -Row $rows[[string]$tweak.Id]
            }

            $toggle = New-GuiButton -Text $(if ($script:TweaksAdvancedOpen) { (Get-WinForgeText 'Ocultar ajustes avançados') } else { (Get-WinForgeText 'Mostrar ajustes avançados ({0})' "$($advancedTweaks.Count)") }) `
                -Tag @{ Panel = $advancedPanel; Count = $advancedTweaks.Count }
            $toggle.Margin = New-Object System.Windows.Thickness (0, 18, 0, 4)
            $toggle.HorizontalAlignment = "Left"
            $toggle.Add_Click({
                param ($sender, $eventArgs)

                $panel = $sender.Tag.Panel
                $script:TweaksAdvancedOpen = ($panel.Visibility -ne "Visible")
                $panel.Visibility = $(if ($script:TweaksAdvancedOpen) { "Visible" } else { "Collapsed" })
                $sender.Content = $(if ($script:TweaksAdvancedOpen) { (Get-WinForgeText 'Ocultar ajustes avançados') } else { (Get-WinForgeText 'Mostrar ajustes avançados ({0})' "$($sender.Tag.Count)") })
            })

            [void]$contentPanel.Children.Add($toggle)
            [void]$contentPanel.Children.Add($advancedPanel)
        }

        # Vindo da busca: destaca o ajuste achado.
        if (-not [string]::IsNullOrEmpty($script:FocusTweakId) -and $rows.ContainsKey($script:FocusTweakId)) {
            Set-GuiTweakFocus -Row $rows[$script:FocusTweakId]
        }
    }
    catch {
        $failure = New-GuiText -Text (Get-WinForgeText 'Não foi possível ler o estado dos ajustes. Use Atualizar estado, logo acima, para tentar de novo.') -Color $script:Theme.Bad
        $failure.ToolTip = (Get-WinForgeText 'Detalhe técnico: {0}' "$($_.Exception.Message)")
        [void]$contentPanel.Children.Add($failure)
    }
    finally {
        $script:FocusTweakId = ""

        # A linha que mudou quando a página foi refeita pelo tema: o foco e o aviso vão para a linha nova.
        $pending = $script:TweakRefocus
        $script:TweakRefocus = $null

        if ($null -ne $pending -and [string]$pending.Page -eq [string]$script:CurrentPage) {
            try { Send-GuiTweakRowNews -Id ([string]$pending.Id) -Refocus ([bool]$pending.Refocus) } catch { Write-Verbose "Linha do ajuste: $($_.Exception.Message)" }
        }

        if ($null -ne $script:TweaksScrollBack) {
            try {
                $pageScroll.UpdateLayout()
                $pageScroll.ScrollToVerticalOffset([double]$script:TweaksScrollBack)
            }
            catch {
                Write-Verbose "Rolagem dos ajustes: $($_.Exception.Message)"
            }

            $script:TweaksScrollBack = $null
        }

        Restore-GuiTweaksRefreshFocus
    }
}
