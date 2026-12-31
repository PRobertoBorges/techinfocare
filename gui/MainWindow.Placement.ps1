# SPDX-License-Identifier: GPL-3.0-only
# Copyright (C) 2026 Guilherme Henn

# A janela na tela: o tamanho e a posição guardados (settings.json), a área útil dos monitores e o pedido de outra abertura
# do TechInfoCare, que traz esta janela para a frente.
#
# Uma parte do TechInfoCare.Gui.ps1, que a carrega: usa as variáveis dele (os elementos da janela e o estado).

function Get-GuiMonitorWorkArea {
    # As áreas úteis dos monitores de agora, em pontos da janela (Resolve-WinForgeWindowBounds escolhe uma). Sem a leitura do
    # Windows, o retângulo de todas as telas, como antes.
    try {
        $monitors = @(
            foreach ($monitor in [WinForge.NativeWindow]::GetMonitors()) {
                [PSCustomObject]@{
                    Left = $monitor[0]; Top = $monitor[1]; Right = $monitor[2]; Bottom = $monitor[3]
                    WorkLeft = $monitor[4]; WorkTop = $monitor[5]; WorkRight = $monitor[6]; WorkBottom = $monitor[7]
                    Primary = ($monitor[8] -eq 1)
                }
            }
        )

        $areas = @(ConvertTo-WinForgeDipWorkArea -Monitors $monitors -PrimaryDipWidth ([System.Windows.SystemParameters]::PrimaryScreenWidth))

        if ($areas.Count -gt 0) { return $areas }
    }
    catch {
        Write-Verbose "Monitores: $($_.Exception.Message)"
    }

    return @([PSCustomObject]@{
            Left   = [System.Windows.SystemParameters]::VirtualScreenLeft
            Top    = [System.Windows.SystemParameters]::VirtualScreenTop
            Width  = [System.Windows.SystemParameters]::VirtualScreenWidth
            Height = [System.Windows.SystemParameters]::VirtualScreenHeight
        })
}

function Restore-GuiWindowBounds {
    try {
        $bounds = Resolve-WinForgeWindowBounds -Saved (Get-WinForgeSetting -Name "Window") -WorkAreas @(Get-GuiMonitorWorkArea) -MinWidth $window.MinWidth -MinHeight $window.MinHeight

        if ($null -ne $bounds) {
            # Numa tela mais baixa (ou estreita) que o mínimo do XAML, o mínimo desce até a área útil, como na primeira
            # abertura (Limit-GuiWindowToWorkArea): sem isso, o WPF faria a janela passar da barra de tarefas.
            if ($bounds.MinWidth -lt $window.MinWidth) { $window.MinWidth = $bounds.MinWidth }
            if ($bounds.MinHeight -lt $window.MinHeight) { $window.MinHeight = $bounds.MinHeight }

            $window.WindowStartupLocation = "Manual"
            $window.Left = $bounds.Left
            $window.Top = $bounds.Top
            $window.Width = $bounds.Width
            $window.Height = $bounds.Height

            if ($bounds.Maximized) { $window.WindowState = "Maximized" }
        }
    }
    catch {
        Write-Verbose "Posição guardada: a janela abre centralizada: $($_.Exception.Message)"
    }
}

function Limit-GuiWindowToWorkArea {
    # A janela inteira cabe na área útil da tela (sem a barra de tarefas): num notebook de 1366 x 768, ou com a escala de
    # 125% ou 150%, o tamanho padrão passaria da borda de baixo e a barra de título sairia da tela. Só na primeira
    # abertura (sem posição guardada): da segunda em diante, Restore-GuiWindowBounds confere a posição e o tamanho
    # guardados contra a área útil do monitor em que a janela abre.
    if ($window.WindowStartupLocation -eq "Manual") { return }

    try {
        $work = [System.Windows.SystemParameters]::WorkArea

        if ($work.Width -le 0 -or $work.Height -le 0) { return }

        if ($work.Height -lt $window.MinHeight) { $window.MinHeight = [Math]::Floor($work.Height) }
        if ($work.Width -lt $window.MinWidth) { $window.MinWidth = [Math]::Floor($work.Width) }

        $window.Width = [Math]::Min([double]$window.Width, [double]$work.Width)
        $window.Height = [Math]::Min([double]$window.Height, [double]$work.Height)
    }
    catch {
        Write-Verbose "Medida da tela: fica o tamanho de sempre: $($_.Exception.Message)"
    }
}

