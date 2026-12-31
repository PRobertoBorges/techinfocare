# SPDX-License-Identifier: GPL-3.0-only
# Copyright (C) 2026 Guilherme Henn

<#
.SYNOPSIS
    Monitor do TechInfoCare na bandeja do Windows (perto do relógio).

.DESCRIPTION
    Fica de olho no PC e mostra um aviso quando algo pede atenção (as conferências de Get-WinForgeAgentChecks): pouco
    espaço ou um disco que pode falhar, proteção desligada, reinício pendente, manutenção atrasada, Windows sem suporte,
    programas desatualizados, uma tela azul, o resultado do teste de memória e uma versão nova do TechInfoCare. Só lê; o menu
    do ícone abre o TechInfoCare para acelerar, limpar ou verificar o PC. Ligue e desligue em Sobre o TechInfoCare > Monitor na
    bandeja.
#>
[CmdletBinding()]
param (
    # Só roda com assinatura digital válida nesta cópia (ou TECHINFOCARE_REQUIRE_SIGNED=1).
    [switch]$RequireSigned
)

$ErrorActionPreference = "Continue"

# Só os módulos e os programas de Arquivos de Programas e do Windows, como no TechInfoCare.Gui.ps1 (lá está o porquê).
$env:PSModulePath = [IO.Path]::Combine([Environment]::GetFolderPath('ProgramFiles'), 'WindowsPowerShell', 'Modules') + [IO.Path]::PathSeparator + [IO.Path]::Combine($PSHOME, 'Modules')
if ([Environment]::SystemDirectory) { $env:PATH = [Environment]::SystemDirectory + [IO.Path]::PathSeparator + $env:PATH }

# As regras neutras de texto num Windows em turco ou em azerbaijano, como no TechInfoCare.Gui.ps1 (lá está o porquê).
if ('I'.ToLower() -cne 'i') {
    [System.Globalization.CultureInfo]::DefaultThreadCurrentCulture = [System.Globalization.CultureInfo]::InvariantCulture
    [System.Threading.Thread]::CurrentThread.CurrentCulture = [System.Globalization.CultureInfo]::InvariantCulture
}

# O monitor nunca roda como Administrador: com o UAC ligado, um monitor elevado (aberto de uma janela elevada sem passar
# pelo Explorador) fecha na hora, e quem o abriu diz que ele abre com o Windows. Com o UAC desligado, toda conta de
# Administrador já roda assim, e não há como abrir sem a elevação.
try {
    $principal = New-Object Security.Principal.WindowsPrincipal ([Security.Principal.WindowsIdentity]::GetCurrent())
    $lua = (Get-ItemProperty -LiteralPath "HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System" -Name "EnableLUA" -ErrorAction Stop).EnableLUA

    if ([int]$lua -ne 0 -and $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
        exit 0
    }
}
catch {
    Write-Verbose "Monitor: $($_.Exception.Message)"
}

# Uma troca de arquivos que parou no meio deixou arquivos das duas versões: o monitor não abre com eles. Depois de
# reinstalar pelo TechInfoCare-Setup.cmd de uma cópia completa, ele volta a abrir com o Windows.
if ([System.IO.File]::Exists([System.IO.Path]::Combine($PSScriptRoot, "TechInfoCare.troca.json"))) { exit 0 }

# Uma cópia só por sessão do Windows.
$createdNew = $false
$script:Mutex = New-Object System.Threading.Mutex($true, "Local\TechInfoCare.Agent", [ref]$createdNew)

if (-not $createdNew) {
    exit 0
}

Add-Type -AssemblyName System.Windows.Forms, System.Drawing

$moduleRoot = Join-Path $PSScriptRoot "modules"

try {
    $manifest = Import-PowerShellDataFile -LiteralPath (Join-Path $moduleRoot "Modules.psd1") -ErrorAction Stop
    $script:AgentModules = @($manifest.Common)

    foreach ($name in $script:AgentModules) {
        $modulePath = Join-Path $moduleRoot "$name.psm1"

        try {
            Import-Module -Name $modulePath -Force -DisableNameChecking -Global -ErrorAction Stop
        }
        catch {
            Import-Module -Name ([System.Management.Automation.WildcardPattern]::Escape($modulePath)) -Force -DisableNameChecking -Global -ErrorAction Stop
        }
    }
}
catch {
    $script:Mutex.ReleaseMutex()
    exit 1
}

