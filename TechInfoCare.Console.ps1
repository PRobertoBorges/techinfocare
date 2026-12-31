# SPDX-License-Identifier: GPL-3.0-only
# Copyright (C) 2026 Guilherme Henn

#requires -Version 5.1

<#
.SYNOPSIS
    TechInfoCare no terminal: menus de texto para manutenção, diagnóstico e ajustes do Windows.

.DESCRIPTION
    A versão com janela é TechInfoCare.Gui.ps1 (abra pelo TechInfoCare.cmd). As duas usam os mesmos módulos e a mesma
    tabela de navegação (modules\Navigation.psm1), então oferecem as mesmas ações. O menu principal
    traz as páginas nos mesmos quatro grupos da barra lateral da janela (Cuidar, Consertar, Proteger e Configurar).

.PARAMETER Action
    Menu     - abre o menu interativo (padrão).
    Report   - gera o relatório HTML/TXT e termina.
    Shortcut - cria o atalho do TechInfoCare (com o ícone) na Área de Trabalho e termina. Não pede Administrador.
    ScheduledMaintenance - o que a tarefa da Manutenção agendada executa: limpa os temporários do usuário com mais de
               7 dias, salva o relatório e termina, sem perguntas e sem pedir Administrador (uma tarefa em segundo plano
               não pode esperar por um pedido de elevação).
    Check    - verificação rápida e só de leitura: nota de saúde e nota de segurança (sem a consulta ao Windows Update).
               Não pede Administrador, não grava log e não pergunta nada, então serve para tarefas e scripts. O código
               de saída diz o resultado: 0 tudo em dia, 1 pontos de atenção, 2 algo crítico, 3 não foi possível avaliar.

.PARAMETER Json
    Somente com -Action Check: escreve o resultado como JSON (UTF-8) em vez do texto, e nada mais na saída.

.PARAMETER ReportDirectory
    Pasta de saída do relatório (somente com -Action Report). Padrão: %LOCALAPPDATA%\TechInfoCare\reports.

.PARAMETER Language
    O idioma do menu: pt (português), en (inglês) ou es (espanhol). Sem ele, vale a escolha em Sobre o TechInfoCare > Idioma
    ou, sem escolha, o idioma do Windows (português, inglês ou espanhol; qualquer outro, inglês).

.PARAMETER PauseAtEnd
    Espera uma tecla antes de fechar. É passado automaticamente quando o script se reabre como Administrador,
    para que a janela nova não suma antes de o resultado ser lido.
