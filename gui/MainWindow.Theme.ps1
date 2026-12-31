# SPDX-License-Identifier: GPL-3.0-only
# Copyright (C) 2026 Guilherme Henn

# O visual da janela: o tema (claro, escuro e contraste alto), o tamanho do texto, a fonte, o idioma escolhido, a barra de
# título, o ícone e o botão na barra de tarefas.
#
# Uma parte do TechInfoCare.Gui.ps1, que a carrega: usa as variáveis dele (os elementos da janela e o estado).

function Set-GuiTitleBarTheme {
    # A barra de título do Windows na cor da janela (Windows 11) e com o modo claro ou escuro (Windows 10 e 11).
    param ([System.Windows.Window]$Target)

    try {
        $handle = (New-Object System.Windows.Interop.WindowInteropHelper $Target).Handle

        if ($handle -eq [IntPtr]::Zero) { return }

        $dark = $(if ($script:ThemeName -eq "Dark" -or ($script:ThemeName -eq "Contrast" -and (Test-GuiDarkColor -Hex $script:Theme.Window))) { 1 } else { 0 })

        # 20 = modo escuro (Windows 10 20H1+ e 11); 19 = valor usado por builds anteriores do Windows 10.
        if ([WinForge.NativeWindow]::DwmSetWindowAttribute($handle, 20, [ref]$dark, 4) -ne 0) {
            [void][WinForge.NativeWindow]::DwmSetWindowAttribute($handle, 19, [ref]$dark, 4)
        }

        # Windows 11 (build 22000+): cor exata da barra, do texto e da borda. COLORREF = 0x00BBGGRR. Com o contraste alto,
        # a barra volta às cores do Windows (DWMWA_COLOR_DEFAULT, 0xFFFFFFFF).
        if ($script:ThemeName -eq "Contrast") {
            $caption = -1
            $text = -1
            $border = -1
        }
        else {
            $caption = ConvertTo-WinForgeColorRef -Hex $script:Theme.Window
            $text = ConvertTo-WinForgeColorRef -Hex $script:Theme.Text
            # O contorno é translúcido: a borda da janela usa o cinza que ele dá sobre o cartão.
            $border = ConvertTo-WinForgeColorRef -Hex (ConvertTo-WinForgeOpaqueColor -Hex $script:Theme.Line -Background $script:Theme.Card)
        }
        [void][WinForge.NativeWindow]::DwmSetWindowAttribute($handle, 35, [ref]$caption, 4)
        [void][WinForge.NativeWindow]::DwmSetWindowAttribute($handle, 36, [ref]$text, 4)
        [void][WinForge.NativeWindow]::DwmSetWindowAttribute($handle, 34, [ref]$border, 4)
    }
    catch {
        # Cosmético: em versões sem suporte a barra continua com o tema padrão do Windows.
    }
}

function Test-GuiDarkColor {
    # Uma cor "#RRGGBB" escura (a barra de título do contraste alto preto fica escura).
    param ([Parameter(Mandatory)][string]$Hex)

    if ($Hex -notmatch '^#([0-9A-Fa-f]{2})([0-9A-Fa-f]{2})([0-9A-Fa-f]{2})$') { return $false }

    $r = [Convert]::ToInt32($Matches[1], 16)
    $g = [Convert]::ToInt32($Matches[2], 16)
    $b = [Convert]::ToInt32($Matches[3], 16)

    return ((0.299 * $r + 0.587 * $g + 0.114 * $b) -lt 128)
}

function Get-GuiSystemTheme {
    # O tema dos aplicativos no Windows (Configurações > Personalização > Cores). Sem a informação, vale o claro.
    try {
        $value = Get-ItemPropertyValue -Path "HKCU:\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize" -Name "AppsUseLightTheme" -ErrorAction Stop

        if ([int]$value -eq 0) { return "Dark" }
    }
    catch {
        # Chave ausente (Windows antigo ou política): fica o claro.
    }

    return "Light"
}

function Test-GuiHighContrast {
    # O contraste alto do Windows (Configurações > Acessibilidade > Temas de contraste) está ligado.
    try { return [bool][System.Windows.SystemParameters]::HighContrast } catch { return $false }
}