# Perfil Servidor: o monitor fica desligado e nem abre, mesmo com a entrada em Run de antes.
[void](Initialize-WinForgeProfile)
if (Test-WinForgeServerProfile) {
    Write-WinForgeProfileLog -Message "MONITOR-RECUSADO perfil=Servidor"
    $script:Mutex.ReleaseMutex()
    exit 0
}

# Lançamento e confiança: sem assinatura válida com -RequireSigned, ou com arquivo crítico alterado, o monitor não
# abre (o registro fica em logs\confianca.log; o aviso único é da janela/console, não do monitor).
try {
    Assert-WinForgeTrust -Root $PSScriptRoot -ScriptPath $PSCommandPath -RequireSigned:$RequireSigned
    [void](Get-WinForgeUnsignedNotice -ScriptPath $PSCommandPath -Surface Agent)
}
catch {
    $script:Mutex.ReleaseMutex()
    exit 1
}

$script:StopSignal = New-Object System.Threading.EventWaitHandle($false, [System.Threading.EventResetMode]::AutoReset, (Get-WinForgeAgentStopEventName))
# Sem o estado guardado, é a primeira vez que o monitor abre neste usuário: um balão diz que ele está ali.
$script:FirstRun = -not (Test-Path -LiteralPath (Get-WinForgeAgentStatePath) -PathType Leaf)
$script:State = Read-WinForgeAgentState
$script:Alerts = @{}
# O que o clique no último balão abre (o Id de uma ação, "" = só a janela). $null: o balão só informa, e o clique não
# abre nada (sem isto, clicar no balão da pausa ou da pasta apagada repetiria o aviso anterior).
$script:LastAction = $null
$script:Worker = $null
$script:WorkerHandle = $null
$script:WorkerIds = @()
$script:WorkerStarted = [datetime]::MinValue
# O que falta ler desde que ele abriu: enquanto houver algo aqui, o ícone não diz "nada pedindo atenção".
$script:Pending = @(Get-WinForgeAgentDueChecks -State $script:State | ForEach-Object { $_.Id })
$script:FirstReading = ($script:Pending.Count -eq 0)
$script:StateDirty = $false
$script:Closing = $false

# Uma leitura em segundo plano que passa disso (um winget travado, por exemplo) é abandonada: as outras conferências não
# podem ficar esperando por ela.
$script:WorkerTimeout = [TimeSpan]::FromMinutes(5)

# As leituras abandonadas, à espera de terminar de parar para serem descartadas (Clear-AgentAbandonedWorkers).
$script:AbandonedWorkers = New-Object System.Collections.ArrayList


function Open-AgentWindow {
    # Abre a janela do TechInfoCare, opcionalmente já rodando uma ação (Id da navegação).
    param ([string]$Action = "")

    $gui = Join-Path $PSScriptRoot "TechInfoCare.Gui.ps1"

    if (-not (Test-Path -LiteralPath $gui -PathType Leaf)) {
        $script:LastAction = $null
        $script:Notify.ShowBalloonTip(8000, (Get-WinForgeText 'A pasta do TechInfoCare não está mais aqui'), (Get-WinForgeText 'Ela mudou de lugar ou foi apagada. Abra o TechInfoCare na pasta nova e ligue o monitor de novo.'), [System.Windows.Forms.ToolTipIcon]::Warning)
        return
    }

    $arguments = Get-WinForgeLaunchArguments -ScriptPath $gui -STA -Hidden
    if ($Action) { $arguments += " -Action $Action" }

    try {
        Start-Process -FilePath (Get-WinForgePowerShellPath) -ArgumentList $arguments -WindowStyle Hidden -ErrorAction Stop
    }
    catch {
        # O clique neste balão não pode repetir o aviso anterior.
        $script:LastAction = $null
        $script:Notify.ShowBalloonTip(5000, (Get-WinForgeText 'O TechInfoCare não abriu'), (Get-WinForgeText 'O Windows não deixou abri-lo agora. Tente de novo pelo atalho do TechInfoCare.'), [System.Windows.Forms.ToolTipIcon]::Error)
    }
}


