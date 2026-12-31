# SPDX-License-Identifier: GPL-3.0-only
# Copyright (C) 2026 Guilherme Henn

# As páginas: abrir uma (Show-GuiPage), as linhas e os cartões dos itens, a faixa de resumo do alto e as escolhas de
# Aparência e Idioma. O Início e as páginas de ajustes têm arquivos próprios.
#
# Uma parte do TechInfoCare.Gui.ps1, que a carrega: usa as variáveis dele (os elementos da janela e o estado).

function Invoke-GuiDeferred {
    # Roda um bloco logo depois de a página aparecer, para a tela não esperar leituras lentas do sistema.
    param ([Parameter(Mandatory)][scriptblock]$Action)

    $script:DeferredAction = $Action
    $script:DeferredTimer.Stop()
    $script:DeferredTimer.Start()
}

function Invoke-GuiNavItem {
    # Clique em um item da tabela de navegação: abre a janela do Windows (atalho) ou roda a ação aqui dentro.
    param ([Parameter(Mandatory)]$Item)

    if ($Item.Kind -eq "Shortcut") {
        Open-GuiShortcut -Name $Item.Shortcut -Title $Item.Label
        return
    }

    if ($Item.Kind -eq "Page") {
        # Resultado de busca que leva a uma página (ou a um ajuste do Windows): a página destaca o ajuste e, se ele está
        # no grupo recolhido, abre o grupo.
        $focus = Get-WinForgeSearchFocus -Item $Item

        if ($focus.Advanced) { $script:TweaksAdvancedOpen = $true }

        # A Aparência ou o Idioma achados na busca: o foco do teclado vai para a opção marcada do cartão, como depois de
        # trocar o tema.
        $script:AppearanceRefocus = ($focus.Section -eq "appearance")
        $script:LanguageRefocus = ($focus.Section -eq "language")

        try {
            Show-GuiPage -Id ([string]$Item.Command) -FocusTweak $focus.TweakId
        }
        finally {
            $script:AppearanceRefocus = $false
            $script:LanguageRefocus = $false
        }

        if ($null -ne $script:AppearanceFocusTarget) {
            [void]$script:AppearanceFocusTarget.Focus()
            $script:AppearanceFocusTarget = $null
        }

        if ($null -ne $script:LanguageFocusTarget) {
            [void]$script:LanguageFocusTarget.Focus()
            $script:LanguageFocusTarget = $null
        }

        return
    }

    try {
        Start-GuiAction -Label $Item.Label -Command (Get-GuiNavCommand -Item $Item) -RequiresAdmin ([bool]$Item.RequiresAdmin) -NavId ([string]$Item.Id)
    }
    catch {
        # O mesmo texto de quando a ação não começa dentro de Start-GuiAction: o que fazer, e o motivo como detalhe técnico.
        [void](Show-GuiMessage -Icon Error -Title (Get-WinForgeText "`"{0}`" não começou" "$($Item.Label)") -Text (Get-WinForgeText "Tente de novo. Se continuar, feche e abra o TechInfoCare.`n`nDetalhe técnico: {0}" "$(ConvertTo-WinForgeReadableError -Text $_.Exception.Message)"))
    }
}

function New-GuiActionRow {
    <#
    Uma linha de lista (estilo RowButton): o ícone do assunto, o nome, uma linha do que faz e, no fim, o escudo (pede
    Administrador, como nos botões do Windows) e a seta, ou o ícone de "abre fora" num atalho do Windows. A frase inteira
    do item (Detail, quando a da linha é a curta) aparece ao passar o mouse e o leitor de tela a ouve. Context: de onde
    vem o item (a página, nos resultados da busca, ou "Página > Categoria"); EnterHint: a tecla Enter no fim (o primeiro
    resultado, que o Enter da caixa abre).
    #>
    param (
        [Parameter(Mandatory)]$Item,
        [string]$Context = "",
        [switch]$EnterHint,

        # Sem o ícone do assunto: a linha dentro de um grupo de ajustes começa o texto onde as chaves começam.
        [switch]$NoIcon
    )

    $needsAdmin = ([bool]$Item.RequiresAdmin -and -not $script:IsAdmin)
    $outside = ([string]$Item.Kind -eq "Shortcut")
    $about = [string]$Item.Description
    $detail = [string](Get-WinForgeJsonValue -Object $Item -Name "Detail" -Default "")

    $button = New-Object System.Windows.Controls.Button
    $button.Style = $window.FindResource("RowButton")
    $button.Tag = $Item

    $row = New-Object System.Windows.Controls.DockPanel
    $row.LastChildFill = $true

    if (-not $NoIcon) {
        $icon = New-GuiIcon -Name (Get-WinForgeIconName -Id ([string]$Item.Id)) -Size 20 -Color $script:Theme.Text
        $icon.Margin = New-Object System.Windows.Thickness (0, 0, 16, 0)
        Set-GuiDock -Element $icon -Side "Left"
        [void]$row.Children.Add($icon)
    }

    $end = New-Object System.Windows.Controls.StackPanel
    $end.Orientation = "Horizontal"
    $end.VerticalAlignment = "Center"
    $end.Margin = New-Object System.Windows.Thickness (16, 0, 0, 0)

    if ($EnterHint) {
        $key = New-GuiKeyChip -Text (Get-WinForgeText 'Enter')
        $key.VerticalAlignment = "Center"
        $key.Margin = New-Object System.Windows.Thickness (0, 0, 12, 0)
        [void]$end.Children.Add($key)
    }

    if ($needsAdmin) {
        $shield = New-GuiIcon -Name "admin" -Size 16 -Color $script:Theme.Muted
        $shield.Margin = New-Object System.Windows.Thickness (0, 0, 12, 0)
        [void]$end.Children.Add($shield)
    }

    [void]$end.Children.Add((New-GuiIcon -Name $(if ($outside) { "external" } else { "chevron-right" }) -Size 16 -Color $script:Theme.Muted))
    Set-GuiDock -Element $end -Side "Right"
    [void]$row.Children.Add($end)

    $texts = New-Object System.Windows.Controls.StackPanel
    $texts.VerticalAlignment = "Center"

    $lines = @()
    if (-not [string]::IsNullOrEmpty($Context)) { $lines += New-GuiText -Text $Context -Size $script:Type.Caption -Color $script:Theme.Muted }
    $lines += New-GuiText -Text ([string]$Item.Label) -Size $script:Type.Body -Bold $true

    if (-not [string]::IsNullOrEmpty($about)) {
        $aboutLine = New-GuiText -Text $about -Size $script:Type.Caption -Color $script:Theme.Muted
        # Dentro de um grupo de ajustes, a frase fica à mesma distância do nome que a das chaves (New-GuiTweakRow).
        if ($NoIcon) { $aboutLine.Margin = New-Object System.Windows.Thickness (0, 2, 0, 0) }
        $lines += $aboutLine
    }

    # No tamanho normal, cada texto cabe numa linha; com o texto do Windows grande, ele passa para a linha de baixo, inteiro.
    foreach ($line in $lines) { [void]$texts.Children.Add($line) }

    [void]$row.Children.Add($texts)
    $button.Content = $row

    # A dica e o leitor de tela dizem o que a linha mostra em símbolo (o escudo, o "abre fora").
    $note = $(if ($outside) { (Get-GuiOutsideNote -Item $Item) } elseif ($needsAdmin) { (Get-WinForgeText 'Pede Administrador ao executar') } else { "" })
    $tip = @(@($(if ($detail) { $detail } else { $about }), $note) | Where-Object { -not [string]::IsNullOrEmpty($_) })
    if ($tip.Count -gt 0) { $button.ToolTip = ($tip -join "`n") }

    # O ">" do caminho é para os olhos: o leitor de tela o leria ("maior"). Falado, o caminho vai com vírgulas.
    $spoken = $(if ($Context) { "$($Item.Label), $($Context.Replace(' > ', ', ')). $about" } else { "$($Item.Label). $about" })
    if ($outside) { $spoken += ". $(Get-GuiOutsideNote -Item $Item)" }
    elseif ($needsAdmin) { $spoken += (Get-WinForgeText '. Pede Administrador ao executar') }
    Set-GuiAutomationName -Element $button -Name $spoken

    if ($detail) {
        try { [System.Windows.Automation.AutomationProperties]::SetHelpText($button, $detail) } catch { Write-Verbose "Leitor de tela: $($_.Exception.Message)" }
    }

    if ($EnterHint) {
        [System.Windows.Automation.AutomationProperties]::SetHelpText($button, (Get-WinForgeText 'Primeiro resultado: o Enter na caixa de busca abre este'))
    }

    $button.Add_Click({
        param ($sender, $eventArgs)
        Invoke-GuiNavItem -Item $sender.Tag
    })

    return $button
}

function New-GuiRowGroup {
    <#
    Um grupo de linhas (New-GuiActionRow) com contorno e cantos de 8, como nas Configurações do Windows; um traço fino
    separa uma linha da outra (Add-GuiRowToGroup). O conteúdo é recortado nos cantos: o fundo de uma linha sob o mouse não
    passa da curva. Devolve Element (o que entra na página) e Rows (onde entram as linhas).
    #>
    $rows = New-Object System.Windows.Controls.StackPanel
    $border = New-GuiPanelBorder -Padding (New-Object System.Windows.Thickness 0) -Content $rows
    $border.Margin = New-Object System.Windows.Thickness (0, 0, 12, 0)

    $rows.Add_SizeChanged({
        param ($sender, $eventArgs)

        try {
            $sender.Clip = New-Object System.Windows.Media.RectangleGeometry ((New-Object System.Windows.Rect (0, 0, $sender.ActualWidth, $sender.ActualHeight)), 7, 7)
        }
        catch {
            Write-Verbose "Recorte do grupo: $($_.Exception.Message)"
        }
    })

    return [PSCustomObject]@{ Element = $border; Rows = $rows }
}

function Add-GuiRowToGroup {
    # Põe a linha no grupo, com um traço fino separando-a da anterior.
    param (
        [Parameter(Mandatory)]$Group,
        [Parameter(Mandatory)]$Row
    )

    if ($Group.Rows.Children.Count -gt 0) {
        $line = New-Object System.Windows.Controls.Border
        $line.Height = 1
        $line.Background = New-GuiBrush $script:Theme.Line
        $line.IsHitTestVisible = $false
        [void]$Group.Rows.Children.Add($line)
    }

    [void]$Group.Rows.Children.Add($Row)
}

function New-GuiPageStatus {
    <#
    O resumo no alto de uma página (Manutenção, Limpeza, Desempenho, Rede, Atualizações, Programas e Sobre o TechInfoCare):
    uma linha por informação, com o rótulo à esquerda. Vem de leituras rápidas (arquivos pequenos do TechInfoCare, o espaço do
    disco, a memória, o que o Windows diz da conexão, o Registro, se o winget existe), então não atrasa a página; se a
    leitura falhar, ou não houver o que dizer, a página aparece sem ele. As páginas de ajustes passam as linhas já lidas
    (Rows, de Get-WinForgeTweaksPageStatus), feitas da lista que acabaram de ler. Uma linha com destino (Opens, um item da
    navegação) é um botão com a seta, como as linhas das listas: a da Manutenção abre o Histórico de manutenções; as da
    Limpeza, do Desempenho, da Rede, das Atualizações e dos Programas, quando pedem atenção, o que resolve (a Limpeza
    personalizada, Programas pesando agora, Tempo ligado e energia, Testar a conexão, Suporte do Windows, o Windows
    Update das Configurações, Instalar atualizações do Windows, Reparar o Instalador de Aplicativo).
    #>
    param (
        [Parameter(Mandatory)]$Page,
        [object[]]$Rows = $null
    )

    if ($PSBoundParameters.ContainsKey("Rows")) {
        $rows = @($Rows | Where-Object { $null -ne $_ })
    }
    else {
        $reader = switch ([string]$Page.Id) {
            "maintenance" { "Get-WinForgeMaintenancePageStatus" }
            "cleanup"     { "Get-WinForgeCleanupPageStatus" }
            "performance" { "Get-WinForgePerformancePageStatus" }
            "network"     { "Get-WinForgeNetworkPageStatus" }
            "updates"     { "Get-WinForgeUpdatesPageStatus" }
            "software"    { "Get-WinForgeSoftwarePageStatus" }
            "app"         { "Get-WinForgeAboutPageStatus" }
            default       { $null }
        }

        if ($null -eq $reader) { return $null }

        try {
            $rows = @(& $reader)
        }
        catch {
            return $null
        }
    }

    if ($rows.Count -eq 0) { return $null }

    $colors = @{ Normal = $script:Theme.Text; Warn = $script:Theme.Warn; Muted = $script:Theme.Muted }
    $lines = @()

    foreach ($row in $rows) {
        $line = New-Object System.Windows.Controls.DockPanel

        $label = New-GuiText -Text ([string]$row.Label) -Size $script:Type.Body -Color $script:Theme.Muted
        Set-GuiDock -Element $label -Side "Left"
        [void]$line.Children.Add($label)

        $item = $null
        $opens = [string](Get-WinForgeJsonValue -Object $row -Name "Opens" -Default "")
        if ($opens) { $item = Get-WinForgeNavItem -Id $opens }

        if ($null -ne $item) {
            $chevron = New-GuiIcon -Name "chevron-right" -Size 16 -Color $script:Theme.Muted
            $chevron.Margin = New-Object System.Windows.Thickness (16, 0, 0, 0)
            $chevron.VerticalAlignment = "Center"
            Set-GuiDock -Element $chevron -Side "Right"
            [void]$line.Children.Add($chevron)
        }

        $level = [string]$row.Level
        $text = New-GuiText -Text ([string]$row.Text) -Size $script:Type.Body -Color $(if ($colors.ContainsKey($level)) { $colors[$level] } else { $script:Theme.Text })
        [void]$line.Children.Add($text)

        $lines += [PSCustomObject]@{ Line = $line; Label = $label; Item = $item; Spoken = "$([string]$row.Label): $([string]$row.Text)" }
    }

    # Os rótulos de todas as linhas com a mesma largura: 160, ou, quando um rótulo não cabe nisso (o texto do Windows em
    # 150% ou 225%), a dele, com 16 de espaço até a frase. Com 160 fixos, o rótulo quebraria em duas linhas e, em 225%, uma
    # palavra longa seria cortada no meio. Medido antes de ganhar a largura, que limitaria a medida.
    $labelWidth = 160.0

    foreach ($entry in $lines) {
        $natural = Measure-GuiNaturalWidth -Element $entry.Label
        if ($natural -gt 160) { $labelWidth = [Math]::Max($labelWidth, [Math]::Ceiling($natural + 16)) }
    }

    foreach ($entry in $lines) {
        $entry.Label.Width = $labelWidth
        $entry.Label.HorizontalAlignment = "Left"

        # Numa faixa estreita para um rótulo largo (a janela pequena com o texto em 225%), o rótulo vai para cima da frase,
        # em vez de deixá-la numa coluna estreita (Update-GuiPageStatusLine). No bloco ligado ao evento, $this é a linha que
        # mudou de tamanho (o PowerShell passa assim quem disparou o evento).
        $entry.Line.Tag = $labelWidth
        $entry.Line.Add_SizeChanged({ Update-GuiPageStatusLine -Line $this })
    }

    if (@($lines | Where-Object { $null -ne $_.Item }).Count -eq 0) {
        $border = New-GuiPanelBorder
        $border.Margin = New-Object System.Windows.Thickness (0, 0, 12, 16)
        $stack = New-Object System.Windows.Controls.StackPanel

        foreach ($entry in $lines) {
            $entry.Line.Margin = New-Object System.Windows.Thickness (0, 3, 0, 3)
            [void]$stack.Children.Add($entry.Line)
        }

        Set-GuiPanelContent -Panel $border -Content $stack

        return $border
    }

    # Com destino, cada linha ocupa a faixa de ponta a ponta (o fundo sob o mouse vai até a borda): o recuo da moldura
    # passa para dentro de cada linha, e a altura fica a da faixa sem destino.
    $group = New-GuiRowGroup
    $group.Element.Margin = New-Object System.Windows.Thickness (0, 0, 12, 16)

    foreach ($entry in $lines) {
        if ($null -eq $entry.Item) {
            $plain = New-Object System.Windows.Controls.Border
            $plain.Padding = New-Object System.Windows.Thickness (18, 17, 18, 17)
            $plain.Child = $entry.Line
            Add-GuiRowToGroup -Group $group -Row $plain
            continue
        }

        $button = New-Object System.Windows.Controls.Button
        $button.Style = $window.FindResource("RowButton")
        $button.MinHeight = 0
        $button.Padding = New-Object System.Windows.Thickness (18, 17, 18, 17)
        $button.Tag = $entry.Item
        $button.Content = $entry.Line
        Set-GuiAutomationName -Element $button -Name "$($entry.Spoken)$(Get-WinForgeText '. Abre: {0}' "$($entry.Item.Label)")"
        $button.Add_Click({
            param ($sender, $eventArgs)
            Invoke-GuiNavItem -Item $sender.Tag
        })
        Add-GuiRowToGroup -Group $group -Row $button
    }

    return $group.Element
}

function Update-GuiPageStatusLine {
    # Uma linha da faixa do alto (New-GuiPageStatus): o rótulo à esquerda quando a frase fica com pelo menos a largura
    # dele (Tag); senão, o rótulo em cima da frase.
    param ([Parameter(Mandatory)]$Line)

    $width = [double]$Line.Tag
    $stacked = ($Line.ActualWidth -gt 0 -and ($Line.ActualWidth - $width) -lt $width)
    Set-GuiDock -Element $Line.Children[0] -Side $(if ($stacked) { "Top" } else { "Left" })
}

function Set-GuiChoiceGroupKeyboard {
    <#
    O teclado de um grupo de escolhas na própria página (Aparência e Idioma), como um grupo de opções do Windows: o Tab
    entra no grupo na escolha marcada (sem nenhuma, na primeira) e sai dele de uma vez; as setas andam pelas escolhas, sem
    dar a volta do fim para o começo; Espaço ou Enter escolhe a que tem o foco.
    #>
    param (
        [Parameter(Mandatory)]$Panel,
        $Selected = $null
    )

    try {
        [System.Windows.Input.KeyboardNavigation]::SetTabNavigation($Panel, [System.Windows.Input.KeyboardNavigationMode]::Once)
        [System.Windows.Input.KeyboardNavigation]::SetDirectionalNavigation($Panel, [System.Windows.Input.KeyboardNavigationMode]::Contained)

        # O Tab entra na de menor TabIndex.
        if ($null -ne $Selected) { [System.Windows.Input.KeyboardNavigation]::SetTabIndex($Selected, 0) }
    }
    catch {
        Write-Verbose "Teclado: $($_.Exception.Message)"
    }
}

function New-GuiChoiceCard {
    <#
    Um cartão de escolha de Sobre o TechInfoCare (Aparência, Idioma): o nome e a frase à esquerda e o grupo de escolhas
    (Buttons, já prontos, cada um com o clique e o nome para o leitor de tela) à direita, com o teclado de um grupo de
    opções do Windows (Set-GuiChoiceGroupKeyboard, entrando em Selected). Numa largura em que a frase ficaria espremida (a
    janela estreita, o texto do Windows em 150% ou 225%), o grupo desce para baixo dela e, se nem assim couber numa linha,
    quebra em duas (Update-GuiSideLayout).
    #>
    param (
        [Parameter(Mandatory)][string]$Tag,
        [Parameter(Mandatory)][string]$Title,
        [Parameter(Mandatory)][string]$Hint,
        [Parameter(Mandatory)][object[]]$Buttons,
        $Selected = $null
    )

    $border = New-GuiPanelBorder
    $border.Margin = New-Object System.Windows.Thickness (0, 0, 12, 16)
    $border.Tag = $Tag

    $row = New-Object System.Windows.Controls.DockPanel

    $segment = New-Object System.Windows.Controls.Border
    $segment.Background = New-GuiBrush $script:Theme.Inset
    $segment.CornerRadius = New-Object System.Windows.CornerRadius 4
    $segment.Padding = New-Object System.Windows.Thickness 2
    $segment.VerticalAlignment = "Center"
    $segment.Margin = New-Object System.Windows.Thickness (16, 0, 0, 0)
    Set-GuiDock -Element $segment -Side "Right"

    # Numa linha só enquanto couber; numa faixa mais estreita que o grupo inteiro, a escolha que não cabe vai para baixo.
    $choices = New-Object System.Windows.Controls.WrapPanel
    Set-GuiAutomationName -Element $choices -Name $Title
    foreach ($button in $Buttons) { [void]$choices.Children.Add($button) }

    Set-GuiChoiceGroupKeyboard -Panel $choices -Selected $Selected
    $segment.Child = $choices
    [void]$row.Children.Add($segment)

    $text = New-Object System.Windows.Controls.StackPanel
    $text.VerticalAlignment = "Center"
    [void]$text.Children.Add((New-GuiText -Text $Title -Size $script:Type.Body -Bold $true))

    $note = New-GuiText -Text $Hint -Size $script:Type.Caption -Color $script:Theme.Muted
    $note.Margin = New-Object System.Windows.Thickness (0, 2, 0, 0)
    [void]$text.Children.Add($note)
    [void]$row.Children.Add($text)

    # No bloco ligado ao evento, $this é o cartão que mudou de tamanho (o PowerShell passa assim quem disparou o evento),
    # como nas linhas do resumo do alto. Uma mudança só de altura dá o mesmo arranjo.
    $row.Add_SizeChanged({ Update-GuiSideLayout -Row $this -Side $this.Children[0] })

    Set-GuiPanelContent -Panel $border -Content $row

    return $border
}

function Update-GuiSideLayout {
    <#
    O que fica à direita da frase num cartão (Side: as escolhas de Sobre o TechInfoCare, o botão do destaque de uma página),
    quando a frase fica com pelo menos MinText de largura (já no tamanho do texto do Windows) ao lado dele, a mesma regra do
    cartão da nota do Início (Test-WinForgeHeroWide); senão, embaixo da frase, encostado à esquerda: numa janela estreita, ou
    com o texto grande, a frase ficaria numa coluna de uma ou duas palavras por linha. A palavra mais comprida também tem de
    caber inteira ao lado dele. Taken: o que o ícone à esquerda ocupa no tamanho normal do texto; Top: quanto ele desce ao
    lado da frase, para ficar na altura da primeira linha (os botões da tela de execução); Gap: o espaço entre os dois.
    #>
    param (
        [Parameter(Mandatory)]$Row,
        [Parameter(Mandatory)]$Side,
        [double]$MinText = 240,
        [double]$Taken = 0,
        [double]$Top = 0,
        [double]$Gap = 16
    )

    try {
        $Taken = $Taken * $script:IconFactor

        # A largura que ele pede numa linha só, com o espaço até a frase (a margem de agora muda com o lado).
        $need = (Measure-GuiNaturalWidth -Element $Side) - $Side.Margin.Left - $Side.Margin.Right + $Gap
        $least = [Math]::Max($MinText * $script:TextScale, (Get-GuiWordWidth -Element $Row -Except $Side -Room ($Row.ActualWidth - $Taken - $need)))
        $wide = Test-WinForgeHeroWide -Width ($Row.ActualWidth - $Taken) -ScoreWidth $need -MinText $least

        Set-GuiDock -Element $Side -Side $(if ($wide) { "Right" } else { "Bottom" })
        $Side.HorizontalAlignment = $(if ($wide) { "Stretch" } else { "Left" })
        $Side.Margin = $(if ($wide) { New-Object System.Windows.Thickness ($Gap, $Top, 0, 0) } else { New-Object System.Windows.Thickness (0, 12, 0, 0) })
    }
    catch {
        Write-Verbose "O lado do cartão: $($_.Exception.Message)"
    }
}

function New-GuiAppearanceCard {
    # Sobre o TechInfoCare > Aparência: como o Windows (o padrão), clara ou escura. Vale na hora, sem reabrir a janela.
    $buttons = @()
    $chosen = $null

    foreach ($option in @(
            @{ Value = "System"; Text = (Get-WinForgeText 'Automático') },
            @{ Value = "Light"; Text = (Get-WinForgeText 'Claro') },
            @{ Value = "Dark"; Text = (Get-WinForgeText 'Escuro') }
        )) {
        $selected = ($script:ThemePreference -eq $option.Value)
        $button = New-Object System.Windows.Controls.Button
        $button.Style = $window.FindResource($(if ($selected) { "SegmentButtonSelected" } else { "SegmentButton" }))
        $button.Content = $option.Text
        $button.Tag = $option.Value

        # O leitor de tela diz qual opção está marcada (a cor do botão não chega até ele).
        Set-GuiAutomationName -Element $button -Name $(if ($selected) { (Get-WinForgeText 'Aparência: {0}, selecionada' "$($option.Text)") } else { (Get-WinForgeText 'Aparência: {0}' "$($option.Text)") })
        if ($selected -and $script:AppearanceRefocus) { $script:AppearanceFocusTarget = $button }

        $button.Add_Click({
            param ($sender, $eventArgs)
            Set-GuiThemePreference -Value ([string]$sender.Tag)
        })
        $buttons += $button
        if ($selected) { $chosen = $button }
    }

    return (New-GuiChoiceCard -Tag "appearance" -Title (Get-WinForgeText 'Aparência') -Hint (Get-WinForgeText 'Automático acompanha o tema claro ou escuro escolhido nas Configurações do Windows.') -Buttons $buttons -Selected $chosen)
}

function New-GuiLanguageCard {
    # Sobre o TechInfoCare > Idioma: como o Windows (o padrão), português, inglês ou espanhol. Cada idioma aparece escrito
    # nele mesmo, para quem não lê o idioma atual achar o seu. Vale ao abrir de novo (Set-GuiLanguagePreference).

    # A escolha guardada, relida a cada vez: o menu de texto (aberto em outra janela) também pode tê-la mudado.
    try { $script:LanguagePreference = Get-WinForgeLanguagePreference } catch { Write-Verbose "Idioma: $($_.Exception.Message)" }

    $buttons = @()
    $chosen = $null

    foreach ($option in @(Get-WinForgeLanguageChoices)) {
        $selected = ($script:LanguagePreference -eq [string]$option.Id)
        $button = New-Object System.Windows.Controls.Button
        $button.Style = $window.FindResource($(if ($selected) { "SegmentButtonSelected" } else { "SegmentButton" }))
        $button.Content = [string]$option.Label
        $button.Tag = [string]$option.Id

        # O leitor de tela diz qual opção está marcada (a cor do botão não chega até ele).
        Set-GuiAutomationName -Element $button -Name $(if ($selected) { (Get-WinForgeText 'Idioma: {0}, selecionado' "$($option.Label)") } else { (Get-WinForgeText 'Idioma: {0}' "$($option.Label)") })
        if ($selected -and $script:LanguageRefocus) { $script:LanguageFocusTarget = $button }

        $button.Add_Click({
            param ($sender, $eventArgs)
            Set-GuiLanguagePreference -Value ([string]$sender.Tag)
        })
        $buttons += $button
        if ($selected) { $chosen = $button }
    }

    return (New-GuiChoiceCard -Tag "language" -Title (Get-WinForgeText 'Idioma') -Hint (Get-WinForgeText 'Automático segue o idioma do Windows; fora do português e do espanhol, fica em inglês.') -Buttons $buttons -Selected $chosen)
}

function Show-GuiListPage {
    param ([Parameter(Mandatory)]$Page)

    $pageTitle.Text = $Page.Title
    $pageSubtitle.Text = $Page.Summary
    $contentPanel.Children.Clear()

    $status = New-GuiPageStatus -Page $Page

    if ($null -ne $status) { [void]$contentPanel.Children.Add($status) }

    # O caminho recomendado da página (o item com Accent) vem em destaque no alto; os outros, em listas por seção
    # ("Liberar espaço", "Ferramentas do Windows"), cada uma com o seu título. Uma página sem seções é uma lista só.
    $rowGroup = $null
    $group = $null
    $heroShown = $false
    $heroId = ""

    if ($Page.Id -eq "app") {
        # Sobre o TechInfoCare: Criar atalho é o destaque quando falta o atalho desta pasta, um deles abre outra ou o desta
        # conta precisa ser atualizado (Test-WinForgeAppShortcutNeeded), logo abaixo do resumo que diz isso. Com o atalho
        # pronto, é uma linha de Integração com o Windows, sem destaque; o destaque desta página se decide aqui.
        $heroShown = $true
        $accent = @($Page.Items | Where-Object { [bool]$_.Accent }) | Select-Object -First 1
        $needed = $true
        try { $needed = [bool](Test-WinForgeAppShortcutNeeded) } catch { $needed = $true }

        if ($null -ne $accent -and $needed) {
            $hero = New-GuiHeroCard -Item $accent
            # O mesmo espaço dos cartões de baixo (Aparência, Idioma).
            $hero.Margin = New-Object System.Windows.Thickness (0, 0, 12, 16)
            [void]$contentPanel.Children.Add($hero)
            $heroId = [string]$accent.Id
        }

        [void]$contentPanel.Children.Add((New-GuiAppearanceCard))
        [void]$contentPanel.Children.Add((New-GuiLanguageCard))
    }

    # Com outro antivírus protegendo o PC (o que o Início leu), as ações do Windows Defender não fariam nada; num PC sem
    # bateria, Saúde da bateria só diria isso: saem da página (Test-WinForgeNavItemHidden, a mesma regra da busca).
    $hidden = Get-GuiHiddenItemState
    $listed = {
        param ($Item)
        # Itens fora da lista (o histórico de manutenções, aberto pela faixa do alto): a busca e o console chegam neles.
        -not (Test-WinForgeNavItemHidden -Id ([string]$Item.Id) @hidden) -and -not ($null -ne $Item.PSObject.Properties["Unlisted"] -and [bool]$Item.Unlisted)
    }

    # O destaque vem no alto, logo abaixo do resumo, mesmo quando o item dele não é o primeiro da página: na Rede, o Testar
    # conectividade vem depois de Informações de rede (a ordem do console, do mais simples ao que mexe mais), e o cartão
    # ficaria no meio da página, entre as duas seções.
    if (-not $heroShown) {
        $accent = @($Page.Items | Where-Object { [bool]$_.Accent -and (& $listed $_) }) | Select-Object -First 1

        if ($null -ne $accent) {
            [void]$contentPanel.Children.Add((New-GuiHeroCard -Item $accent))
            $heroShown = $true
            $heroId = [string]$accent.Id
        }
    }

    foreach ($item in $Page.Items) {
        if (-not (& $listed $item)) { continue }

        # O destaque já posto no alto não se repete na lista.
        if ($heroId -and [string]$item.Id -eq $heroId) { continue }

        $itemGroup = [string]$item.Group

        if ($null -eq $rowGroup -or $itemGroup -ne $group) {
            if ($itemGroup) {
                [void]$contentPanel.Children.Add((New-GuiGroupHeading -Text $itemGroup -First ($contentPanel.Children.Count -eq 0)))
            }
            elseif ($null -ne $rowGroup -or $heroShown) {
                # Sem título, a lista nova ainda fica separada do que veio antes.
                $spacer = New-Object System.Windows.Controls.Border
                $spacer.Height = 16
                [void]$contentPanel.Children.Add($spacer)
            }

            $rowGroup = New-GuiRowGroup
            [void]$contentPanel.Children.Add($rowGroup.Element)
            $group = $itemGroup
        }

        Add-GuiRowToGroup -Group $rowGroup -Row (New-GuiActionRow -Item $item)
    }
}

function Test-GuiAnimations {
    # Os "Efeitos de animação" do Windows (Acessibilidade > Efeitos visuais): desligados, nada na janela se move.
    try { return [bool][System.Windows.SystemParameters]::ClientAreaAnimation } catch { return $false }
}

function Start-GuiEntrance {
    # A entrada de uma página ou da faixa de resultado, como no Windows 11: aparece e sobe 8 pixels em 170 ms, rápido no
    # começo e devagar no fim. Sem as animações do Windows, ou se algo falhar, o elemento só aparece, parado.
    param (
        [Parameter(Mandatory)]$Element,
        [double]$Offset = 8,
        [int]$Milliseconds = 170
    )

    if (-not (Test-GuiAnimations)) { return }

    try {
        $duration = New-Object System.Windows.Duration ([TimeSpan]::FromMilliseconds($Milliseconds))
        $ease = New-Object System.Windows.Media.Animation.CubicEase
        $ease.EasingMode = [System.Windows.Media.Animation.EasingMode]::EaseOut

        $fade = New-Object System.Windows.Media.Animation.DoubleAnimation (0.0, 1.0, $duration)
        $fade.EasingFunction = $ease

        $move = New-Object System.Windows.Media.TranslateTransform (0.0, $Offset)
        $slide = New-Object System.Windows.Media.Animation.DoubleAnimation ($Offset, 0.0, $duration)
        $slide.EasingFunction = $ease

        $Element.RenderTransform = $move
        $Element.BeginAnimation([System.Windows.UIElement]::OpacityProperty, $fade)
        $move.BeginAnimation([System.Windows.Media.TranslateTransform]::YProperty, $slide)
    }
    catch {
        # Sem a animação, o conteúdo fica no lugar e visível.
        try {
            $Element.BeginAnimation([System.Windows.UIElement]::OpacityProperty, $null)
            $Element.Opacity = 1.0
            $Element.RenderTransform = [System.Windows.Media.Transform]::Identity
        }
        catch {
            Write-Verbose "Animação desfeita: $($_.Exception.Message)"
        }

        Write-Verbose "Animação: $($_.Exception.Message)"
    }
}

function Show-GuiPage {
    param (
        [Parameter(Mandatory)][string]$Id,

        # Só para a página de ajustes: o ajuste a destacar (vindo da busca).
        [string]$FocusTweak = "",

        # A mesma página, refeita no lugar (troca de tema): a rolagem fica onde estava e o Início não lê o PC de novo.
        [switch]$Rerender
    )

    $offset = $pageScroll.VerticalOffset

    # Outra página: o foco pendente de uma linha refeita não vale mais.
    if (-not $Rerender) { $script:TweakRefocus = $null }

    Clear-GuiSearch
    $script:CurrentPage = $Id
    Set-GuiSelectedNav -Id $Id
    Hide-GuiRunView

    if (-not $Rerender) { $pageScroll.ScrollToTop() }

    $page = $null
    if ($Id -ne "home") { $page = Get-WinForgeNavPage -Id $Id }

    if ($null -eq $page) {
        if ($Id -ne "home") {
            $script:CurrentPage = "home"
            Set-GuiSelectedNav -Id "home"
        }

        Show-GuiHomePage -Rerender:$Rerender
    }
    elseif ($page.Kind -eq "Tweaks") {
        # Refeita no lugar (o tema mudou), a lista é lida de novo e chega depois: a rolagem volta quando ela fica pronta, como
        # no Atualizar estado; com o esqueleto, mais curto, voltaria ao alto.
        if ($Rerender) { $script:TweaksScrollBack = $offset }
        Show-GuiTweaksPage -Page $page -FocusTweak $FocusTweak
    }
    else {
        Show-GuiListPage -Page $page
    }

    if ($Rerender) {
        # O conteúdo novo precisa ser medido antes de a rolagem voltar ao ponto em que estava.
        $pageScroll.UpdateLayout()
        $pageScroll.ScrollToVerticalOffset($offset)
    }
    else {
        # Uma página nova entra; a mesma refeita no lugar (tema, idioma do texto) não se mexe.
        Start-GuiEntrance -Element $contentPanel
    }
}

# O conteúdo da página ocupa a área toda, até PageMaxWidth: numa janela maximizada, o texto não corre de uma ponta à outra
# da tela e a chave de um ajuste não fica a um palmo do nome dele.
function Update-GuiContentWidth {
    try {
        $available = $pageScroll.ViewportWidth - 4
        if ($available -le 0) { return }

        $width = [Math]::Min([double]$available, $script:PageMaxWidth)
        $contentPanel.Width = $width + $script:CardGap

        # A faixa da ação em andamento termina onde terminam os cartões, e não na borda da janela.
        $runStrip.HorizontalAlignment = "Left"
        $runStrip.Width = $width
    }
    catch {
        Write-Verbose "Largura da página: $($_.Exception.Message)"
    }
}