function Get-GuiSystemColors {
    # As cores do sistema que a janela usa com o contraste alto ligado (Get-WinForgeHighContrastPalette), em "#RRGGBB".
    $toHex = { param ($color) "#{0:X2}{1:X2}{2:X2}" -f $color.R, $color.G, $color.B }

    return @{
        Window        = (& $toHex ([System.Windows.SystemColors]::WindowColor))
        WindowText    = (& $toHex ([System.Windows.SystemColors]::WindowTextColor))
        Highlight     = (& $toHex ([System.Windows.SystemColors]::HighlightColor))
        HighlightText = (& $toHex ([System.Windows.SystemColors]::HighlightTextColor))
        HotTrack      = (& $toHex ([System.Windows.SystemColors]::HotTrackColor))
    }
}

function Get-GuiThemeState {
    # O tema que vale agora: "Contrast" com o contraste alto do Windows ligado (Signature: as cores do sistema, que mudam
    # com o tema de contraste escolhido); fora dele, o escolhido pela pessoa ou o do Windows.
    if (Test-GuiHighContrast) {
        $colors = Get-GuiSystemColors
        return [PSCustomObject]@{ Name = "Contrast"; Signature = (@($colors.Keys | Sort-Object | ForEach-Object { "$_=$($colors[$_])" }) -join ";"); Colors = $colors }
    }

    return [PSCustomObject]@{ Name = (Resolve-WinForgeTheme -Preference $script:ThemePreference -SystemTheme (Get-GuiSystemTheme)); Signature = ""; Colors = $null }
}

function Set-GuiTheme {
    # Aplica um tema: as cores que o script usa ao montar controles, as do console nos detalhes técnicos e os pincéis do
    # XAML (que mudam na hora, por serem DynamicResource). "Contrast" usa as cores do sistema (Colors, de Get-GuiSystemColors).
    param (
        [ValidateSet("Light", "Dark", "Contrast")][string]$Name,
        [hashtable]$Colors = $null,
        [string]$Signature = ""
    )

    $script:ThemeName = $Name
    $script:ThemeSignature = $Signature

    if ($Name -eq "Contrast") {
        if ($null -eq $Colors) { $Colors = Get-GuiSystemColors }
        $script:Theme = Get-WinForgeHighContrastPalette -Colors $Colors
        $script:ColorMap = Get-WinForgeHighContrastConsolePalette -Text $script:Theme.Text
    }
    else {
        $script:Theme = Get-WinForgePalette -Name $Name
        $script:ColorMap = Get-WinForgeConsolePalette -Name $Name
    }

    $script:LevelColors = Get-WinForgeLevelColors -Theme $script:Theme
    $script:BrushCache = @{}

    foreach ($key in @($script:Theme.Keys)) {
        Set-GuiResource -Dictionary $window.Resources -Key "${key}Brush" -Value (New-GuiBrush $script:Theme[$key])
    }

    Set-GuiTitleBarTheme -Target $window
}

function Update-GuiTheme {
    # Confere o tema (o contraste alto do Windows, a escolha da pessoa ou o tema do Windows) e o tamanho do texto do Windows
    # e, se algum mudou, aplica e redesenha o que está na tela. Devolve verdadeiro quando mudou.
    $state = Get-GuiThemeState
    $typeChanged = Set-GuiTypography

    if ($state.Name -eq $script:ThemeName -and $state.Signature -eq $script:ThemeSignature -and -not $typeChanged) { return $false }

    Set-GuiTheme -Name $state.Name -Colors $state.Colors -Signature $state.Signature
    if ($typeChanged) { Sync-GuiNavNote }
    Update-GuiThemedContent

    return $true
}

function Get-GuiTextScaleSetting {
    # O tamanho do texto escolhido no Windows (Configurações > Acessibilidade > Tamanho do texto), de 1 a 2,25.
    $value = $null
    try { $value = Get-ItemPropertyValue -Path "HKCU:\Software\Microsoft\Accessibility" -Name "TextScaleFactor" -ErrorAction Stop } catch { $value = $null }

    return (Get-WinForgeTextScale -Value $value)
}