function Get-AgentAlertIcon {
    # O ícone da bandeja com um ponto âmbar no canto: algo pede atenção. O ponto tem uma folga transparente em volta, para
    # não encostar no desenho. Feito uma vez, ao abrir; sem conseguir desenhar, fica o ícone comum.
    param ([Parameter(Mandatory)]$Icon)

    $graphics = $null

    try {
        $bitmap = $Icon.ToBitmap()
        $size = [int]$bitmap.Width
        $dot = [int][Math]::Round($size * 0.44)
        $gap = [int][Math]::Max(1, [Math]::Round($size / 16.0))

        $graphics = [System.Drawing.Graphics]::FromImage($bitmap)
        $graphics.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
        $graphics.CompositingMode = [System.Drawing.Drawing2D.CompositingMode]::SourceCopy
        $graphics.FillEllipse([System.Drawing.Brushes]::Transparent, $size - $dot - $gap, $size - $dot - $gap, $dot + (2 * $gap), $dot + (2 * $gap))
        $graphics.CompositingMode = [System.Drawing.Drawing2D.CompositingMode]::SourceOver
        $amber = New-Object System.Drawing.SolidBrush ([System.Drawing.ColorTranslator]::FromHtml("#FFB900"))
        $graphics.FillEllipse($amber, $size - $dot, $size - $dot, $dot - 1, $dot - 1)
        $amber.Dispose()

        return [System.Drawing.Icon]::FromHandle($bitmap.GetHicon())
    }
    catch {
        Write-Verbose "Monitor: $($_.Exception.Message)"
        return $Icon
    }
    finally {
        if ($null -ne $graphics) { $graphics.Dispose() }
    }
}


function Sync-AgentIcon {
    # O ícone acompanha o estado (Get-WinForgeAgentIconState): o aviso do Windows some em segundos, e o ponto continua ali
    # até o problema passar. Só troca quando muda.
    $state = Get-WinForgeAgentIconState -Alerts @($script:Alerts.Values) -Paused (Test-WinForgeAgentPaused)
    if ($state -eq $script:IconState) { return }

    $script:IconState = $state
    $script:Notify.Icon = $(if ($state -eq "Alert") { $script:AlertIcon } else { $script:NormalIcon })
}


function Update-AgentTooltip {
    # O texto ao passar o mouse (até 63 caracteres; o texto vem de Get-WinForgeAgentTooltip) e o ícone, que mudam juntos.
    Sync-AgentIcon
    $script:Notify.Text = Get-WinForgeAgentTooltip -Alerts @($script:Alerts.Values) -FirstReading $script:FirstReading -PausedUntil (Get-WinForgeAgentPausedUntil)
}


function Switch-AgentPause {
    # Pausar avisos por 24 horas / Retomar os avisos (menu do ícone). A pausa ganha um balão com até quando ela vai.
    if (Test-WinForgeAgentPaused) {
        Set-WinForgeAgentPause -Hours 0
    }
    else {
        Set-WinForgeAgentPause -Hours 24
        $until = Get-WinForgeAgentPausedUntil

        if ($null -ne $until) {
            $script:LastAction = $null
            $script:Notify.ShowBalloonTip(8000, (Get-WinForgeText 'Avisos pausados'), (Get-WinForgeAgentPauseNotice -Until $until), [System.Windows.Forms.ToolTipIcon]::Info)
        }
    }

    Update-AgentTooltip
}