#>
[CmdletBinding()]
param (
    [string]$Action = "Menu",

    [string]$ReportDirectory,

    [switch]$Json,

    [string]$Language,

    [switch]$PauseAtEnd,

    # Perfil de uso: Casa (padrão), Tecnico (mutação só com confirmação registrada) ou Servidor (somente leitura).
    # Num Windows Server a sessão é Servidor sempre. A escolha fica guardada nas preferências.
    [string]$Profile = "",

    # Só roda com assinatura digital válida nesta cópia (ou TECHINFOCARE_REQUIRE_SIGNED=1). Sem assinatura, recusa
    # com mensagem clara antes de qualquer ação. Sem o parâmetro, a cópia não assinada roda com aviso único.
    [switch]$RequireSigned,

    # Relatório local completo (-Action Report): inclui nome do usuário/PC, caminhos, rede, seriais e e-mails.
    # Sem ele, o relatório sai mascarado, pronto para enviar. No perfil Servidor, sempre mascarado.
    [switch]$CompleteReport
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

# Na verificação rápida, o que impede de avaliar (um parâmetro errado, um arquivo ou módulo que falta, um erro
# inesperado) sai com o 3, "não foi possível avaliar": o 1 é "pontos de atenção", e uma tarefa ou script o leria como
# resultado da verificação. Nas outras ações, o 1 de sempre.
$failureCode = $(if ([string]$Action -ieq "Check") { 3 } else { 1 })

function Get-WinForgeStartupText {
    # As mensagens de antes dos módulos (ou de quando eles não carregaram). Com o Core carregado, valem Get-WinForgeText e
    # o idioma do TechInfoCare; sem ele, estas poucas mensagens trazem a tradução aqui mesmo, pelo idioma do Windows. A mesma
    # função está no TechInfoCare.Gui.ps1, de propósito: as duas rodam quando um arquivo do TechInfoCare pode estar faltando, e um
    # arquivo à parte para elas poderia faltar junto.
    param ([string]$Text)

    $command = Get-Command -Name Get-WinForgeText -CommandType Function -ErrorAction SilentlyContinue

    if ($null -ne $command) { return (& $command $Text @args) }

    $table = @{
        "Não foi possível abrir a janela do TechInfoCare. Abra o TechInfoCare de novo." = @("The TechInfoCare window could not be opened. Open TechInfoCare again.", "No se pudo abrir la ventana de TechInfoCare. Abre TechInfoCare de nuevo.")
        "O TechInfoCare está sendo atualizado agora. Espere terminar; se ele não abrir sozinho, abra de novo." = @("TechInfoCare is being updated right now. Wait for it to finish; if it does not open by itself, open it again.", "TechInfoCare se está actualizando ahora. Espera a que termine; si no se abre solo, ábrelo de nuevo.")
        "Uma atualização do TechInfoCare parou no meio. Abra o TechInfoCare de novo e aceite o aviso do Windows para terminá-la." = @("A TechInfoCare update stopped halfway. Open TechInfoCare again and accept the Windows prompt to finish it.", "Una actualización de TechInfoCare se detuvo a la mitad. Abre TechInfoCare de nuevo y acepta el aviso de Windows para terminarla.")
        "Uma atualização do TechInfoCare parou no meio, e alguns arquivos podem ser de versões diferentes. Baixe o TechInfoCare de novo e abra o TechInfoCare-Setup.cmd da pasta nova." = @("A TechInfoCare update stopped halfway, and some files may be from different versions. Download TechInfoCare again and open TechInfoCare-Setup.cmd from the new folder.", "Una actualización de TechInfoCare se detuvo a la mitad, y algunos archivos pueden ser de versiones distintas. Descarga TechInfoCare de nuevo y abre TechInfoCare-Setup.cmd en la carpeta nueva.")
        "Módulo obrigatório não encontrado: {0}" = @("Required module not found: {0}", "No se encontró un módulo necesario: {0}")
        "Arquivo da janela não encontrado: {0}" = @("Window file not found: {0}", "No se encontró el archivo de la ventana: {0}")
        "Extraia de novo o TechInfoCare.zip inteiro (Extrair tudo), numa pasta sem colchetes no nome, e abra o TechInfoCare da pasta extraída." = @("Extract the whole TechInfoCare.zip again (Extract all) to a folder without brackets in its name, and open TechInfoCare from the extracted folder.", "Vuelve a extraer todo TechInfoCare.zip (Extraer todo) en una carpeta sin corchetes en el nombre y abre TechInfoCare desde la carpeta extraída.")
        "O TechInfoCare não abriu porque falta um arquivo dele: {0}.`n`n{1} Se o arquivo sumir outra vez, veja se o antivírus o pôs em quarentena." = @("TechInfoCare did not open because one of its files is missing: {0}.`n`n{1} If the file disappears again, check whether the antivirus quarantined it.", "TechInfoCare no se abrió porque falta uno de sus archivos: {0}.`n`n{1} Si el archivo vuelve a desaparecer, revisa si el antivirus lo puso en cuarentena.")
        "O TechInfoCare não abriu.`n`n{0} Se continuar, mande este detalhe ao suporte:`n`n{1}" = @("TechInfoCare did not open.`n`n{0} If it keeps happening, send this detail to support:`n`n{1}", "TechInfoCare no se abrió.`n`n{0} Si sigue pasando, envía este detalle al soporte:`n`n{1}")
        "Ação desconhecida: '{0}'. Use -Action Menu, Report, Shortcut, ScheduledMaintenance ou Check." = @("Unknown action: '{0}'. Use -Action Menu, Report, Shortcut, ScheduledMaintenance or Check.", "Acción desconocida: '{0}'. Usa -Action Menu, Report, Shortcut, ScheduledMaintenance o Check.")
        "O -Json só vale com -Action Check (a verificação rápida)." = @("-Json only works with -Action Check (the quick check).", "-Json solo funciona con -Action Check (la verificación rápida).")
        "A pasta de -ReportDirectory não vale: {0}. Tire a barra do fim: -ReportDirectory `"D:\Relatorios`"." = @("The -ReportDirectory folder is not valid: {0}. Remove the backslash at the end: -ReportDirectory `"D:\Reports`".", "La carpeta de -ReportDirectory no es válida: {0}. Quita la barra del final: -ReportDirectory `"D:\Informes`".")
        "Idioma desconhecido: '{0}'. Use -Language pt, en ou es." = @("Unknown language: '{0}'. Use -Language pt, en or es.", "Idioma desconocido: '{0}'. Usa -Language pt, en o es.")
        "Arquivo de módulos não encontrado: {0}" = @("Module list not found: {0}", "No se encontró la lista de módulos: {0}")
        "Extraia o TechInfoCare por completo antes de executar." = @("Extract all of TechInfoCare before running it.", "Extrae TechInfoCare por completo antes de ejecutarlo.")
        "Não foi possível carregar o TechInfoCare: {0}" = @("TechInfoCare could not be loaded: {0}", "No se pudo cargar TechInfoCare: {0}")
    }

    $language = ""

    try { $language = [string][System.Globalization.CultureInfo]::CurrentUICulture.TwoLetterISOLanguageName } catch { $language = "" }

    if ($env:TECHINFOCARE_LANG) { $language = ([string]$env:TECHINFOCARE_LANG).Trim().ToLowerInvariant() } elseif ($env:WINFORGE_LANG) { $language = ([string]$env:WINFORGE_LANG).Trim().ToLowerInvariant() }

    if ($language -ne "pt" -and $table.ContainsKey($Text)) { $Text = $table[$Text][$(if ($language -eq "es") { 1 } else { 0 })] }

    if ($args.Count -gt 0) { return [string]::Format([System.Globalization.CultureInfo]::InvariantCulture, $Text, [object[]]$args) }

    return $Text
}