function Save-GuiWindowBounds {
    try {
        # RestoreBounds vale também com a janela maximizada ou minimizada: guarda o tamanho "normal".
        $normal = $window.RestoreBounds

        if ($normal.Width -gt 0 -and $normal.Height -gt 0) {
            [void](Set-WinForgeSetting -Name "Window" -Value ([ordered]@{
                        Left      = [int]$normal.Left
                        Top       = [int]$normal.Top
                        Width     = [int]$normal.Width
                        Height    = [int]$normal.Height
                        Maximized = ($window.WindowState -eq "Maximized")
                    }))
        }
    }
    catch {
        Write-Verbose "Guardar a posição da janela: $($_.Exception.Message)"
    }
}

function Test-GuiRequestFromOtherFolder {
    # O pedido veio de uma abertura de outra pasta do TechInfoCare (outra identidade, Get-WinForgeAppId, que compara as pastas
    # do mesmo jeito em qualquer caminho)? Um pedido sem ela (de uma versão antiga) conta como desta pasta.
    param ([Parameter(Mandatory)]$Request)

    $app = [string]$Request.App
    if (-not $app) { return $false }

    try { return ($app -ne [string](Get-WinForgeAppId)) } catch { return $false }
}

function Show-GuiOtherFolderMessage {
    <#
    Outra pasta do TechInfoCare foi aberta (outra versão, extraída de outro zip) com esta janela aberta. Só uma janela do
    TechInfoCare abre por conta, e a abertura nova só traria esta para a frente: a pessoa veria esta versão achando que é a
    outra. A mensagem diz de que pasta é cada uma e oferece fechar esta, para abrir a outra de novo. O TechInfoCare não abre
    a outra sozinho: o pedido vem de um arquivo que qualquer programa da conta grava, e esta janela roda como Administrador.
    #>
    param ([Parameter(Mandatory)]$Request)

    $here = ""
    try { $here = [string](Get-WinForgeAppRoot) } catch { $here = "" }
    $there = $(if ([string]$Request.Root) { [string]$Request.Root } else { (Get-WinForgeText 'outra pasta') })

    $answer = Show-GuiMessage -Buttons YesNo -Icon Warning -Default No -Title (Get-WinForgeText 'Esta janela é de outra pasta do TechInfoCare') `
        -Text (Get-WinForgeText "Você abriu o TechInfoCare de:`n{0}`n`nEsta janela é de:`n{1}`n`nPara usar o que você abriu, feche esta janela e abra o TechInfoCare de novo." "$there" "$here") `
        -YesText (Get-WinForgeText 'Fechar esta janela') -NoText (Get-WinForgeText 'Continuar aqui')

    if ($answer -eq "Yes") { $window.Close() }
}

function Receive-GuiWindowRequest {
    <#
    Um pedido de outra abertura do TechInfoCare (Enter-WinForgeWindowLock), lido a cada meio segundo: a janela vem para a
    frente e, se o pedido trouxe uma ação do monitor na bandeja, ela roda. Um pedido de outra pasta do TechInfoCare (outra
    versão) não roda nada: a janela diz de que pasta é cada uma (Show-GuiOtherFolderMessage).
    #>
    $request = Receive-WinForgeWindowRequest
    if ($null -eq $request) { return }

    if ($window.WindowState -eq "Minimized") { $window.WindowState = "Normal" }
    [void]$window.Activate()
    $window.Topmost = $true
    $window.Topmost = $false
    if (-not $window.IsActive) { Set-GuiTaskbarFlash -On $true }

    if (Test-GuiRequestFromOtherFolder -Request $request) {
        # Sem outro pedido no meio da mensagem: o relógio volta quando ela fecha (e não volta se a janela fechou).
        $script:RequestTimer.Stop()

        try {
            Show-GuiOtherFolderMessage -Request $request
        }
        finally {
            if ($window.IsVisible) { $script:RequestTimer.Start() }
        }

        return
    }

    # Só as ações que o monitor na bandeja oferece: o pedido vem de um arquivo que qualquer programa desta conta grava
    # sem elevação, e a janela roda como Administrador.
    if ($request.Action -and $request.Action -in @(Get-WinForgeAgentActionIds)) {
        $item = Get-WinForgeNavItem -Id $request.Action
        if ($null -ne $item) { Invoke-GuiNavItem -Item $item }
    }
}