function Show-AgentAlerts {
    <#
    Mostra no máximo um balão por volta (a cada 15 segundos), o mais grave primeiro: vários de uma vez se atropelariam, e o
    clique num balão antigo abriria a tela do último. Os outros avisos abertos saem nas voltas seguintes. Clicar no balão
    abre a tela do aviso que ele mostra. Um aviso só aparece com uma leitura recente (Test-WinForgeAgentAlertStale): a hora
    de repetir, ou o fim da pausa, chega entre duas leituras, e o problema pode já ter passado. Ele é lido de novo antes, e
    espera essa leitura.
    #>
    $now = Get-Date
    $active = @($script:Alerts.Values | Sort-Object @{ Expression = { if ($_.Level -eq "Warning") { 0 } else { 1 } } })
    $due = @(Select-WinForgeAgentAlerts -Alerts $active -State $script:State -Now $now -Paused (Test-WinForgeAgentPaused -Now $now))
    $stale = @($due | Where-Object { Test-WinForgeAgentAlertStale -Id $_.Id -State $script:State -Now $now } | ForEach-Object { $_.Id })

    foreach ($id in $stale) { $script:State.Checked.Remove($id) }
    $due = @($due | Where-Object { $stale -notcontains $_.Id })

    if ($due.Count -gt 0) {
        $alert = $due[0]
        $script:State.Shown[$alert.Id] = $now
        $script:StateDirty = $true
        $script:LastAction = [string]$alert.Action
        $icon = $(if ($alert.Level -eq "Warning") { [System.Windows.Forms.ToolTipIcon]::Warning } else { [System.Windows.Forms.ToolTipIcon]::Info })
        $script:Notify.ShowBalloonTip(10000, $alert.Title, $alert.Text, $icon)
        Save-WinForgeAgentAlertSeen -Alert $alert
    }

    if ($script:StateDirty) {
        Save-WinForgeAgentState -State $script:State
        $script:StateDirty = $false
    }
}


function Stop-AgentIfFolderGone {
    <#
    A pasta do TechInfoCare mudou de lugar ou foi apagada com o monitor aberto: tira a entrada de início que aponta para este
    script (ela só falharia a cada entrada no Windows), avisa e fecha alguns segundos depois (fechar na hora tiraria o
    ícone, e o aviso com ele). Uma entrada que já aponta para outra pasta (o monitor ligado de novo pela pasta nova) fica
    como está. Devolve se vai fechar.
    #>
    if (Test-Path -LiteralPath $PSCommandPath -PathType Leaf) { return $false }

    $script:Closing = $true

    try {
        [void](Remove-WinForgeAgentStaleEntry -ScriptPath $PSCommandPath)
    }
    catch {
        Write-Verbose "Monitor: $($_.Exception.Message)"
    }

    $script:LastAction = $null
    $script:Notify.ShowBalloonTip(8000, (Get-WinForgeText 'O monitor vai fechar'), (Get-WinForgeText 'A pasta do TechInfoCare mudou de lugar ou foi apagada. Abra o TechInfoCare na pasta nova e ligue o monitor de novo.'), [System.Windows.Forms.ToolTipIcon]::Warning)

    $script:ExitTimer = New-Object System.Windows.Forms.Timer
    $script:ExitTimer.Interval = 8000
    $script:ExitTimer.Add_Tick({ $script:ExitTimer.Stop(); [System.Windows.Forms.Application]::Exit() })
    $script:ExitTimer.Start()

    return $true
}


function Set-AgentReadings {
    # Guarda o resultado das conferências: um aviso aberto fica na lista (o texto do ícone conta), um "tudo bem" o tira.
    param (
        [string[]]$Checked = @(),
        [object[]]$Alerts = @()
    )

    $now = Get-Date

    foreach ($id in $Checked) {
        $script:State.Checked[$id] = $now
        $script:Alerts.Remove($id)
        $script:StateDirty = $true
    }

    foreach ($alert in @($Alerts | Where-Object { $null -ne $_ })) { $script:Alerts[$alert.Id] = $alert }

    $script:State.Open = @($script:Alerts.Keys)
    $script:Pending = @($script:Pending | Where-Object { $Checked -notcontains $_ })
    $script:FirstReading = ($script:Pending.Count -eq 0)
    Update-AgentTooltip
}