function Get-GuiUiFont {
    <#
    A fonte da janela: no Windows 11, a Segoe UI Variable (a variação para texto), mas só se o WPF a oferece com o seminegrito
    de verdade (um peso que o WPF tivesse de engrossar sozinho ficaria borrado); senão, e no Windows 10, a Segoe UI.
    #>
    try {
        foreach ($family in [System.Windows.Media.Fonts]::SystemFontFamilies) {
            if ([string]$family.Source -ne "Segoe UI Variable Text") { continue }

            # As faces que existem de fato no arquivo (uma face simulada é o WPF engrossando a normal).
            foreach ($face in $family.GetTypefaces()) {
                if ($face.Weight -eq [System.Windows.FontWeights]::SemiBold -and $face.Style -eq [System.Windows.FontStyles]::Normal -and -not $face.IsBoldSimulated) {
                    return "Segoe UI Variable Text"
                }
            }
        }
    }
    catch {
        Write-Verbose "Fonte: $($_.Exception.Message)"
    }

    return "Segoe UI"
}

function Get-GuiDisplayFont {
    <#
    A fonte dos títulos em negrito (o nome da página, a frase e os números do Início, o logotipo): no Windows 11, a Segoe UI
    Variable Display (a variação feita para tamanhos grandes), mas só se o WPF a oferece com o negrito de verdade; senão, e
    no Windows 10, a Segoe UI, que tem o negrito num arquivo próprio.
    #>
    try {
        foreach ($family in [System.Windows.Media.Fonts]::SystemFontFamilies) {
            if ([string]$family.Source -ne "Segoe UI Variable Display") { continue }

            foreach ($face in $family.GetTypefaces()) {
                if ($face.Weight -eq [System.Windows.FontWeights]::Bold -and $face.Style -eq [System.Windows.FontStyles]::Normal -and -not $face.IsBoldSimulated) {
                    return "Segoe UI Variable Display"
                }
            }
        }
    }
    catch {
        Write-Verbose "Fonte dos títulos: $($_.Exception.Message)"
    }

    return "Segoe UI"
}

function Set-GuiTypography {
    <#
    Aplica a fonte (na primeira vez) e a escala de tamanhos do Windows 11 multiplicada pelo tamanho do texto do Windows: os
    recursos do XAML (CaptionSize, BodySize... e as entrelinhas BodyLineHeight e SubtitleLineHeight) e os tamanhos que o
    script usa ($script:Type, com a entrelinha de cada um em $script:LineBySize). Devolve verdadeiro quando o
    tamanho mudou desde a última vez (os controles montados pelo script precisam ser refeitos).
    #>
    if (-not $script:FontApplied) {
        $script:FontApplied = $true
        try { Set-GuiResource -Dictionary $window.Resources -Key "UiFont" -Value ([System.Windows.Media.FontFamily]::new((Get-GuiUiFont))) } catch { Write-Verbose "Fonte: $($_.Exception.Message)" }

        # A fonte dos títulos vai para o recurso (o XAML: o nome da página, o logotipo) e fica guardada aqui, para os títulos
        # que o script monta (New-GuiText -Display) a receberem direto, sem depender de achar o recurso ao entrar na tela.
        try {
            $script:DisplayFontFamily = [System.Windows.Media.FontFamily]::new((Get-GuiDisplayFont))
            Set-GuiResource -Dictionary $window.Resources -Key "DisplayFont" -Value $script:DisplayFontFamily
        }
        catch {
            Write-Verbose "Fonte dos títulos: $($_.Exception.Message)"
        }
    }

    $scale = Get-GuiTextScaleSetting
    $changed = ($scale -ne $script:TextScale)

    $script:TextScale = $scale
    $script:Type = Get-WinForgeTypeRamp -Scale $scale
    $lines = Get-WinForgeLineRamp -Scale $scale
    $script:LineBySize = @{}
    foreach ($key in @($script:Type.Keys)) { $script:LineBySize["$($script:Type[$key])"] = $lines[$key] }
    Set-GuiResource -Dictionary $window.Resources -Key "BodyLineHeight" -Value ([double]$lines.Body)
    Set-GuiResource -Dictionary $window.Resources -Key "SubtitleLineHeight" -Value ([double]$lines.Subtitle)

    Set-GuiResource -Dictionary $window.Resources -Key "CaptionSize" -Value ([double]$script:Type.Caption)
    Set-GuiResource -Dictionary $window.Resources -Key "BodySize" -Value ([double]$script:Type.Body)
    Set-GuiResource -Dictionary $window.Resources -Key "BodyLargeSize" -Value ([double]$script:Type.BodyLarge)
    Set-GuiResource -Dictionary $window.Resources -Key "SubtitleSize" -Value ([double]$script:Type.Subtitle)
    Set-GuiResource -Dictionary $window.Resources -Key "TitleSize" -Value ([double]$script:Type.Title)
    Set-GuiResource -Dictionary $window.Resources -Key "TitleLargeSize" -Value ([double]$script:Type.TitleLarge)
    Set-GuiResource -Dictionary $window.Resources -Key "SidebarWidth" -Value (Get-WinForgeSidebarWidth -Scale $scale)
    Set-GuiResource -Dictionary $window.Resources -Key "CodeSize" -Value ([double]([Math]::Round(12.5 * $scale * 2.0) / 2.0))

    # Os ícones, as chaves e as caixas de marcar acompanham o texto: uma escala só, no recurso, que vale também para o que já
    # está montado (a barra lateral). A caixa de marcar fica no meio da primeira linha do item.
    $script:IconFactor = Get-WinForgeTypeFactor -Name "Icon" -Scale $scale
    $iconTransform = New-Object System.Windows.Media.ScaleTransform
    $iconTransform.ScaleX = $script:IconFactor
    $iconTransform.ScaleY = $script:IconFactor
    Set-GuiResource -Dictionary $window.Resources -Key "IconTransform" -Value $iconTransform
    Set-GuiResource -Dictionary $window.Resources -Key "CheckMargin" -Value (New-Object System.Windows.Thickness (0, (Get-GuiIconTop -Size 18), 12, 0))

    return $changed
}