function Get-WinForgeStartupProfile {
    # O perfil antes dos módulos carregarem (a elevação é decidida aqui): parâmetro, TECHINFOCARE_PROFILE, a preferência
    # gravada e, por cima de tudo, Windows Server força Servidor. A mesma função está nos dois pontos de entrada, de
    # propósito, como Get-WinForgeStartupText. Depois dos módulos, Initialize-WinForgeProfile resolve de novo.
    param ([AllowEmptyString()][string]$Requested = "")

    $normalize = {
        param ([AllowEmptyString()][string]$Value)
        switch (([string]$Value).Trim().ToLowerInvariant().Replace("é", "e")) {
            "casa" { return "Casa" }
            "tecnico" { return "Tecnico" }
            "servidor" { return "Servidor" }
            default { return "" }
        }
    }

    try {
        $type = [string](Get-ItemProperty -LiteralPath "HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion" -Name "InstallationType" -ErrorAction Stop).InstallationType
        if ($type -match "(?i)server") { return "Servidor" }
    }
    catch {
        Write-Verbose "Perfil: InstallationType não lido: $($_.Exception.Message)"
    }

    $chosen = & $normalize $Requested
    if ($chosen) { return $chosen }
    $chosen = & $normalize ([string]$env:TECHINFOCARE_PROFILE)
    if ([string]::IsNullOrEmpty($chosen)) { $chosen = & $normalize ([string]$env:WINFORGE_PROFILE) }
    if ($chosen) { return $chosen }

    try {
        $settingsPath = [System.IO.Path]::Combine([Environment]::GetFolderPath('LocalApplicationData'), "TechInfoCare", "settings.json")
        if ([System.IO.File]::Exists($settingsPath)) {
            $text = [System.IO.File]::ReadAllText($settingsPath)
            if ($text -match '"Profile"\s*:\s*"([^"]+)"') { return (& $normalize $Matches[1]) }
        }
    }
    catch {
        Write-Verbose "Perfil: preferência não lida: $($_.Exception.Message)"
    }

    return "Casa"
}

# O idioma pedido vale para este processo (e para a reabertura como Administrador, que o recebe de novo).
if (-not [string]::IsNullOrWhiteSpace($Language)) {
    if ($Language.Trim().ToLowerInvariant() -notin @("pt", "en", "es")) {
        Write-Host (Get-WinForgeStartupText 'Idioma desconhecido: ''{0}''. Use -Language pt, en ou es.' "$Language") -ForegroundColor Red
        exit $failureCode
    }

    $Language = $Language.Trim().ToLowerInvariant()
    $env:TECHINFOCARE_LANG = $Language
}

# A ação é conferida aqui, e não com ValidateSet: um nome errado ("-Action Relatorio") recebe a lista em português, e
# não o erro em inglês do PowerShell. Maiúsculas e minúsculas não importam.
$knownActions = @("Menu", "Report", "Shortcut", "ScheduledMaintenance", "Check")
$matchedAction = @($knownActions | Where-Object { $_ -ieq $Action })