function Start-AgentHeavyChecks {
    # As leituras demoradas (proteção, winget, dados online) rodam em outro runspace: o menu do ícone continua respondendo.
    param ([string[]]$Ids)

    $shell = [powershell]::Create()
    [void]$shell.AddScript({
            param ($ModuleRoot, $Modules, $Ids)

            foreach ($name in $Modules) {
                $modulePath = Join-Path $ModuleRoot "$name.psm1"

                # Numa pasta com colchetes no nome, o Windows PowerShell 5.1 lê o caminho como curinga (como no início).
                try {
                    Import-Module -Name $modulePath -Force -DisableNameChecking -Global -ErrorAction Stop
                }
                catch {
                    Import-Module -Name ([System.Management.Automation.WildcardPattern]::Escape($modulePath)) -Force -DisableNameChecking -Global -ErrorAction Stop
                }
            }

            [PSCustomObject]@{ Checked = @($Ids); Alerts = @(foreach ($id in $Ids) { Get-WinForgeAgentReading -Id $id }) }
        })
    [void]$shell.AddArgument($moduleRoot)
    [void]$shell.AddArgument($script:AgentModules)
    [void]$shell.AddArgument($Ids)

    $script:Worker = $shell
    $script:WorkerIds = @($Ids)
    $script:WorkerStarted = Get-Date
    $script:WorkerHandle = $shell.BeginInvoke()
}


function Stop-AgentHeavyChecks {
    # Abandona a leitura em segundo plano e conta as conferências dela como feitas: a próxima tentativa só vem no
    # intervalo normal de cada uma, em vez de a cada volta do relógio. Sem esperar por ela: o Dispose de uma leitura
    # presa (uma consulta do Windows que não responde) travaria o ícone na bandeja; ela é descartada depois de parar.
    try { [void]$script:Worker.BeginStop($null, $null) } catch { Write-Verbose "Monitor: $($_.Exception.Message)" }
    [void]$script:AbandonedWorkers.Add($script:Worker)

    $ids = @($script:WorkerIds)
    $script:Worker = $null
    $script:WorkerHandle = $null
    $script:WorkerIds = @()

    Set-AgentReadings -Checked $ids -Alerts @()
}


function Clear-AgentAbandonedWorkers {
    # Descarta as leituras abandonadas que já terminaram de parar.
    foreach ($shell in @($script:AbandonedWorkers)) {
        if ([string]$shell.InvocationStateInfo.State -notin @("Stopped", "Completed", "Failed")) { continue }

        try { $shell.Dispose() } catch { Write-Verbose "Monitor: $($_.Exception.Message)" }
        [void]$script:AbandonedWorkers.Remove($shell)
    }
}


function Invoke-AgentTick {
    Clear-AgentAbandonedWorkers

    if ($script:StopSignal.WaitOne(0)) {
        [System.Windows.Forms.Application]::Exit()
        return
    }

    if ($script:Closing -or (Stop-AgentIfFolderGone)) { return }

    # Uma leitura em segundo plano terminou: os avisos dela entram agora. Se ela falhou (ou não trouxe nada), as
    # conferências contam como feitas mesmo assim: tentar de novo a cada volta só repetiria a falha.
    if ($null -ne $script:WorkerHandle -and $script:WorkerHandle.IsCompleted) {
        $output = $null

        try {
            $output = @($script:Worker.EndInvoke($script:WorkerHandle)) | Select-Object -Last 1
        }
        catch {
            Write-Verbose "Leitura em segundo plano falhou: $($_.Exception.Message)"
        }
        finally {
            $script:Worker.Dispose()
            $script:Worker = $null
            $script:WorkerHandle = $null
        }

        if ($null -ne $output) { Set-AgentReadings -Checked @($output.Checked) -Alerts @($output.Alerts) } else { Set-AgentReadings -Checked $script:WorkerIds -Alerts @() }
        $script:WorkerIds = @()
    }
    elseif ($null -ne $script:Worker -and ((Get-Date) - $script:WorkerStarted) -gt $script:WorkerTimeout) {
        Stop-AgentHeavyChecks
    }

    $due = @(Get-WinForgeAgentDueChecks -State $script:State)
    $light = @($due | Where-Object { -not $_.Heavy } | ForEach-Object { $_.Id })
    $heavy = @($due | Where-Object { $_.Heavy } | ForEach-Object { $_.Id })

    if ($light.Count -gt 0) {
        Set-AgentReadings -Checked $light -Alerts @(foreach ($id in $light) { Get-WinForgeAgentReading -Id $id })
    }

    if ($heavy.Count -gt 0 -and $null -eq $script:Worker) {
        Start-AgentHeavyChecks -Ids $heavy
    }

    Show-AgentAlerts

    # O texto do ícone acompanha o relógio: uma pausa que terminou deixa de aparecer sem esperar outra leitura.
    Update-AgentTooltip
}