function Update-GuiThemedContent {
    # Os controles montados pelo script guardam a cor com que foram criados: refaz o que está na tela no tema novo.
    Set-GuiSelectedNav -Id $script:SelectedNav
    Update-GuiOutputColors
    Update-GuiActivityList

    if ($script:Running) {
        Set-GuiRunStatus -Text $runStatus.Text -DotColor $(if ($null -ne $script:ShownPrompt) { $script:Theme.Warn } else { $script:Theme.Accent })

        # A pergunta na tela foi montada com as cores do tema anterior: é refeita, com o que já estava marcado e digitado.
        if ($null -ne $script:ShownPrompt) { Update-GuiPromptTheme }
    }
    elseif ($null -ne $script:LastRunView) {
        Set-GuiResultView -View $script:LastRunView
    }

    Update-GuiRunStrip

    if ($pagesView.Visibility -eq "Visible") {
        if ($script:SearchActive -and -not [string]::IsNullOrWhiteSpace($searchBox.Text)) {
            Show-GuiSearchResults -Query $searchBox.Text -Rerender
        }
        else {
            Show-GuiPage -Id $script:CurrentPage -Rerender
        }
    }
}

function Set-GuiThemePreference {
    # A escolha de Sobre o TechInfoCare > Aparência. Vale na hora e fica guardada nas preferências.
    param ([ValidateSet("System", "Light", "Dark")][string]$Value)

    # A opção que já está marcada não muda nada (nem refaz a página), como no Idioma.
    if ($Value -eq $script:ThemePreference) { return }

    # Sem conseguir guardar (o arquivo das preferências preso por outro programa ou ilegível), nada muda, como no Idioma:
    # aplicada só agora, a aparência voltaria à de antes na próxima vez que o TechInfoCare abrisse, sem nenhum aviso.
    if (-not (Set-WinForgeSetting -Name "Theme" -Value $Value)) {
        [void](Show-GuiMessage -Icon Warning -Title (Get-WinForgeText 'A aparência não foi guardada') -Text (Get-WinForgeText 'Tente de novo.'))
        return
    }

    $script:ThemePreference = $Value
    $script:AppearanceRefocus = $true

    if (-not (Update-GuiTheme) -and $pagesView.Visibility -eq "Visible" -and $script:CurrentPage -eq "app") {
        # O tema na tela continua o mesmo (por exemplo, "Automático" com o Windows no claro): só a opção marcada muda.
        Show-GuiPage -Id "app" -Rerender
    }

    # A página foi refeita: o foco do teclado volta para a opção escolhida, em vez de pular para o começo da janela.
    $script:AppearanceRefocus = $false

    if ($null -ne $script:AppearanceFocusTarget) {
        [void]$script:AppearanceFocusTarget.Focus()
        $script:AppearanceFocusTarget = $null
    }
}