if ($matchedAction.Count -eq 0) {
    Write-Host (Get-WinForgeStartupText 'Ação desconhecida: ''{0}''. Use -Action Menu, Report, Shortcut, ScheduledMaintenance ou Check.' "$Action") -ForegroundColor Red
    exit 1
}

$Action = $matchedAction[0]

if (-not [string]::IsNullOrWhiteSpace($Profile) -and $Profile.Trim().ToLowerInvariant().Replace("é", "e") -notin @("casa", "tecnico", "servidor")) {
    Write-Host (Get-WinForgeStartupText 'Perfil desconhecido: ''{0}''. Use -Profile Casa, Tecnico ou Servidor.' "$Profile") -ForegroundColor Red
    exit $failureCode
}

$startupProfile = Get-WinForgeStartupProfile -Requested $Profile
$env:TECHINFOCARE_PROFILE = $startupProfile

$wrongArgument = ""
if ($Json -and $Action -ne "Check") { $wrongArgument = (Get-WinForgeStartupText 'O -Json só vale com -Action Check (a verificação rápida).') }

# Em "D:\Meus Relatorios\", o Windows lê a barra antes da aspa como parte do texto: o caminho chega com uma aspa no lugar da
# barra. No fim, ela volta a ser a barra; no meio, a aspa engoliu os parâmetros que vinham depois. Uma pasta também não tem
# <, > ou |, e cada lugar que usa o caminho reclamaria em inglês.
if ($ReportDirectory) { $ReportDirectory = $ReportDirectory -replace '"+$', '\' }

if (-not $wrongArgument -and $ReportDirectory -match '["<>|\x00-\x1F]') {
    $wrongArgument = (Get-WinForgeStartupText 'A pasta de -ReportDirectory não vale: {0}. Tire a barra do fim: -ReportDirectory "D:\Relatorios".' "$ReportDirectory")
}

if ($wrongArgument) {
    Write-Host $wrongArgument -ForegroundColor Red
    exit $failureCode
}

# --- Uma troca de arquivos que parou no meio ------------------------------------------------------------
# Como no TechInfoCare.Gui.ps1: nada roda sozinho a partir da marca; a pessoa reinstala pelo TechInfoCare-Setup.cmd de uma cópia
# completa. Com a marca segurada aberta, a troca está acontecendo agora: é só esperar.
$swapMarker = [System.IO.Path]::Combine($PSScriptRoot, "TechInfoCare.troca.json")

if ([System.IO.File]::Exists($swapMarker)) {
    $busy = $false

    try {
        $stream = [System.IO.File]::Open($swapMarker, [System.IO.FileMode]::Open, [System.IO.FileAccess]::Read, [System.IO.FileShare]::None)
        $stream.Dispose()
    }
    catch [System.IO.IOException] {
        $busy = $true
    }
    catch {
        Write-Verbose "Troca dos arquivos: $($_.Exception.Message)"
    }

    if ($busy) {
        Write-Output (Get-WinForgeStartupText 'O TechInfoCare está sendo instalado agora. Espere terminar; se ele não abrir sozinho, abra de novo.')
        exit 0
    }

    Write-Output (Get-WinForgeStartupText 'Uma instalação do TechInfoCare parou no meio, e alguns arquivos podem ser de versões diferentes. Abra o TechInfoCare-Setup.cmd de uma cópia completa do TechInfoCare para terminar.')
    exit $failureCode
}

# --- Módulos (lista em modules\Modules.psd1) ---------------------------------------------------------
$moduleRoot = Join-Path $PSScriptRoot "modules"
$manifestPath = Join-Path $moduleRoot "Modules.psd1"

if (-not (Test-Path -LiteralPath $manifestPath)) {
    Write-Host (Get-WinForgeStartupText 'Arquivo de módulos não encontrado: {0}' "$manifestPath") -ForegroundColor Red
    Write-Host (Get-WinForgeStartupText 'Extraia o TechInfoCare por completo antes de executar.') -ForegroundColor Yellow
    exit $failureCode
}

try {
    $manifest = Import-PowerShellDataFile -LiteralPath $manifestPath -ErrorAction Stop

    foreach ($name in (@($manifest.Common) + @($manifest.Console))) {
        $modulePath = Join-Path $moduleRoot "$name.psm1"

        if (-not (Test-Path -LiteralPath $modulePath)) {
            throw (Get-WinForgeStartupText 'Módulo obrigatório não encontrado: {0}' "$modulePath")
        }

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
    Write-Host (Get-WinForgeStartupText 'Não foi possível carregar o TechInfoCare: {0}' "$($_.Exception.Message)") -ForegroundColor Red
    exit $failureCode
}

Initialize-WinForgeEnvironment
[void](Initialize-WinForgeProfile -Profile $Profile)

# Lançamento e confiança: -RequireSigned sem assinatura válida recusa, e arquivo crítico alterado/faltando (contra o
# MANIFEST.sha256 do pacote) recusa. Sem manifesto (clone de desenvolvimento), segue com aviso no log.
try {
    Assert-WinForgeTrust -Root $PSScriptRoot -ScriptPath $PSCommandPath -RequireSigned:$RequireSigned
}
catch {
    Write-Host $_.Exception.Message -ForegroundColor Red
    exit $failureCode
}

# Aviso único de cópia sem assinatura, só onde há pessoa lendo: Check/Json e a tarefa agendada não ganham texto extra
# na saída (o registro fica em logs\confianca.log).
if ($Action -notin @("Check", "ScheduledMaintenance")) {
    $unsignedNotice = Get-WinForgeUnsignedNotice -ScriptPath $PSCommandPath -Surface Console
    if ($unsignedNotice) { Write-Host "  $unsignedNotice" -ForegroundColor Yellow }
}

# --- Administrador -----------------------------------------------------------------------------------
# Uma pasta de relatório relativa ("-ReportDirectory .\saida") vale a partir de onde o comando foi digitado: o .cmd
# entra na pasta do TechInfoCare e a reabertura como Administrador começa em System32, então o caminho vira absoluto aqui.
if (-not [string]::IsNullOrWhiteSpace($ReportDirectory) -and -not [System.IO.Path]::IsPathRooted($ReportDirectory)) {
    $callerFolder = $(if ($env:TECHINFOCARE_CALLER_DIR) { $env:TECHINFOCARE_CALLER_DIR } elseif ($env:WINFORGE_CALLER_DIR) { $env:WINFORGE_CALLER_DIR } else { (Get-Location).ProviderPath })
    $ReportDirectory = [System.IO.Path]::GetFullPath((Join-Path $callerFolder $ReportDirectory))
}

$relaunchArguments = @()

if ($Action -ne "Menu") {
    $relaunchArguments += "-Action $Action"
}

if (-not [string]::IsNullOrWhiteSpace($Language)) {
    $relaunchArguments += "-Language $Language"
}

if (-not [string]::IsNullOrWhiteSpace($Profile)) {
    $relaunchArguments += "-Profile $Profile"
}

if ($RequireSigned) {
    $relaunchArguments += "-RequireSigned"
}

if ($CompleteReport) {
    $relaunchArguments += "-CompleteReport"
}

if (-not [string]::IsNullOrWhiteSpace($ReportDirectory)) {
    # Numa unidade de rede mapeada, como \\servidor\pasta: a execução elevada não enxerga a letra da unidade.
    $relaunchArguments += "-ReportDirectory $(ConvertTo-WinForgeCommandLineArgument -Value (ConvertTo-WinForgeUncPath -Path $ReportDirectory))"
}

if ($Action -eq "Report") {
    $relaunchArguments += "-PauseAtEnd"
}

# O atalho é criado pela pessoa que executa (a Área de Trabalho dela); elevar poderia usar o perfil de outro usuário.
# A manutenção agendada roda em segundo plano com o usuário logado e sem elevação, então não há quem aprove o pedido.
# A verificação rápida só lê e é feita para scripts: reabrir como Administrador abriria outra janela e perderia a saída.
if ($startupProfile -ne "Servidor" -and $Action -notin "Shortcut", "ScheduledMaintenance", "Check") {
    Restart-WinForgeAsAdministrator -ScriptPath $PSCommandPath -ExtraArguments $relaunchArguments
}

# --- Execução ----------------------------------------------------------------------------------------
$exitCode = 0

# A verificação rápida não grava log: a saída precisa ficar limpa e uma tarefa que roda sempre não deve encher a pasta.
if ($Action -ne "Check") {
    [void](Start-WinForgeLogging)
}

try {
    if ($Action -eq "Report") {
        Write-Host (Get-WinForgeText 'Gerando relatório...') -ForegroundColor Cyan

        if ($CompleteReport) {
            Write-Host (Get-WinForgeText 'Relatório local completo: traz nome do usuário e do PC, caminhos, rede, seriais e e-mails. Confira antes de enviar a alguém. Senhas e chaves nunca entram.') -ForegroundColor Yellow
        }

        $report = Export-WinForgeReport -Directory $ReportDirectory -LocalComplete:$CompleteReport
        Write-Host (Get-WinForgeText 'HTML : {0}' "$($report.Html)") -ForegroundColor Green

        # O HTML vale sozinho; a cópia em texto que não pôde ser gravada é avisada, sem esconder o HTML salvo.
        if ($report.Text) { Write-Host (Get-WinForgeText 'Texto: {0}' "$($report.Text)") -ForegroundColor Green }
        else { Write-Host (Get-WinForgeText 'Texto: não foi gravado ({0})' "$($report.TextProblem)") -ForegroundColor Yellow }

        if ($PauseAtEnd) {
            Write-Host ""
            Wait-WinForgeKey -Message (Get-WinForgeText 'Pressione qualquer tecla para fechar...')
        }
    }
    elseif ($Action -eq "ScheduledMaintenance") {
        # Mutação sem tela: Servidor recusa e Tecnico também (não há quem confirme numa tarefa).
        if ((Get-WinForgeProfile) -ne "Casa") {
            Write-WinForgeProfileLog -Message "RECUSADO perfil=$(Get-WinForgeProfile) acao=ScheduledMaintenance"
            Write-Host (Get-WinForgeText 'A manutenção agendada altera o sistema e não roda no perfil {0}.' "$(Get-WinForgeProfile)") -ForegroundColor Red
            $exitCode = 1
        }
        else {
            $scheduled = @(Invoke-WinForgeScheduledMaintenance) | Select-Object -Last 1

            if ($scheduled.Kind -eq "Failed") {
                $exitCode = 1
            }
        }
    }
    elseif ($Action -eq "Check") {
        $check = Get-WinForgeCheckReport

        if ($Json) {
            Write-Output (ConvertTo-WinForgeCheckJson -Report $check)
        }
        else {
            Show-WinForgeCheckReport -Report $check
        }

        $exitCode = [int]$check.ExitCode
    }
    elseif ($Action -eq "Shortcut") {
        if (-not (Confirm-WinForgeProfileMutation -Access "Mutation" -Name "New-WinForgeAppShortcut" -Label (Get-WinForgeText 'Criar o atalho do TechInfoCare'))) {
            $exitCode = 1
            $shortcut = $null
        }
        else {
            # O comando explícito de criar o atalho é a aprovação: o contexto autoriza o -Embedded sem nova pergunta.
            $planToken = Start-WinForgeApprovedPlan -Name "Atalho" -ItemIds @("shortcut")
            try { $shortcut = New-WinForgeAppShortcut -Location Desktop -Embedded -PassThru }
            finally { Stop-WinForgeApprovedPlan -Token $planToken }
        }

        if ($null -ne $shortcut -and $shortcut.Kind -eq "Failed") {
            $exitCode = 1
        }
    }
    else {
        # Sem isto, a janela do terminal se chamaria "Administrador: C:\Windows\System32\...\powershell.exe".
        try { $Host.UI.RawUI.WindowTitle = "TechInfoCare" } catch { Write-Verbose "Título da janela: $($_.Exception.Message)" }

        try { Add-WinForgeOpenTime -Kind "Console" -Seconds ((Get-Date) - (Get-Process -Id $PID).StartTime).TotalSeconds } catch { Write-Verbose "Tempo de abertura: $($_.Exception.Message)" }

        Show-WinForgeMainMenu
    }
}
catch {
    $exitCode = $failureCode
    Write-Host ""
    $failure = $_.Exception.Message
    # Sem o motivo legível (o módulo que falhou pode ser o dele), vai a mensagem original.
    try { $failure = ConvertTo-WinForgeReadableError -Text $failure } catch { Write-Verbose "Motivo legível: $($_.Exception.Message)" }
    Write-Host (Get-WinForgeText 'O TechInfoCare encontrou um erro e precisa fechar: {0}' "$failure") -ForegroundColor Red

    # Aberto pelo TechInfoCare-Console.cmd (TECHINFOCARE_FROM_CMD), quem pausa é o .cmd, uma vez só.
    if (($PauseAtEnd -or $Action -eq "Menu") -and ($env:TECHINFOCARE_FROM_CMD -ne "1" -and $env:WINFORGE_FROM_CMD -ne "1")) {
        Wait-WinForgeKey -Message (Get-WinForgeText 'Pressione qualquer tecla para fechar...')
    }
}
finally {
    Stop-WinForgeLogging
}

# Uma leitura presa no Windows não pode segurar quem chamou (uma tarefa agendada, um script).
Stop-WinForgeStuckProcess -ExitCode $exitCode

exit $exitCode