# --- Ícone e menu ------------------------------------------------------------------------------------------
$script:Notify = New-Object System.Windows.Forms.NotifyIcon
$iconPath = Get-WinForgeIconPath -Root $PSScriptRoot
# O desenho do tamanho pequeno do Windows (16 a 100%, 20 ou 24 com a tela ampliada), que o .ico já tem: sem o tamanho, o
# Windows reduziria o de 32 para a bandeja, e o ícone sairia borrado.
$script:NormalIcon = $(if ($iconPath) { New-Object System.Drawing.Icon($iconPath, [System.Windows.Forms.SystemInformation]::SmallIconSize) } else { [System.Drawing.SystemIcons]::Application })
$script:AlertIcon = Get-AgentAlertIcon -Icon $script:NormalIcon
$script:IconState = "Normal"
$script:Notify.Icon = $script:NormalIcon
$script:Notify.Text = "TechInfoCare"

$script:Menu = New-Object System.Windows.Forms.ContextMenuStrip
$script:BoldFont = $null
$script:WarningImage = $null
try { $script:WarningImage = [System.Drawing.SystemIcons]::Warning.ToBitmap() } catch { Write-Verbose "Monitor: $($_.Exception.Message)" }


function Add-AgentMenuItem {
    # Um item do menu do ícone. Sem -OnClick, o clique abre a janela do TechInfoCare com a ação -Action ("" = só a janela).
    param (
        [string]$Text,
        [string]$Action = "",
        [string]$Hint = "",
        [switch]$Bold,
        [switch]$Disabled,
        $Image = $null,
        [scriptblock]$OnClick = $null
    )

    $item = New-Object System.Windows.Forms.ToolStripMenuItem($Text)
    $item.Tag = $Action

    if ($Bold) {
        if ($null -eq $script:BoldFont) { $script:BoldFont = New-Object System.Drawing.Font($item.Font, [System.Drawing.FontStyle]::Bold) }
        $item.Font = $script:BoldFont
    }

    if ($Hint) { $item.ToolTipText = $Hint }
    if ($Disabled) { $item.Enabled = $false }
    if ($null -ne $Image) { $item.Image = $Image }

    if ($null -ne $OnClick) { $item.Add_Click($OnClick) }
    else { $item.Add_Click({ param ($sender, $eventArgs) Open-AgentWindow -Action ([string]$sender.Tag) }) }

    [void]$script:Menu.Items.Add($item)
}


function Update-AgentMenu {
    <#
    Monta o menu do ícone de novo a cada vez que ele abre: Abrir o TechInfoCare; um item por aviso aberto (o mais grave
    primeiro, com o ícone de alerta), que abre a tela que resolve, ou "Nada pedindo atenção"; Verificar o PC, Acelerar
    agora e Limpeza rápida; pausar ou retomar; Configurar o monitor; e fechar, dizendo até quando.
    #>
    $old = @($script:Menu.Items)
    $script:Menu.Items.Clear()
    foreach ($entry in $old) { $entry.Dispose() }

    Add-AgentMenuItem -Text (Get-WinForgeText 'Abrir o TechInfoCare') -Bold

    $alerts = @(Get-WinForgeAgentSortedAlerts -Alerts @($script:Alerts.Values))

    if ($alerts.Count -eq 0) {
        Add-AgentMenuItem -Text $(if ($script:FirstReading) { (Get-WinForgeText 'Nada pedindo atenção') } else { (Get-WinForgeText 'Conferindo o PC...') }) -Disabled
    }
    else {
        foreach ($alert in $alerts) {
            Add-AgentMenuItem -Text ([string]$alert.Title) -Action ([string]$alert.Action) -Hint ([string]$alert.Text) -Image $(if ($alert.Level -eq "Warning") { $script:WarningImage } else { $null })
        }
    }

    [void]$script:Menu.Items.Add((New-Object System.Windows.Forms.ToolStripSeparator))
    Add-AgentMenuItem -Text (Get-WinForgeText 'Verificar o PC') -Action "maintenance.checkup"
    Add-AgentMenuItem -Text (Get-WinForgeText 'Acelerar agora') -Action "performance.boost"
    Add-AgentMenuItem -Text (Get-WinForgeText 'Limpeza rápida') -Action "cleanup.quick"
    [void]$script:Menu.Items.Add((New-Object System.Windows.Forms.ToolStripSeparator))

    Add-AgentMenuItem -Text $(if (Test-WinForgeAgentPaused) { (Get-WinForgeText 'Retomar os avisos') } else { (Get-WinForgeText 'Pausar avisos por 24 horas') }) -OnClick { Switch-AgentPause }
    Add-AgentMenuItem -Text (Get-WinForgeText 'Configurar o monitor...') -Action "app.monitor"

    # Fechar só vale até a próxima entrada no Windows quando o monitor está ligado para abrir com ele.
    $enabled = $false
    try { $enabled = Test-WinForgeAgentEnabled } catch { Write-Verbose "Monitor: $($_.Exception.Message)" }

    Add-AgentMenuItem -Text $(if ($enabled) { (Get-WinForgeText 'Fechar até a próxima entrada no Windows') } else { (Get-WinForgeText 'Fechar o monitor') }) -OnClick { [System.Windows.Forms.Application]::Exit() }
}