function Set-GuiLanguagePreference {
    <#
    A escolha de Sobre o TechInfoCare > Idioma. Fica guardada e vale quando a janela abre de novo (os textos são montados ao
    abrir). Quando muda o idioma de verdade e nenhuma ação está rodando, oferece reabrir agora, na mesma página; com uma
    ação rodando, só avisa (reabrir no meio dela a interromperia).
    #>
    param ([ValidateSet("Auto", "pt", "en", "es")][string]$Value)

    if ($Value -eq $script:LanguagePreference) { return }

    if (-not (Set-WinForgeLanguagePreference -Language $Value)) {
        [void](Show-GuiMessage -Icon Warning -Title (Get-WinForgeText 'O idioma não foi guardado') -Text (Get-WinForgeText 'Tente de novo.'))
        return
    }

    $script:LanguagePreference = $Value
    $script:LanguageRefocus = $true
    if ($pagesView.Visibility -eq "Visible" -and $script:CurrentPage -eq "app") { Show-GuiPage -Id "app" -Rerender }
    $script:LanguageRefocus = $false

    if ($null -ne $script:LanguageFocusTarget) {
        [void]$script:LanguageFocusTarget.Focus()
        $script:LanguageFocusTarget = $null
    }

    # A escolha dá o idioma que já está na tela (Automático num Windows em português, por exemplo): nada a reabrir.
    if ((Get-WinForgeLanguageFor -Preference $Value) -eq (Get-WinForgeLanguage)) { return }

    if ($script:Running) {
        [void](Show-GuiMessage -Title (Get-WinForgeText 'O novo idioma vale quando o TechInfoCare abrir de novo') -Text (Get-WinForgeText 'Feche e abra o TechInfoCare depois que a ação terminar.'))
        return
    }

    $answer = Show-GuiMessage -Buttons YesNo -Icon Question -Default Yes -Title (Get-WinForgeText 'Reabrir o TechInfoCare agora?') -Text (Get-WinForgeText 'O novo idioma vale quando o TechInfoCare abrir de novo.') -YesText (Get-WinForgeText 'Reabrir') -NoText (Get-WinForgeText 'Agora não')
    if ($answer -ne "Yes") { return }

    # O idioma de um TECHINFOCARE_LANG herdado passaria na frente da escolha que a pessoa acabou de fazer.
    Remove-Item -Path Env:TECHINFOCARE_LANG -ErrorAction SilentlyContinue
    Remove-Item -Path Env:WINFORGE_LANG -ErrorAction SilentlyContinue

    if (Start-GuiRelaunch -Page "app" -Handover) {
        $script:ForceClose = $true
        $window.Close()
    }
    else {
        [void](Show-GuiMessage -Icon Warning -Title (Get-WinForgeText 'O TechInfoCare não foi reaberto') -Text (Get-WinForgeText 'Feche e abra de novo para ver o novo idioma.'))
    }
}

function Get-GuiIconDecoder {
    # Abre assets\TechInfoCare.ico com todos os tamanhos. O arquivo é lido para a memória (e não aberto por endereço) para
    # funcionar com qualquer caractere no caminho, como # e %. Devolve $null se não houver ícone ou se ele for inválido.
    try {
        $path = Get-WinForgeIconPath

        if ($null -eq $path) { return $null }

        $script:IconStream = New-Object System.IO.MemoryStream (, [System.IO.File]::ReadAllBytes($path))

        # BitmapDecoder.Create escolhe o decodificador certo (de ícone, neste caso) e mantém todos os tamanhos do arquivo.
        return [System.Windows.Media.Imaging.BitmapDecoder]::Create($script:IconStream, [System.Windows.Media.Imaging.BitmapCreateOptions]::PreservePixelFormat, [System.Windows.Media.Imaging.BitmapCacheOption]::OnLoad)
    }
    catch {
        return $null
    }
}

