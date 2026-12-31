# SPDX-License-Identifier: GPL-3.0-only
# Copyright (C) 2026 Guilherme Henn

#requires -Version 5.1

<#
.SYNOPSIS
    Instala, atualiza ou desinstala o TechInfoCare a partir de uma cópia local.

.DESCRIPTION
    Aberto pelo TechInfoCare-Setup.cmd, na pasta extraída do zip: instala o TechInfoCare em Arquivos de Programas, com o atalho no
    Menu Iniciar e a entrada em Aplicativos instalados (de onde ele se desinstala). Com o TechInfoCare já instalado, atualiza
    a mesma pasta a partir desta cópia local, guardando os arquivos anteriores para voltar ao que era se algo falhar.
    Aberto da pasta instalada, oferece desinstalar. Tudo numa janela (modules\SetupWindow.psm1 e gui\SetupWindow.xaml);
    sem ela, no console. Não baixa nada da internet e não tem modo de atualização automática (TechInfoCare 4, Fase 2,
    lote 1): versão nova entra abrindo o TechInfoCare-Setup.cmd da pasta dela.

.PARAMETER Uninstall
    Desinstala o TechInfoCare (é o que Configurações > Aplicativos roda).

.PARAMETER Target
    A pasta do TechInfoCare. Ao instalar, o padrão é a pasta já instalada ou, sem ela, Arquivos de Programas\TechInfoCare.

.PARAMETER NoWindow
    Sem a janela: instala, atualiza ou desinstala no console, com as perguntas de sim ou não. É também o caminho quando a
    janela não abre (sem o WPF, por exemplo).
