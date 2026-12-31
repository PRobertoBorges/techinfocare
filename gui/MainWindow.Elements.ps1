# SPDX-License-Identifier: GPL-3.0-only
# Copyright (C) 2026 Guilherme Henn

# As peças de que a janela é feita: textos, bordas, botões, ícones, avisos e mensagens, com as cores do tema
# (Set-GuiResource). Cada peça montada aqui acompanha a troca de tema e o tamanho do texto do Windows.
#
# Uma parte do TechInfoCare.Gui.ps1, que a carrega: usa as variáveis dele (os elementos da janela e o estado).

function Set-GuiResource {
    <#
    Guarda um valor num dicionário de recursos do WPF (os da janela, os da mensagem) com o objeto de verdade. Pelo indexador
    ($dicionario[chave] = valor), o PowerShell entrega ao .NET o embrulho (PSObject) de um objeto criado pelo New-Object ou
    recebido como parâmetro, e não o objeto. O WPF recusa o embrulho ao aplicar o recurso ("... is not a valid value for
    property"): um texto que usa esse recurso não entra na tela. Todo recurso posto pelo script passa por aqui.
    #>
    param (
        [Parameter(Mandatory)]$Dictionary,
        [Parameter(Mandatory)]$Key,
        [AllowNull()]$Value
    )

    if ($null -ne $Value) { $Value = $Value.psobject.BaseObject }

    $Dictionary[$Key] = $Value
}

function New-GuiBrush {
    # Um pincel congelado para cada cor, feito uma vez: uma página pede a mesma cor dezenas de vezes, e o pincel congelado
    # é compartilhado sem custo (nenhum controle muda o pincel que recebeu).
    param ([Parameter(Mandatory)][string]$Hex)

    $brush = $script:BrushByHex[$Hex]

    if ($null -eq $brush) {
        $brush = $script:BrushConverter.ConvertFromString($Hex)
        if ($brush.CanFreeze) { $brush.Freeze() }
        $script:BrushByHex[$Hex] = $brush
    }

    return $brush
}

function Show-GuiMessage {
    <#
    Uma mensagem com o desenho do TechInfoCare (New-GuiMessageDialog): Title é a frase em destaque, Text o que vem embaixo, e
    os botões dizem o que fazem (YesText e NoText; sem eles, Sim e Não), no idioma da tela. Default: a resposta que começa
    com o foco, a do Enter. Nas perguntas Sim/Não é Não, salvo quando a pessoa acabou de pedir aquilo (reabrir como
    Administrador): um Enter a mais nunca interrompe nem apaga nada. Danger: o Sim interrompe ou perde algo (o botão de
    perigo). YesIcon: o ícone do botão do Sim (o escudo do Administrador). O Esc e o X da barra de título respondem Não
    (ou OK, numa mensagem).
    Se a janela da mensagem não abrir, vale a caixa de mensagem do Windows (Show-GuiSystemMessage). -System
    vai direto a ela: é a da falha da própria janela, que não pode depender da janela para aparecer.
    Devolve "OK", "Yes" ou "No".
    #>
    param (
        [Parameter(Mandatory)][AllowEmptyString()][string]$Text,
        [string]$Title = "",
        [ValidateSet("OK", "YesNo")]
        [string]$Buttons = "OK",
        [ValidateSet("Information", "Warning", "Error", "Question")]
        [string]$Icon = "Information",
        [ValidateSet("Yes", "No")]
        [string]$Default = "No",
        [string]$YesText = "",
        [string]$NoText = "",
        [string]$YesIcon = "",
        [switch]$Danger,
        [switch]$System
    )

    if (-not $System) {
        $dialog = $null

        try {
            $plan = Get-WinForgeMessagePlan -Buttons $Buttons -Icon $Icon -Default $Default -YesText $YesText -NoText $NoText -YesIcon $YesIcon -Danger:$Danger
            $dialog = New-GuiMessageDialog -Plan $plan -Title $Title -Text $Text
            [void]$dialog.ShowDialog()

            return [string]$dialog.Tag.Answer
        }
        catch {
            Write-Verbose "Mensagem da janela: $($_.Exception.Message)"

            # Já respondida (o erro veio depois): vale a resposta. Senão, a mesma pergunta vai pela caixa do Windows.
            if ($null -ne $dialog -and $dialog.Tag -is [hashtable]) {
                if ($dialog.Tag.Answered) { return [string]$dialog.Tag.Answer }

                try { $dialog.Close() } catch { Write-Verbose "Mensagem da janela: $($_.Exception.Message)" }
            }
        }
    }

    return (Show-GuiSystemMessage -Text $Text -Title $Title -Buttons $Buttons -Icon $Icon -Default $Default)
}

function Show-GuiSystemMessage {
    # A caixa de mensagem do Windows, com a frase em destaque no alto do texto: a reserva de Show-GuiMessage. Os botões
    # vêm no idioma do Windows.
    param (
        [Parameter(Mandatory)][AllowEmptyString()][string]$Text,
        [string]$Title = "",
        [string]$Buttons = "OK",
        [string]$Icon = "Information",
        [string]$Default = "No"
    )

    $body = $(if ([string]::IsNullOrWhiteSpace($Title)) { $Text } elseif ([string]::IsNullOrEmpty($Text)) { $Title } else { "$Title`n`n$Text" })
    $defaultResult = $(if ($Buttons -eq "OK") { "OK" } else { $Default })

    try {
        return [string][System.Windows.MessageBox]::Show($window, $body, "TechInfoCare", $Buttons, $Icon, $defaultResult)
    }
    catch {
        # Janela já fechada ou ainda não exibida: mostra a mensagem sem dono.
        return [string][System.Windows.MessageBox]::Show($body, "TechInfoCare", $Buttons, $Icon, $defaultResult)
    }
}

function New-GuiMessageDialog {
    <#
    A janela de uma mensagem (Show-GuiMessage), no desenho das caixas de diálogo do Windows 11: o ícone, a frase em
    destaque e o texto no fundo do cartão; os botões numa faixa embaixo, no fundo da janela, em duas colunas de mesma
    largura. Plan: Get-WinForgeMessagePlan. Usa os estilos, as cores, a fonte e os tamanhos da janela do TechInfoCare (o tema,
    o contraste alto e o tamanho do texto do Windows). Tag guarda a resposta (Answer), se a pessoa respondeu (Answered), a
    do Esc (Cancel), o texto que o Ctrl+C copia, como na caixa do Windows (Copy), e o texto para o leitor de tela (Message).
    #>
    param (
        [Parameter(Mandatory)]$Plan,
        [string]$Title = "",
        [Parameter(Mandatory)][AllowEmptyString()][string]$Text
    )

    # Qualquer erro na montagem para tudo: Show-GuiMessage cai na caixa do Windows, e nunca aparece uma janela pela metade.
    $ErrorActionPreference = "Stop"
    $scale = [double]$script:TextScale
    $area = [System.Windows.SystemParameters]::WorkArea

    $dialog = New-Object System.Windows.Window
    $dialog.Title = "TechInfoCare"
    $dialog.SizeToContent = "WidthAndHeight"
    $dialog.ResizeMode = "NoResize"
    $dialog.ShowInTaskbar = $false
    $dialog.UseLayoutRounding = $true
    $dialog.SnapsToDevicePixels = $true
    $dialog.MinWidth = [Math]::Min(400.0 * $scale, [Math]::Max(240.0, $area.Width - 40.0))
    [System.Windows.Media.TextOptions]::SetTextFormattingMode($dialog, [System.Windows.Media.TextFormattingMode]::Display)

    # Os estilos dos botões pegam as cores e os tamanhos dos recursos de quem os usa: a mensagem recebe os da janela, que
    # já estão no tema e no tamanho do texto de agora (pincéis, tamanhos, a fonte e os estilos, todos compartilháveis).
    foreach ($key in @($window.Resources.Keys)) { Set-GuiResource -Dictionary $dialog.Resources -Key $key -Value $window.Resources[$key] }

    $dialog.FontFamily = $window.Resources["UiFont"]
    $dialog.FontSize = [double]$script:Type.Body
    $dialog.Background = New-GuiBrush $script:Theme.Card
    $dialog.Foreground = New-GuiBrush $script:Theme.Text

    try {
        if ($null -ne $window.Icon) { $dialog.Icon = $window.Icon }
    }
    catch {
        Write-Verbose "Ícone da mensagem: $($_.Exception.Message)"
    }

    # Com a janela aberta, a mensagem é dela e aparece no meio dela; minimizada, ela volta antes (a mensagem é sobre ela).
    # Sem a janela na tela (ainda abrindo), a mensagem aparece sozinha, no meio da tela e na barra de tarefas.
    $shown = $false
    try { $shown = ($window.IsVisible -and $null -ne [System.Windows.PresentationSource]::FromVisual($window)) } catch { $shown = $false }

    if ($shown) {
        if ($window.WindowState -eq [System.Windows.WindowState]::Minimized) { [System.Windows.SystemCommands]::RestoreWindow($window) }
        $dialog.Owner = $window
        $dialog.WindowStartupLocation = "CenterOwner"
    }
    else {
        $dialog.WindowStartupLocation = "CenterScreen"
        $dialog.ShowInTaskbar = $true
    }

    $root = New-Object System.Windows.Controls.DockPanel

    # A faixa dos botões.
    $footer = New-Object System.Windows.Controls.Border
    $footer.Background = New-GuiBrush $script:Theme.Window
    $footer.BorderBrush = New-GuiBrush $script:Theme.Line
    $footer.BorderThickness = New-Object System.Windows.Thickness (0, 1, 0, 0)
    $footer.Padding = New-Object System.Windows.Thickness 24
    Set-GuiDock -Element $footer -Side "Bottom"

    $grid = New-Object System.Windows.Controls.Primitives.UniformGrid
    $grid.Rows = 1
    $grid.Columns = 2
    $grid.Margin = New-Object System.Windows.Thickness (-4, 0, -4, 0)
    # O OK sozinho fica na coluna da direita, como o Fechar das caixas de diálogo do Windows 11.
    if (@($Plan.Buttons).Count -eq 1) { $grid.FirstColumn = 1 }

    $focus = $null

    foreach ($item in @($Plan.Buttons)) {
        $button = New-GuiButton -Text ([string]$item.Text) -Kind ([string]$item.Kind) -Icon ([string]$item.Icon) -Tag ([string]$item.Answer)
        $button.Margin = New-Object System.Windows.Thickness (4, 0, 4, 0)
        $button.MinHeight = [Math]::Round(32.0 * $scale)
        $button.HorizontalAlignment = "Stretch"

        $button.Add_Click({
            param ($sender, $eventArgs)

            $owner = [System.Windows.Window]::GetWindow($sender)
            $owner.Tag.Answer = [string]$sender.Tag
            $owner.Tag.Answered = $true
            $owner.Close()
        })

        [void]$grid.Children.Add($button)
        if ([string]$item.Answer -eq [string]$Plan.DefaultAnswer) { $focus = $button }
    }

    $footer.Child = $grid
    [void]$root.Children.Add($footer)

    # O ícone, a frase em destaque e o texto. O texto longo (um detalhe técnico) rola, sem passar da metade da tela.
    $body = New-Object System.Windows.Controls.DockPanel
    $body.Margin = New-Object System.Windows.Thickness 24

    $iconSize = [Math]::Round(24.0 * $scale)
    $firstLine = $(if ($Title) { $script:LineBySize["$($script:Type.Subtitle)"] } else { $script:LineBySize["$($script:Type.Body)"] })
    $iconTop = $(if ($null -ne $firstLine) { [Math]::Max(0.0, ([double]$firstLine - $iconSize) / 2.0) } else { 0.0 })

    $glyph = New-GuiIcon -Name ([string]$Plan.Icon) -Size $iconSize -Color $script:Theme[[string]$Plan.IconColor] -Fixed
    $glyph.VerticalAlignment = "Top"
    $glyph.Margin = New-Object System.Windows.Thickness (0, $iconTop, 12, 0)
    Set-GuiDock -Element $glyph -Side "Left"
    [void]$body.Children.Add($glyph)

    $stack = New-Object System.Windows.Controls.StackPanel
    $stack.MaxWidth = [Math]::Max(200.0, [Math]::Min(440.0 * $scale, $area.Width - 160.0))

    if ($Title) { [void]$stack.Children.Add((New-GuiText -Text $Title -Size $script:Type.Subtitle -Bold $true)) }

    $message = New-GuiText -Text $Text -Size $script:Type.Body
    $scroll = New-Object System.Windows.Controls.ScrollViewer
    $scroll.VerticalScrollBarVisibility = "Auto"
    $scroll.HorizontalScrollBarVisibility = "Disabled"
    $scroll.Focusable = $false
    $scroll.MaxHeight = [Math]::Max(120.0, $area.Height * 0.5)
    $scroll.Content = $message
    if ($Title) { $scroll.Margin = New-Object System.Windows.Thickness (0, 12, 0, 0) }
    # Sem texto (um erro sem descrição), fica só a frase em destaque.
    if (-not [string]::IsNullOrEmpty($Text) -or -not $Title) { [void]$stack.Children.Add($scroll) }

    [void]$body.Children.Add($stack)
    [void]$root.Children.Add($body)
    $dialog.Content = $root

    $dialog.Tag = @{
        Answer   = [string]$Plan.CancelAnswer
        Answered = $false
        Cancel   = [string]$Plan.CancelAnswer
        Copy     = $(if ($Title -and $Text) { "$Title`r`n`r`n$Text" } elseif ($Title) { $Title } else { $Text })
        Message  = $message
    }

    # O leitor de tela: o nome da janela é a frase em destaque, e o texto é lido assim que ela aparece.
    Set-GuiAutomationName -Element $dialog -Name $(if ($Title) { $Title } else { "TechInfoCare" })
    [System.Windows.Automation.AutomationProperties]::SetHelpText($dialog, $Text)

    try {
        [System.Windows.Automation.AutomationProperties]::SetLiveSetting($message, [System.Windows.Automation.AutomationLiveSetting]::Assertive)
    }
    catch {
        Write-Verbose "Leitor de tela: $($_.Exception.Message)"
    }

    if ($null -ne $focus) { [System.Windows.Input.FocusManager]::SetFocusedElement($dialog, $focus) }

    # A barra de título na cor do tema, como a da janela.
    $dialog.Add_SourceInitialized({
        param ($sender, $eventArgs)
        Set-GuiTitleBarTheme -Target $sender
    })

    $dialog.Add_ContentRendered({
        param ($sender, $eventArgs)
        Send-GuiAnnouncement -Element $sender.Tag.Message
    })

    # Esc: a resposta segura (o Não, ou o OK). Ctrl+C: copia a mensagem, como na caixa do Windows. O Enter fica com o botão
    # que tem o foco, que começa no padrão.
    $dialog.Add_PreviewKeyDown({
        param ($sender, $eventArgs)

        if ($eventArgs.Key -eq [System.Windows.Input.Key]::Escape) {
            $eventArgs.Handled = $true
            $sender.Tag.Answer = $sender.Tag.Cancel
            $sender.Tag.Answered = $true
            $sender.Close()
            return
        }

        if ($eventArgs.Key -eq [System.Windows.Input.Key]::C -and ([System.Windows.Input.Keyboard]::Modifiers -band [System.Windows.Input.ModifierKeys]::Control) -ne 0) {
            $eventArgs.Handled = $true

            try {
                [System.Windows.Clipboard]::SetText([string]$sender.Tag.Copy)
            }
            catch {
                Write-Verbose "Copiar a mensagem: $($_.Exception.Message)"
            }
        }
    })

    return $dialog
}

function Set-GuiDisplayFont {
    <#
    Põe a fonte dos títulos (a que Set-GuiTypography escolheu) num texto montado pelo script, direto na propriedade, e o
    desenho ideal da letra, feito para os tamanhos grandes. Direto, e não pelo recurso: o recurso só é procurado quando o
    texto entra na tela, e um valor que o WPF recusasse ali tiraria da tela a parte inteira, sem aviso. Sem a
    fonte escolhida (a janela ainda abrindo, ou a escolha que falhou), o texto fica com a fonte da janela.
    #>
    param ([Parameter(Mandatory)]$Element)

    if ($null -ne $script:DisplayFontFamily) {
        try { $Element.FontFamily = $script:DisplayFontFamily } catch { Write-Verbose "Fonte dos títulos: $($_.Exception.Message)" }
    }

    try { [System.Windows.Media.TextOptions]::SetTextFormattingMode($Element, "Ideal") } catch { Write-Verbose "Texto: $($_.Exception.Message)" }
}

function New-GuiText {
    # Display: um título em negrito na fonte dos títulos (Set-GuiDisplayFont), como o nome da página: a frase e os
    # números do Início, os títulos das partes da página.
    param (
        [string]$Text,
        [double]$Size = $script:Type.Caption,
        [string]$Color = $script:Theme.Text,
        [bool]$Bold = $false,
        [switch]$Display
    )

    $block = New-Object System.Windows.Controls.TextBlock
    $block.Text = $Text
    $block.FontSize = $Size
    $block.Foreground = New-GuiBrush $Color
    $block.TextWrapping = "Wrap"

    # A entrelinha da escala (14/20, 20/28...): pesa nos textos que quebram linha. Fora da escala, a natural da fonte.
    $line = $script:LineBySize["$Size"]
    if ($null -ne $line) { $block.LineHeight = [double]$line }

    if ($Display) {
        $block.FontWeight = [System.Windows.FontWeights]::Bold
        Set-GuiDisplayFont -Element $block
    }
    elseif ($Bold) {
        $block.FontWeight = [System.Windows.FontWeights]::SemiBold
    }

    return $block
}

function New-GuiValueBox {
    # Um texto numa linha que diminui até caber na largura que tiver, sem cortar nem quebrar (Viewbox só para baixo): a
    # frase da nota de saúde, a nota, o valor dos cartões do Início e os números do histórico. Com espaço, fica no tamanho
    # dele.
    param ([Parameter(Mandatory)]$Text)

    $Text.TextWrapping = "NoWrap"

    $box = New-Object System.Windows.Controls.Viewbox
    $box.Stretch = "Uniform"
    $box.StretchDirection = "DownOnly"
    $box.HorizontalAlignment = "Left"
    $box.Child = $Text

    return $box
}

function New-GuiOutlinedBorder {
    # Moldura arredondada com contorno, como as dos estilos do XAML: o fundo numa moldura e o contorno noutra, dentro
    # dela. Numa moldura só, o WPF pinta o fundo depois do contorno, e a borda suavizada do fundo cobre metade do contorno
    # nas quinas, que ficam finas e falhadas. O raio do fundo é o do contorno mais meia espessura (as curvas de fora
    # coincidem). Devolve a moldura do fundo; a do contorno é o Child dela, e o conteúdo vai no Child do contorno
    # (Set-GuiPanelContent). Cor vazia = transparente.
    param (
        [string]$Background = "",
        [string]$BorderColor = "",
        [double]$Radius = 8,
        [double]$Thickness = 1,
        $Padding = $null
    )

    $fill = New-Object System.Windows.Controls.Border
    $fill.Background = $(if ($Background) { New-GuiBrush $Background } else { [System.Windows.Media.Brushes]::Transparent })
    $fill.CornerRadius = New-Object System.Windows.CornerRadius ($Radius + $Thickness / 2)

    $line = New-Object System.Windows.Controls.Border
    $line.BorderBrush = $(if ($BorderColor) { New-GuiBrush $BorderColor } else { [System.Windows.Media.Brushes]::Transparent })
    $line.BorderThickness = New-Object System.Windows.Thickness $Thickness
    $line.CornerRadius = New-Object System.Windows.CornerRadius $Radius
    if ($null -ne $Padding) { $line.Padding = $Padding }

    $fill.Child = $line

    return $fill
}

function Set-GuiPanelContent {
    # O conteúdo de uma moldura de New-GuiOutlinedBorder (dentro do contorno, com o espaçamento dele).
    param (
        [Parameter(Mandatory)]$Panel,
        $Content
    )

    $Panel.Child.Child = $Content
}

function Set-GuiPanelOutline {
    # A cor do contorno de uma moldura de New-GuiOutlinedBorder.
    param (
        [Parameter(Mandatory)]$Panel,
        [Parameter(Mandatory)][string]$Color
    )

    $Panel.Child.BorderBrush = New-GuiBrush $Color
}

function New-GuiPanelBorder {
    # Moldura arredondada usada por cartões de informação, grupos de ajustes e avisos (New-GuiOutlinedBorder).
    param (
        [string]$Background = $script:Theme.Card,
        [string]$BorderColor = $script:Theme.Line,
        [double]$Radius = 8,
        $Padding = $null,
        $Content = $null
    )

    if ($null -eq $Padding) { $Padding = New-Object System.Windows.Thickness (18, 14, 18, 14) }

    $border = New-GuiOutlinedBorder -Background $Background -BorderColor $BorderColor -Radius $Radius -Padding $Padding
    if ($null -ne $Content) { Set-GuiPanelContent -Panel $border -Content $Content }

    return $border
}

function New-GuiButton {
    # Botões montados pelo script. Primary = a ação recomendada (cor de destaque); Secondary = os demais; Danger = parar;
    # Ghost = discreto, sem contorno. Com Icon, o desenho vem antes do texto.
    param (
        [Parameter(Mandatory)][string]$Text,
        [ValidateSet("Secondary", "Primary", "Danger", "Ghost")]
        [string]$Kind = "Secondary",
        [string]$Icon = "",
        $Tag = $null
    )

    $button = New-Object System.Windows.Controls.Button

    switch ($Kind) {
        "Primary" { $button.Style = $window.FindResource("PrimaryButton") }
        "Danger" { $button.Style = $window.FindResource("DangerButton") }
        "Ghost" { $button.Style = $window.FindResource("GhostButton") }
        default { $button.Style = $window.FindResource("PillButton") }
    }

    $button.Tag = $Tag

    if ([string]::IsNullOrEmpty($Icon)) {
        $button.Content = $Text
        return $button
    }

    $iconColor = $script:Theme.Text

    switch ($Kind) {
        "Primary" { $iconColor = $script:Theme.OnAccent }
        "Danger" { $iconColor = $script:Theme.Danger }
        "Ghost" { $iconColor = $script:Theme.Muted }
    }

    $row = New-Object System.Windows.Controls.StackPanel
    $row.Orientation = "Horizontal"

    $glyph = New-GuiIcon -Name $Icon -Size 15 -Color $iconColor
    $glyph.Margin = New-Object System.Windows.Thickness (0, 0, 7, 0)
    [void]$row.Children.Add($glyph)

    # Sem cor própria: o texto herda a do botão (branco no principal, a do tema nos outros). Um pixel acima: a letra do
    # Segoe UI fica abaixo do meio da linha, e o texto pareceria mais baixo que o ícone e que o meio do botão.
    $label = New-Object System.Windows.Controls.TextBlock
    $label.Text = $Text
    $label.VerticalAlignment = "Center"
    $label.Margin = New-Object System.Windows.Thickness (0, -1, 0, 1)
    [void]$row.Children.Add($label)

    # O desenho do ícone tem uma folga de uns 2 pixels à esquerda (o traço não encosta na caixa dele): o lado do ícone
    # perde esses 2 pixels de espaçamento, para o conteúdo ficar no meio do botão, e não puxado para a direita.
    try {
        $padding = $button.Padding
        $button.Padding = New-Object System.Windows.Thickness ([Math]::Max(0.0, [double]$padding.Left - 2.0), $padding.Top, $padding.Right, $padding.Bottom)
    }
    catch {
        Write-Verbose "Espaçamento do botão: $($_.Exception.Message)"
    }

    $button.Content = $row
    Set-GuiAutomationName -Element $button -Name $Text

    return $button
}

function Set-GuiAutomationName {
    # O nome que o leitor de tela fala para o controle.
    param (
        [Parameter(Mandatory)]$Element,
        [Parameter(Mandatory)][string]$Name
    )

    [System.Windows.Automation.AutomationProperties]::SetName($Element, $Name)
}

function Send-GuiAnnouncement {
    # Pede ao leitor de tela que leia de novo o texto de um controle marcado como "ao vivo" (o resumo da busca, com quantos
    # resultados há). Precisa do .NET 4.7.1 ou mais novo; sem ele, nada é lido e a janela segue normalmente.
    param ([Parameter(Mandatory)]$Element)

    try {
        $peer = [System.Windows.Automation.Peers.UIElementAutomationPeer]::CreatePeerForElement($Element)
        if ($null -ne $peer) { $peer.RaiseAutomationEvent([System.Windows.Automation.Peers.AutomationEvents]::LiveRegionChanged) }
    }
    catch {
        Write-Verbose "Leitor de tela: $($_.Exception.Message)"
    }
}

function Set-GuiDock {
    # Encosta o controle em um lado de um DockPanel (Left, Right, Top ou Bottom).
    param (
        [Parameter(Mandatory)]$Element,
        [Parameter(Mandatory)][string]$Side
    )

    [System.Windows.Controls.DockPanel]::SetDock($Element, $Side)
}

function New-GuiIcon {
    # Um ícone de traço (GuiDesign.psm1) no tamanho e na cor pedidos. O desenho de cada ícone é lido e congelado uma vez.
    # O traço tem 1,5 pixel na tela em qualquer tamanho (o desenho é de 24 e a Viewbox o escala): ícones pequenos não
    # ficam finos nem os grandes, grossos. Stroke só para um traço diferente. Com o texto do Windows grande, o ícone cresce
    # junto (IconTransform); -Fixed para o que já cresce com o que está em volta (o ladrilho do destaque, uma mensagem).
    param (
        [Parameter(Mandatory)][string]$Name,
        [double]$Size = 18,
        [string]$Color = $script:Theme.Muted,
        [double]$Stroke = 0,
        [switch]$Fixed
    )

    if ($Stroke -le 0) { $Stroke = 36 / $Size }

    if (-not $script:IconCache.ContainsKey($Name)) {
        $geometry = [System.Windows.Media.Geometry]::Parse((Get-WinForgeIconData -Name $Name))
        $geometry.Freeze()
        $script:IconCache[$Name] = $geometry
    }

    $path = New-Object System.Windows.Shapes.Path
    $path.Data = $script:IconCache[$Name]
    $path.Stroke = New-GuiBrush $Color
    $path.StrokeThickness = $Stroke
    $path.StrokeStartLineCap = "Round"
    $path.StrokeEndLineCap = "Round"
    $path.StrokeLineJoin = "Round"

    $canvas = New-Object System.Windows.Controls.Canvas
    $canvas.Width = 24
    $canvas.Height = 24
    [void]$canvas.Children.Add($path)

    $box = New-Object System.Windows.Controls.Viewbox
    $box.Width = $Size
    $box.Height = $Size
    $box.Child = $canvas
    $box.IsHitTestVisible = $false
    $box.VerticalAlignment = "Center"
    if (-not $Fixed) { $box.SetResourceReference([System.Windows.FrameworkElement]::LayoutTransformProperty, "IconTransform") }

    return $box
}

function Get-GuiIconTop {
    # O espaço acima de um ícone encostado no alto de um texto de várias linhas, para ele ficar no meio da primeira.
    param ([Parameter(Mandatory)][double]$Size)

    return [Math]::Max(0.0, [Math]::Floor(([double]$script:LineBySize["$($script:Type.Body)"] - ($Size * $script:IconFactor)) / 2.0))
}

function Set-GuiIconColor {
    # Troca a cor de um ícone já montado por New-GuiIcon.
    param (
        [Parameter(Mandatory)]$Icon,
        [Parameter(Mandatory)][string]$Color
    )

    try {
        $Icon.Child.Children[0].Stroke = New-GuiBrush $Color
    }
    catch {
        # Cosmético.
    }
}

function New-GuiChip {
    # Etiqueta pequena e arredondada ("Recomendado").
    param ([Parameter(Mandatory)][string]$Text)

    $chip = New-Object System.Windows.Controls.Border
    $chip.Background = New-GuiBrush $script:Theme.AccentCard
    $chip.CornerRadius = New-Object System.Windows.CornerRadius 4
    $chip.Padding = New-Object System.Windows.Thickness (8, 3, 8, 3)
    $chip.VerticalAlignment = "Top"
    $chip.Child = New-GuiText -Text $Text -Size $script:Type.Caption -Color $script:Theme.AccentText -Bold $true

    return $chip
}

function New-GuiKeyChip {
    # Uma tecla desenhada como a "Ctrl K" da caixa de busca: o "Enter" no resultado que o Enter abre.
    param ([Parameter(Mandatory)][string]$Text)

    $chip = New-GuiOutlinedBorder -Background $script:Theme.Card -BorderColor $script:Theme.Line -Radius 4 -Padding (New-Object System.Windows.Thickness (6, 1, 6, 1))
    $chip.VerticalAlignment = "Top"
    Set-GuiPanelContent -Panel $chip -Content (New-GuiText -Text $Text -Size $script:Type.Caption -Color $script:Theme.Dim)

    return $chip
}

function New-GuiSectionHeading {
    # Título de uma parte do Início ("Seu PC", "Histórico neste PC"), em negrito, no tamanho de subtítulo.
    param ([Parameter(Mandatory)][string]$Text)

    $heading = New-GuiText -Text $Text -Size $script:Type.Subtitle -Display
    $heading.Margin = New-Object System.Windows.Thickness (0, 30, 12, 14)
    Set-GuiAutomationName -Element $heading -Name (Get-WinForgeText 'Seção: {0}' "$Text")

    return $heading
}

function New-GuiGroupHeading {
    # Título de uma lista dentro de uma página ("Liberar espaço"), como os das Configurações do Windows: o texto em
    # seminegrito, na cor do texto. O primeiro não precisa do espaço que separa uma seção da anterior.
    param ([Parameter(Mandatory)][string]$Text, [bool]$First = $false)

    $heading = New-GuiText -Text $Text -Size $script:Type.Body -Bold $true
    $heading.Margin = New-Object System.Windows.Thickness (0, $(if ($First) { 2 } else { 14 }), 0, 10)
    Set-GuiAutomationName -Element $heading -Name (Get-WinForgeText 'Seção: {0}' "$Text")

    return $heading
}

function New-GuiNotice {
    # Aviso em destaque no alto de uma página (amarelo), com o ícone de atenção.
    param ([Parameter(Mandatory)][string]$Text)

    $banner = New-GuiPanelBorder -Background $script:LevelColors.Warn.Back -BorderColor $script:LevelColors.Warn.Line -Radius 8 -Padding (New-Object System.Windows.Thickness (14, 10, 14, 10))
    $banner.Margin = New-Object System.Windows.Thickness (0, 0, 12, 14)

    $row = New-Object System.Windows.Controls.DockPanel
    $glyph = New-GuiIcon -Name "warning" -Size 18 -Color $script:LevelColors.Warn.Dot
    $glyph.Margin = New-Object System.Windows.Thickness (0, (Get-GuiIconTop -Size 18), 10, 0)
    $glyph.VerticalAlignment = "Top"
    Set-GuiDock -Element $glyph -Side "Left"
    [void]$row.Children.Add($glyph)
    [void]$row.Children.Add((New-GuiText -Size $script:Type.Body -Color $script:Theme.Text -Text $Text))

    Set-GuiPanelContent -Panel $banner -Content $row

    return $banner
}