function Set-GuiFallbackWindowIcon {
    # Reserva para quando o .ico não está na pasta: o mesmo desenho de assets\TechInfoCare.svg (Get-WinForgeLogoDrawing),
    # reduzido da caixa de 1024 para 64 px.
    try {
        $logo = Get-WinForgeLogoDrawing
        $k = 64.0 / $logo.Box
        $tile = New-Object System.Windows.Rect ($logo.TileX * $k, $logo.TileX * $k, $logo.TileSize * $k, $logo.TileSize * $k)

        $visual = New-Object System.Windows.Media.DrawingVisual
        $context = $visual.RenderOpen()
        $context.DrawRoundedRectangle((New-GuiBrush $logo.TileColor), $null, $tile, $logo.TileRadius * $k, $logo.TileRadius * $k)
        $context.PushTransform((New-Object System.Windows.Media.MatrixTransform ($logo.Scale * $k, 0.0, 0.0, $logo.Scale * $k, $logo.OffsetX * $k, $logo.OffsetY * $k)))

        foreach ($part in $logo.Parts) {
            $context.DrawGeometry((New-GuiBrush $part.Color), $null, [System.Windows.Media.Geometry]::Parse($part.Data))
        }

        $context.Pop()
        $context.Close()

        $bitmap = New-Object System.Windows.Media.Imaging.RenderTargetBitmap (64, 64, 96, 96, [System.Windows.Media.PixelFormats]::Pbgra32)
        $bitmap.Render($visual)
        $bitmap.Freeze()
        $window.Icon = $bitmap
    }
    catch {
        Write-Verbose "Ícone da janela: $($_.Exception.Message)"
    }
}

function Set-GuiWindowIcon {
    $decoder = Get-GuiIconDecoder

    if ($null -ne $decoder -and $decoder.Frames.Count -gt 0) {
        try {
            # O WPF escolhe sozinho o tamanho certo do .ico para a barra de título, a barra de tarefas e o Alt+Tab. O
            # logotipo da barra lateral é desenhado pelo XAML, nas cores do tema.
            $window.Icon = $decoder.Frames[0]
            return
        }
        catch {
            # Cai na reserva abaixo.
        }
    }

    Set-GuiFallbackWindowIcon
}

function Set-GuiTaskbarProgress {
    # Mostra o andamento no botão da barra de tarefas, para acompanhar com a janela minimizada. Error (vermelho) e
    # Paused (amarelo) com a barra cheia servem de resultado enquanto a pessoa não volta à janela.
    param (
        [ValidateSet("None", "Indeterminate", "Normal", "Error", "Paused")]
        [string]$State,
        [double]$Value = 0
    )

    if ($null -eq $script:TaskbarInfo) { return }

    try {
        $script:TaskbarInfo.ProgressState = $State

        if ($State -in "Normal", "Error", "Paused") {
            # Os dois lados em double: com um 0 ou 1 inteiro, o PowerShell escolhe a versão para inteiros e a barra só
            # mostraria vazia ou cheia (45% viraria 0).
            $script:TaskbarInfo.ProgressValue = [Math]::Max([double]0, [Math]::Min([double]1, $Value))
        }
    }
    catch {
        # Cosmético.
    }
}

function Set-GuiTaskbarFlash {
    # Faz o botão da janela piscar na barra de tarefas até a pessoa voltar a ela (ou para de piscar). Cosmético.
    param ([bool]$On)

    try {
        $info = New-Object WinForge.NativeWindow+FlashInfo
        $info.cbSize = [uint32][System.Runtime.InteropServices.Marshal]::SizeOf([type][WinForge.NativeWindow+FlashInfo])
        $info.hwnd = (New-Object System.Windows.Interop.WindowInteropHelper $window).Handle
        $info.uCount = [uint32]0
        $info.dwTimeout = [uint32]0

        # 2 = botão da barra de tarefas; 12 = pisca até a janela ir para o primeiro plano. 0 = parar.
        $info.dwFlags = $(if ($On) { [uint32]14 } else { [uint32]0 })

        [void][WinForge.NativeWindow]::FlashWindowEx([ref]$info)
    }
    catch {
        # Cosmético.
    }
}