Update-AgentMenu

$script:Menu.Add_Opening({
        param ($sender, $eventArgs)

        try { Update-AgentMenu } catch { Write-Verbose "Monitor: $($_.Exception.Message)" }

        # Um menu que estava vazio chega aqui com Cancel ligado; montado agora, ele abre.
        $eventArgs.Cancel = $false
    })

$script:Notify.ContextMenuStrip = $script:Menu
$script:Notify.Add_MouseClick({
        param ($sender, $eventArgs)
        if ($eventArgs.Button -eq [System.Windows.Forms.MouseButtons]::Left) { Open-AgentWindow }
    })
$script:Notify.Add_BalloonTipClicked({
        if ($null -ne $script:LastAction) { Open-AgentWindow -Action $script:LastAction }
    })
$script:Notify.Visible = $true
Update-AgentTooltip

# A primeira vez: o ícone costuma ir para a área dos ocultos, e o monitor ficaria calado até algo pedir atenção.
if ($script:FirstRun) {
    $script:LastAction = $null
    $script:Notify.ShowBalloonTip(10000, (Get-WinForgeText 'Monitor do TechInfoCare ligado'), (Get-WinForgeText 'O TechInfoCare vai avisar aqui quando algo pedir atenção. Clique com o botão direito no ícone para ver as opções.'), [System.Windows.Forms.ToolTipIcon]::Info)
    Save-WinForgeAgentState -State $script:State
}

# A primeira leitura espera um pouco (o Windows acabou de entrar); depois, uma volta a cada 15 segundos (cada
# conferência só roda quando chega a hora dela; a volta curta é para o pedido de fechar ser atendido logo).
$timer = New-Object System.Windows.Forms.Timer
$timer.Interval = 90000
$timer.Add_Tick({
        $timer.Interval = 15000

        try { Invoke-AgentTick } catch { Write-Verbose "Monitor: $($_.Exception.Message)" }
    })
$timer.Start()

# O pedido de fechar (Sobre o TechInfoCare > Monitor na bandeja > Desligar) é atendido em meio segundo, a tempo de o monitor
# sair sozinho, guardar o estado e tirar o ícone, antes de quem pediu desistir de esperar e encerrar o processo.
$stopTimer = New-Object System.Windows.Forms.Timer
$stopTimer.Interval = 500
$stopTimer.Add_Tick({
        if ($script:StopSignal.WaitOne(0)) { [System.Windows.Forms.Application]::Exit() }
    })
$stopTimer.Start()

try {
    [System.Windows.Forms.Application]::Run()
}
finally {
    $stopTimer.Stop()
    $timer.Stop()
    $script:Notify.Visible = $false
    $script:Notify.Dispose()
    if ($null -ne $script:Worker) { try { Add-WinForgeStuckTask -Shell $script:Worker; [void]$script:Worker.BeginStop($null, $null) } catch { Write-Verbose "Monitor: $($_.Exception.Message)" } }
    $script:StopSignal.Dispose()
    $script:Mutex.ReleaseMutex()
    $script:Mutex.Dispose()
}

Stop-WinForgeStuckProcess