#>
[CmdletBinding()]
param (
    [switch]$Uninstall,

    [string]$Target = "",

    [switch]$Relaunched,

    [switch]$FromTemp,

    [switch]$NoWindow,

    # Só roda com assinatura digital válida nesta cópia (ou TECHINFOCARE_REQUIRE_SIGNED=1). Sem assinatura, recusa
    # com mensagem clara antes de instalar qualquer arquivo.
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

# --- Módulos -------------------------------------------------------------------------------------------
$moduleRoot = Join-Path $PSScriptRoot "modules"

try {
    $manifest = Import-PowerShellDataFile -LiteralPath (Join-Path $moduleRoot "Modules.psd1") -ErrorAction Stop

    foreach ($name in @($manifest.Common)) {
        $modulePath = Join-Path $moduleRoot "$name.psm1"

        try {
            Import-Module -Name $modulePath -Force -DisableNameChecking -Global -ErrorAction Stop
        }
        catch {
            # Caminhos com colchetes são lidos como curinga pelo Import-Module; escapar resolve.
            Import-Module -Name ([System.Management.Automation.WildcardPattern]::Escape($modulePath)) -Force -DisableNameChecking -Global -ErrorAction Stop
        }
    }
}
catch {
    # Ainda sem os textos traduzidos: o aviso sai nos três idiomas do TechInfoCare.
    Write-Host ""
    Write-Host "  Faltam arquivos do TechInfoCare nesta pasta. Extraia o TechInfoCare.zip inteiro (Extrair tudo) e abra o"
    Write-Host "  TechInfoCare-Setup.cmd da pasta nova."
    Write-Host ""
    Write-Host "  Some TechInfoCare files are missing from this folder. Extract the whole TechInfoCare.zip (Extract all) and"
    Write-Host "  open TechInfoCare-Setup.cmd from the new folder."
    Write-Host ""
    Write-Host "  Faltan archivos de TechInfoCare en esta carpeta. Extrae todo el TechInfoCare.zip (Extraer todo) y abre"
    Write-Host "  TechInfoCare-Setup.cmd en la carpeta nueva."
    Write-Host ""
    [void](Read-Host "  Enter")

    exit 1
}

# Lançamento e confiança: -RequireSigned sem assinatura válida recusa, e arquivo crítico alterado/faltando contra o
# MANIFEST.sha256 desta cópia recusa antes de instalar. A conferência inteira da cópia nova é do Install.psm1, antes
# de copiar. Sem manifesto (clone de desenvolvimento), segue com aviso no log.
try {
    Assert-WinForgeTrust -Root $PSScriptRoot -ScriptPath $PSCommandPath -RequireSigned:$RequireSigned
    [void](Get-WinForgeUnsignedNotice -ScriptPath $PSCommandPath -Surface Setup)
}
catch {
    Write-Host ""
    Write-Host "  $($_.Exception.Message)" -ForegroundColor Red
    # Na reabertura escondida para a janela, ninguém veria a pausa: o registro em logs\confianca.log é o aviso.
    if (-not ($Relaunched -and -not $NoWindow)) { [void](Read-Host "  Enter") }
    exit 1
}

# Num Windows de 64 bits, o instalador roda no PowerShell de 64 bits. Aberto por um programa de 32 bits (um desinstalador
# de outro fabricante, por exemplo), ele leria a parte de 32 bits do registro e de Arquivos de Programas: não acharia a
# entrada em Aplicativos instalados, e a desinstalação a deixaria para trás. O mesmo pedido segue no de 64 bits
# (Get-WinForgeNativePowerShellPath), no mesmo console, e o código de saída volta a quem abriu.
$native = Get-WinForgeNativePowerShellPath

if ($native) {
    $forward = Get-WinForgeLaunchArguments -ScriptPath $PSCommandPath

    foreach ($name in @($PSBoundParameters.Keys)) {
        $value = $PSBoundParameters[$name]

        if ($value -is [System.Management.Automation.SwitchParameter]) { if ($value.IsPresent) { $forward += " -$name" } }
        elseif (-not [string]::IsNullOrEmpty([string]$value)) { $forward += " -$name $(ConvertTo-WinForgeCommandLineArgument -Value ([string]$value))" }
    }

    try {
        $process = Start-Process -FilePath $native -ArgumentList $forward -NoNewWindow -Wait -PassThru -ErrorAction Stop
        exit $process.ExitCode
    }
    catch {
        # Sem o de 64 bits, segue neste, como antes.
        Write-Verbose "PowerShell de 64 bits: $($_.Exception.Message)"
    }
}

Set-WinForgeConsoleEncoding

# A janela do instalador (o grupo Setup de modules\Modules.psd1). Opcional: sem ela, o console.
$script:WindowModules = $false

if (-not $NoWindow) {
    try {
        foreach ($name in @($manifest.Setup)) {
            $modulePath = Join-Path $moduleRoot "$name.psm1"

            try {
                Import-Module -Name $modulePath -Force -DisableNameChecking -Global -ErrorAction Stop
            }
            catch {
                Import-Module -Name ([System.Management.Automation.WildcardPattern]::Escape($modulePath)) -Force -DisableNameChecking -Global -ErrorAction Stop
            }
        }

        $script:WindowModules = (@($manifest.Setup).Count -gt 0)
    }
    catch {
        Write-Verbose "Janela do instalador: $($_.Exception.Message)"
    }
}


# Sem console à vista (a execução elevada que só mostra a janela), o log da sessão é o único registro do que aconteceu:
# os motivos que os módulos dão em Write-Verbose vão para ele também. No console à vista, eles ficam de fora, como no
# resto do TechInfoCare.
function Enable-WinForgeSetupDetailLog {
    Set-Variable -Name VerbosePreference -Value "Continue" -Scope Global
}


# --- A janela -------------------------------------------------------------------------------------------
$script:Ui = $null

function Get-WinForgeSetupWindowFile {
    # O arquivo da janela (gui\SetupWindow.xaml) e o ícone (assets\TechInfoCare.ico) desta pasta.
    param ([ValidateSet("Xaml", "Icon")][string]$Kind = "Xaml")

    if ($Kind -eq "Icon") { return (Join-Path (Join-Path $PSScriptRoot "assets") "TechInfoCare.ico") }

    return (Join-Path (Join-Path $PSScriptRoot "gui") "SetupWindow.xaml")
}


function Open-WinForgeSetupWindow {
    <#
    Abre a janela do instalador com a primeira tela e devolve se abriu. Screen: o bloco que monta a tela (as telas são
    do módulo da janela, que pode não estar carregado). Sem a janela (-NoWindow, sem os módulos dela, sem o WPF), $false:
    o instalador segue no console.
    #>
    param ([Parameter(Mandatory)][scriptblock]$Screen)

    if (-not $script:WindowModules) { return $false }

    $script:Ui = Start-WinForgeSetupWindow -XamlPath (Get-WinForgeSetupWindowFile -Kind Xaml) -IconPath (Get-WinForgeSetupWindowFile -Kind Icon) -Screen (& $Screen)

    # O motivo vai sempre para o log da sessão: aberta escondida, esta execução passa para o console, e sem ele não
    # daria para saber por que a janela não abriu.
    if ($null -eq $script:Ui) { Write-Verbose "Janela do instalador: $(Get-WinForgeSetupWindowFailure)" -Verbose }

    return ($null -ne $script:Ui)
}


function Close-WinForgeSetupUi {
    if ($null -ne $script:Ui) {
        Close-WinForgeSetupWindow -Session $script:Ui
        $script:Ui = $null
    }
}


function Get-WinForgeSetupArguments {
    <#
    A linha de comando para abrir este instalador de novo (como Administrador, a cópia que desinstala, ou no console
    quando a janela não abriu). Hidden: o console fica escondido, porque a janela mostra tudo; sem a janela (-NoWindow, ou
    sem os módulos dela), a nova execução já vai direto para o console. Numa unidade de rede mapeada, os caminhos vão como
    \\servidor\pasta (ConvertTo-WinForgeUncPath): a execução elevada não enxerga a letra da unidade.
    #>
    param (
        [string]$Script = $PSCommandPath,
        [switch]$Uninstall,
        [string]$Root = "",
        [switch]$FromTemp,
        [switch]$Hidden
    )

    $arguments = Get-WinForgeLaunchArguments -ScriptPath (ConvertTo-WinForgeUncPath -Path $Script) -Hidden:$Hidden
    if ($RequireSigned) { $arguments += " -RequireSigned" }
    if ($Uninstall) { $arguments += " -Uninstall" }
    if ($Root) { $arguments += " -Target $(ConvertTo-WinForgeCommandLineArgument -Value (ConvertTo-WinForgeUncPath -Path $Root))" }
    if ($FromTemp) { $arguments += " -FromTemp" }
    $arguments += " -Relaunched"
    if (-not $Hidden) { $arguments += " -NoWindow" }

    return $arguments
}


function Start-WinForgeSetupConsoleCopy {
    # Esta execução foi aberta com o console escondido, para a janela, e a janela não abriu: o mesmo pedido, de novo, num
    # console visível, com a mesma permissão desta (sem outro aviso do Windows).
    param ([string]$Root = "")

    Start-Process -FilePath (Get-WinForgePowerShellPath) -ArgumentList (Get-WinForgeSetupArguments -Uninstall:$Uninstall -Root $Root -FromTemp:$FromTemp) -WorkingDirectory $PSScriptRoot -ErrorAction Stop
}


# --- Administrador -------------------------------------------------------------------------------------
function Wait-WinForgeSetupKey {
    Write-Host ""
    Wait-WinForgeKey -Message (Get-WinForgeText 'Pressione qualquer tecla para fechar...')
}

if (-not (Test-WinForgeAdministrator)) {
    # O mesmo pedido, como Administrador (o aviso do Windows). Com a janela, o console da nova execução fica escondido.
    $arguments = Get-WinForgeSetupArguments -Uninstall:$Uninstall -Root $Target -Hidden:$script:WindowModules
    $refused = $(if ($Uninstall) { (Get-WinForgeText 'Desinstalar o TechInfoCare pede a permissão de Administrador, e o pedido do Windows foi recusado.') } else { (Get-WinForgeText 'Instalar o TechInfoCare pede a permissão de Administrador, e o pedido do Windows foi recusado.') })

    $screen = {
        $refusedScreen = Get-WinForgeSetupElevationScreen -Uninstall:$Uninstall -Build (Get-WinForgePackageBuild -Root $PSScriptRoot)

        # Já aberto como Administrador e ainda sem ele: pedir de novo não adianta.
        if ($Relaunched) {
            $refusedScreen.Primary = $null
            $refusedScreen.DefaultButton = "Close"
        }

        $refusedScreen
    }

    while ($true) {
        if (-not $Relaunched) {
            try {
                Start-Process -FilePath (Get-WinForgePowerShellPath) -ArgumentList $arguments -Verb RunAs -WindowStyle $(if ($script:WindowModules) { "Hidden" } else { "Normal" }) -ErrorAction Stop
                Close-WinForgeSetupUi
                exit 0
            }
            catch {
                Write-Verbose "Administrador: $($_.Exception.Message)"
            }
        }

        # Recusado: com a janela, dá para pedir de novo; no console, o aviso de sempre.
        if ($null -ne $script:Ui) { Show-WinForgeSetupScreen -Session $script:Ui -Screen (& $screen) }
        elseif (-not (Open-WinForgeSetupWindow -Screen $screen)) {
            # Aberta escondida, para a janela: o aviso vai para um console visível (sem a janela, ninguém o veria).
            if ($Relaunched -and -not $NoWindow) {
                try { Start-WinForgeSetupConsoleCopy -Root $Target } catch { Write-Verbose "Console: $($_.Exception.Message)" }
                exit 1
            }

            Write-Host ""
            Write-WinForgeStatus -Type Error -Message $refused
            Wait-WinForgeSetupKey
            exit 1
        }

        $reply = Wait-WinForgeSetupAnswer -Session $script:Ui

        if ($reply.Answer -ne "primary" -or $Relaunched) {
            Close-WinForgeSetupUi
            exit 1
        }
    }
}

[void](Start-WinForgeLogging)

# Aberta escondida (para a janela), esta execução passa para o console se a janela não abrir.
$hiddenRun = ($Relaunched -and -not $NoWindow)
if ($hiddenRun) { Enable-WinForgeSetupDetailLog }

try { $Host.UI.RawUI.WindowTitle = "TechInfoCare" } catch { Write-Verbose "Título da janela: $($_.Exception.Message)" }


function Wait-WinForgeSetupCopiesClosed {
    # Antes de mexer nos arquivos, a janela e o menu desta pasta precisam estar fechados (o monitor o Setup fecha sozinho).
    # Com a janela do instalador, a tela espera e segue sozinha quando eles fecham; no console, pergunta se já fechou.
    param (
        [Parameter(Mandatory)][string]$Root,
        [string]$Title = "",
        [string]$Build = ""
    )

    $folder = $Root
    $isClosed = { @(Get-WinForgeRunningCopies -Root $folder | Where-Object { $_.Kind -ne "Agent" }).Count -eq 0 }.GetNewClosure()

    if (& $isClosed) { return $true }

    if ($null -ne $script:Ui) {
        Show-WinForgeSetupScreen -Session $script:Ui -Screen (Get-WinForgeSetupWaitScreen -Title $Title -Build $Build)
        return ((Wait-WinForgeSetupAnswer -Session $script:Ui -Poll $isClosed -PollSeconds 1).Answer -eq "poll")
    }

    while ($true) {
        Write-WinForgeStatus -Type Warning -Message (Get-WinForgeText 'O TechInfoCare está aberto. Feche a janela (ou o menu) do TechInfoCare para continuar.')

        if (-not (Confirm-WinForgeAction -Message (Get-WinForgeText 'Já fechou?') -DefaultKey S)) { return $false }
        if (& $isClosed) { return $true }
    }
}


function Get-WinForgeSetupDataFolder {
    # A pasta de dados que a desinstalação apaga com -RemoveData (Uninstall-TechInfoCare).
    $data = "%LOCALAPPDATA%\TechInfoCare"
    try { $data = Join-Path (Get-WinForgeLocalAppDataPath) "TechInfoCare" } catch { Write-Verbose "Pasta de dados: $($_.Exception.Message)" }
    return $data
}


function Open-WinForgeInstalled {
    # Abre o TechInfoCare instalado. Pelo Explorador, ele abre na sessão da pessoa (e pede o Administrador ele mesmo), e não
    # herda a elevação deste instalador, que pode ser de outra conta. O da pasta do Windows, pelo caminho completo: só o
    # nome seria procurado também na pasta de trabalho deste processo elevado.
    param ([Parameter(Mandatory)][string]$Root)

    try { Start-Process -FilePath (Get-WinForgeExplorerPath) -ArgumentList "`"$(Join-Path $Root 'TechInfoCare.cmd')`"" -ErrorAction Stop } catch { Open-WinForgeCopy -Root $Root -Kind Gui }
}


function Invoke-WinForgeSetupUninstall {
    # Desinstala o TechInfoCare da pasta Root: na janela (a pergunta já está nela) ou no console.
    param ([Parameter(Mandatory)][string]$Root)

    $build = $(if (Test-WinForgePackageFolder -Root $Root) { Get-WinForgePackageBuild -Root $Root } else { "" })
    $data = Get-WinForgeSetupDataFolder

    if ($null -ne $script:Ui) {
        # A janela já mostra "nada para desinstalar" (Execução, abaixo).
        if (-not (Test-WinForgePackageFolder -Root $Root)) {
            [void](Wait-WinForgeSetupAnswer -Session $script:Ui)
            return 1
        }

        $reply = Wait-WinForgeSetupAnswer -Session $script:Ui
        if ($reply.Answer -ne "primary") { return 0 }

        $removeData = [bool]$reply.Options["RemoveData"]
        if (-not (Wait-WinForgeSetupCopiesClosed -Root $Root -Title (Get-WinForgeText 'Desinstalar o TechInfoCare') -Build $build)) { return 0 }

        Show-WinForgeSetupScreen -Session $script:Ui -Screen (Get-WinForgeSetupUninstallingScreen -Build $build)
        Write-Verbose "Desinstalar $Root (versão $build; apagar os dados: $removeData)"
        $outcome = Uninstall-TechInfoCare -Root $Root -RemoveData:$removeData
        Write-Verbose "Desinstalação: $(@(@($outcome.Steps) + @($outcome.Problems | ForEach-Object { "não: $_" })) -join '; ')"

        Show-WinForgeSetupScreen -Session $script:Ui -Screen (Get-WinForgeSetupUninstallResultScreen -Outcome $outcome -Build $build)
        [void](Wait-WinForgeSetupAnswer -Session $script:Ui)
        return $(if ($outcome.Ok) { 0 } else { 1 })
    }

    Show-WinForgeHeader (Get-WinForgeText 'Desinstalar o TechInfoCare')

    if (-not (Test-WinForgePackageFolder -Root $Root)) {
        Write-WinForgeStatus -Type Warning -Message (Get-WinForgeText 'Não há um TechInfoCare nesta pasta: {0}' "$Root")
        return 1
    }

    Write-WinForgeKeyValue -Label (Get-WinForgeText 'Pasta') -Value $Root
    Write-WinForgeKeyValue -Label (Get-WinForgeText 'Versão') -Value "$build"
    Write-Host ""
    Write-WinForgeStatus -Type Info -Message (Get-WinForgeText 'Os ajustes do Windows que o TechInfoCare aplicou continuam. Para voltar ao que era antes, use Ajustes do Windows > Desfazer ajustes do TechInfoCare antes de desinstalar.')
    Write-Host ""

    if (-not (Confirm-WinForgeAction -Message (Get-WinForgeText 'Desinstalar o TechInfoCare?') -DefaultKey N)) {
        Write-WinForgeStatus -Type Info -Message (Get-WinForgeText 'Nada foi desinstalado.')
        return 0
    }

    $removeData = Confirm-WinForgeAction -Message (Get-WinForgeText 'Apagar também os dados do TechInfoCare (históricos, relatórios, logs e backups em {0})?' "$data") -DefaultKey N

    if (-not (Wait-WinForgeSetupCopiesClosed -Root $Root)) {
        Write-WinForgeStatus -Type Info -Message (Get-WinForgeText 'Nada foi desinstalado.')
        return 0
    }

    Write-WinForgeStatus -Type Running -Message (Get-WinForgeText 'Desinstalando...')
    $outcome = Uninstall-TechInfoCare -Root $Root -RemoveData:$removeData
    Write-Host ""

    foreach ($step in @($outcome.Steps)) { Write-WinForgeStatus -Type Success -Message $step }
    foreach ($problem in @($outcome.Problems)) { Write-WinForgeStatus -Type Warning -Message $problem }

    Write-Host ""

    if ($outcome.Ok) {
        Write-WinForgeStatus -Type Success -Message (Get-WinForgeText 'TechInfoCare desinstalado.')
        return 0
    }

    Write-WinForgeStatus -Type Warning -Message (Get-WinForgeText 'O TechInfoCare foi desinstalado em parte; o que ficou está acima.')
    return 1
}


function Write-WinForgeSetupInstallLog {
    # O que a instalação fez, no log da sessão (Write-Verbose: na janela, o console está escondido e só o log fica).
    param ([Parameter(Mandatory)]$Outcome)

    Write-Verbose "Instalação: $(if ($Outcome.Ok) { 'concluída' } else { "não concluída no passo $($Outcome.Failed) ($($Outcome.Reason))" })"
    foreach ($table in @($Outcome.Notes, $Outcome.Warnings)) { foreach ($index in @($table.Keys | Sort-Object)) { Write-Verbose "Passo ${index}: $($table[$index])" } }
}


function Invoke-WinForgeSetupInstall {
    <#
    Instala ou atualiza o TechInfoCare da pasta Source em Root: na janela (a pergunta já está nela) ou no console. Devolve o
    código de saída; -1 quando o TechInfoCare foi aberto no fim (o instalador fecha sem esperar).
    #>
    param (
        [Parameter(Mandatory)][string]$Source,
        [Parameter(Mandatory)][string]$Root,
        [string]$Build = "",
        [string]$Current = "",
        [string]$Mode = "Install",
        [bool]$OfferDesktop = $false
    )

    Write-Verbose "Instalar ($Mode) a versão $Build de $Source em $Root$(if ($Current) { " (agora: $Current)" })"

    if ($null -ne $script:Ui) {
        $reply = Wait-WinForgeSetupAnswer -Session $script:Ui
        if ($reply.Answer -ne "primary") { return 0 }

        $desktop = $OfferDesktop -and [bool]$reply.Options["Desktop"]
        $monitor = (-not $Current) -and [bool]$reply.Options["Monitor"]
        $schedule = (-not $Current) -and [bool]$reply.Options["Schedule"]

        # Pasta escolhida na tela (lote 23, só na primeira instalação): validada de novo aqui; inválida, nada instala.
        if ($Mode -eq "Install" -and [string]$reply.Folder) {
            $chosen = Resolve-WinForgeSetupInstallFolder -Path ([string]$reply.Folder)
            if (-not $chosen) { return 1 }
            $Root = $chosen
        }
        $title = [string](Get-WinForgeSetupConfirmScreen -Mode $Mode -Build $Build -Current $Current -Root $Root).Title

        if (-not (Wait-WinForgeSetupCopiesClosed -Root $Root -Title $title -Build $Build)) { return 0 }

        Show-WinForgeSetupScreen -Session $script:Ui -Screen (Get-WinForgeSetupProgressScreen -Mode $Mode -Build $Build -Steps (Get-WinForgeSetupInstallSteps -Done 0))

        $ui = $script:Ui
        $onStep = {
            param ([int]$Index, [hashtable]$Warnings, [hashtable]$Notes)
            Show-WinForgeSetupScreen -Session $ui -Screen (Get-WinForgeSetupProgressScreen -Mode $Mode -Build $Build -Steps (Get-WinForgeSetupInstallSteps -Done $Index -Problems $Warnings -Notes $Notes))
        }.GetNewClosure()

        $installArguments = Get-WinForgeSetupInstallArguments -Desktop $desktop -Monitor $monitor -Schedule $schedule
        $outcome = Install-WinForgePackage -Source $Source -Root $Root -Build $Build -Current $Current @installArguments -OnStep $onStep
        Write-WinForgeSetupInstallLog -Outcome $outcome
        $steps = $(if ($outcome.Ok) { Get-WinForgeSetupInstallSteps -Done 4 -Problems $outcome.Warnings -Notes $outcome.Notes } else { Get-WinForgeSetupInstallSteps -Done $outcome.Failed -Failed $outcome.Failed })

        Show-WinForgeSetupScreen -Session $script:Ui -Screen (Get-WinForgeSetupInstallResultScreen -Mode $Mode -Outcome $outcome -Build $Build -Current $Current -Root $Root -Source $Source -Steps $steps)
        $reply = Wait-WinForgeSetupAnswer -Session $script:Ui

        if (-not $outcome.Ok) { return 1 }

        if ($reply.Answer -eq "primary" -and [bool]$reply.Options["OpenNow"]) {
            Open-WinForgeInstalled -Root $Root
            return -1
        }

        return 0
    }

    Show-WinForgeHeader (Get-WinForgeText 'Instalar o TechInfoCare')

    # Pasta de instalação (lote 23, só na primeira instalação): Enter mantém o padrão, digitar troca.
    if ($Mode -eq "Install") {
        while ($true) {
            $typed = Read-Host (Get-WinForgeText 'Pasta de instalação [{0}]' "$Root")
            if ([string]::IsNullOrWhiteSpace($typed)) { break }
            $chosen = Resolve-WinForgeSetupInstallFolder -Path $typed
            if ($chosen) { $Root = $chosen; break }
            Write-WinForgeStatus -Type Warning -Message (Get-WinForgeText 'Essa pasta não serve: use um caminho completo, como C:\Program Files\TechInfoCare.')
        }
    }

    Write-WinForgeKeyValue -Label (Get-WinForgeText 'Versão') -Value "$Build"
    Write-WinForgeKeyValue -Label (Get-WinForgeText 'Pasta') -Value $Root
    if ($Current) { Write-WinForgeKeyValue -Label (Get-WinForgeText 'Instalada agora') -Value "$Current" }
    Write-Host ""

    if ($Mode -eq "Downgrade") {
        Write-WinForgeStatus -Type Warning -Message (Get-WinForgeText 'O TechInfoCare instalado já está numa versão mais nova ({0}).' "$Current")
        $go = Confirm-WinForgeAction -Message (Get-WinForgeText 'Instalar a versão {0} por cima mesmo assim?' "$Build") -DefaultKey N
    }
    elseif ($Current) {
        $go = Confirm-WinForgeAction -Message (Get-WinForgeText 'Atualizar o TechInfoCare para a versão {0}?' "$Build") -DefaultKey S
    }
    else {
        $go = Confirm-WinForgeAction -Message (Get-WinForgeText 'Instalar o TechInfoCare?') -DefaultKey S
    }

    if (-not $go) {
        Write-WinForgeStatus -Type Info -Message (Get-WinForgeText 'Nada foi instalado.')
        return 0
    }

    $desktop = $OfferDesktop -and (Confirm-WinForgeAction -Message (Get-WinForgeText 'Criar também um atalho na Área de Trabalho?') -DefaultKey S)

    # Persistência nasce desligada (lote 6): na primeira instalação, pergunta com Não como padrão.
    $monitor = $false
    $schedule = $false
    if (-not $Current) {
        $monitor = Confirm-WinForgeAction -Message (Get-WinForgeText 'Ligar o monitor na bandeja? Ele abre com o Windows e só lê, avisando quando o PC precisa de cuidado. Para desligar: Sobre o TechInfoCare > Monitor na bandeja.') -DefaultKey N
        $schedule = Confirm-WinForgeAction -Message (Get-WinForgeText 'Ligar a manutenção agendada mensal? Todo dia 1, às 12h, apaga temporários com mais de 7 dias e salva um relatório. Para desligar: Manutenção > Manutenção agendada.') -DefaultKey N
    }

    if (-not (Wait-WinForgeSetupCopiesClosed -Root $Root)) {
        Write-WinForgeStatus -Type Info -Message (Get-WinForgeText 'Nada foi instalado.')
        return 0
    }

    Write-WinForgeStatus -Type Running -Message (Get-WinForgeText 'Copiando os arquivos...')
    $installArguments = Get-WinForgeSetupInstallArguments -Desktop $desktop -Monitor $monitor -Schedule $schedule
    $outcome = Install-WinForgePackage -Source $Source -Root $Root -Build $Build -Current $Current @installArguments

    if (-not $outcome.Ok) {
        Write-WinForgeStatus -Type Error -Message ([string]$outcome.ErrorText)
        return 1
    }

    foreach ($index in @($outcome.Notes.Keys | Sort-Object)) { foreach ($line in ([string]$outcome.Notes[$index] -split "`n")) { Write-WinForgeStatus -Type Success -Message $line } }
    foreach ($index in @($outcome.Warnings.Keys | Sort-Object)) { foreach ($line in ([string]$outcome.Warnings[$index] -split "`n")) { Write-WinForgeStatus -Type Warning -Message $line } }

    Write-Host ""
    Write-WinForgeStatus -Type Success -Message $(if ($Current) { (Get-WinForgeText 'TechInfoCare atualizado para a versão {0}.' "$Build") } else { (Get-WinForgeText 'TechInfoCare instalado em {0}.' "$Root") })
    Write-WinForgeStatus -Type Info -Message (Get-WinForgeText 'Ele está no Menu Iniciar e em Configurações > Aplicativos, de onde também se desinstala.')

    if (-not (Test-WinForgePathInside -Path $Source -Folder $Root)) {
        Write-WinForgeStatus -Type Info -Message (Get-WinForgeText 'A pasta extraída do zip já pode ser apagada: {0}' "$Source")
    }

    Write-Host ""

    if (Confirm-WinForgeAction -Message (Get-WinForgeText 'Abrir o TechInfoCare agora?') -DefaultKey S) {
        Open-WinForgeInstalled -Root $Root
        return -1
    }

    return 0
}


# --- Execução ------------------------------------------------------------------------------------------
$exitCode = 0
$source = Get-WinForgeFullPath -Path $PSScriptRoot

try {
    $registration = Get-WinForgeInstallRegistration

    if ($Uninstall) {
        $root = $(if ($Target) { Get-WinForgeFullPath -Path $Target } elseif ($null -ne $registration) { $registration.Location } else { $source })

        # O Setup da pasta instalada não apaga a própria pasta enquanto roda dela: uma cópia numa pasta temporária continua.
        # A cópia roda como Administrador sem o aviso do Windows: fica numa pasta que só os Administradores abrem
        # (New-WinForgePrivateFolder), e não na Temp da conta, onde qualquer programa dela trocaria os arquivos antes.
        if (-not $FromTemp -and (Test-WinForgePathInside -Path $source -Folder $root)) {
            $temp = New-WinForgePrivateFolder -Prefix "TechInfoCare-uninstall"

            foreach ($relative in @(Get-WinForgePackageFiles -Root $source)) { Copy-WinForgeFile -From (Join-Path $source $relative) -To (Join-Path $temp $relative) }

            $arguments = Get-WinForgeSetupArguments -Script (Join-Path $temp 'TechInfoCare.Setup.ps1') -Uninstall -Root $root -FromTemp -Hidden:$script:WindowModules
            Start-Process -FilePath (Get-WinForgePowerShellPath) -ArgumentList $arguments -WorkingDirectory $temp -WindowStyle $(if ($script:WindowModules) { "Hidden" } else { "Normal" }) -ErrorAction Stop
            Stop-WinForgeLogging
            exit 0
        }

        $present = Test-WinForgePackageFolder -Root $root
        $build = $(if ($present) { Get-WinForgePackageBuild -Root $root } else { "" })
        $screen = $(if ($present) { { Get-WinForgeSetupUninstallScreen -Root $root -Build $build -DataFolder (Get-WinForgeSetupDataFolder) } } else { { Get-WinForgeSetupNotInstalledScreen -Root $root } })

        if (-not (Open-WinForgeSetupWindow -Screen $screen) -and $hiddenRun) {
            Start-WinForgeSetupConsoleCopy -Root $root
            Stop-WinForgeLogging
            exit 0
        }

        $exitCode = Invoke-WinForgeSetupUninstall -Root $root
    }
    else {
        $root = $(if ($Target) { Get-WinForgeFullPath -Path $Target } elseif ($null -ne $registration -and (Test-WinForgePackageFolder -Root $registration.Location)) { $registration.Location } else { Join-Path (Get-WinForgeProgramFilesFolders).Native "TechInfoCare" })
        $build = Get-WinForgePackageBuild -Root $source

        if (Test-WinForgeSamePath -Path $source -Other $root) {
            # Aberto da pasta instalada: não há o que copiar; a única coisa a fazer daqui é desinstalar.
            $uninstallHere = $false

            if (Open-WinForgeSetupWindow -Screen { Get-WinForgeSetupInstalledHereScreen -Root $root -Build $build }) {
                $uninstallHere = ((Wait-WinForgeSetupAnswer -Session $script:Ui).Answer -eq "primary")
            }
            elseif ($hiddenRun) {
                Start-WinForgeSetupConsoleCopy -Root $Target
                Stop-WinForgeLogging
                exit 0
            }
            else {
                Show-WinForgeHeader "TechInfoCare"
                Write-WinForgeStatus -Type Info -Message (Get-WinForgeText 'O TechInfoCare já está instalado nesta pasta. Para atualizar, abra o TechInfoCare-Setup.cmd da pasta da versão nova.')
                Write-Host ""
                $uninstallHere = Confirm-WinForgeAction -Message (Get-WinForgeText 'Desinstalar o TechInfoCare?') -DefaultKey N
            }

            if ($uninstallHere) {
                Start-Process -FilePath (Get-WinForgePowerShellPath) -ArgumentList (Get-WinForgeSetupArguments -Uninstall -Hidden:($null -ne $script:Ui)) -WindowStyle $(if ($null -ne $script:Ui) { "Hidden" } else { "Normal" }) -ErrorAction Stop
                Close-WinForgeSetupUi
                Stop-WinForgeLogging
                exit 0
            }
        }
        else {
            $current = $(if (Test-WinForgePackageFolder -Root $root) { Get-WinForgePackageBuild -Root $root } else { "" })
            $mode = Get-WinForgeSetupInstallMode -Build $build -Current $current
            $offerDesktop = (-not $current) -and @(Get-WinForgeCommonShortcutPaths | Where-Object { $_.Id -eq "Desktop" -and -not (Test-Path -LiteralPath $_.Path -PathType Leaf) }).Count -gt 0

            if (-not (Open-WinForgeSetupWindow -Screen { Get-WinForgeSetupConfirmScreen -Mode $mode -Build $build -Current $current -Root $root -OfferDesktop $offerDesktop }) -and $hiddenRun) {
                Start-WinForgeSetupConsoleCopy -Root $Target
                Stop-WinForgeLogging
                exit 0
            }

            $exitCode = Invoke-WinForgeSetupInstall -Source $source -Root $root -Build $build -Current $current -Mode $mode -OfferDesktop $offerDesktop
        }
    }
}
catch {
    $exitCode = 1
    $message = Get-WinForgeText 'O instalador encontrou um erro: {0}' "$(ConvertTo-WinForgeReadableError -Text $_.Exception.Message)"

    if ($null -ne $script:Ui -and (Test-WinForgeSetupWindowOpen -Session $script:Ui)) {
        Show-WinForgeSetupScreen -Session $script:Ui -Screen (Get-WinForgeSetupErrorScreen -Text (ConvertTo-WinForgeReadableError -Text $_.Exception.Message))
        [void](Wait-WinForgeSetupAnswer -Session $script:Ui)
    }
    else {
        Write-Host ""
        Write-WinForgeStatus -Type Error -Message $message
    }
}

$windowed = ($null -ne $script:Ui)
Close-WinForgeSetupUi
Stop-WinForgeLogging

# A cópia que desinstalou (C:\Windows\Temp\TechInfoCare-uninstall-...) sai depois que esta janela fechar, com a tecla ou
# no X. Só ela: Start-WinForgeUninstallCopyCleanup confere a pasta antes.
if ($FromTemp) { [void](Start-WinForgeUninstallCopyCleanup -Path $source) }

# -1: o TechInfoCare foi aberto (ou o instalador fechou pela pergunta); a janela do instalador fecha sem esperar. Com a janela,
# o botão dela já fechou tudo.
if ($exitCode -ne -1 -and -not $windowed) { Wait-WinForgeSetupKey }

exit $(if ($exitCode -eq -1) { 0 } else { $exitCode })
