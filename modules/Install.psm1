# SPDX-License-Identifier: GPL-3.0-only
# Copyright (C) 2026 Guilherme Henn

# Instalação do TechInfoCare: copiar os arquivos de uma versão para a pasta do TechInfoCare (instalar e atualizar a partir de
# uma cópia local, com volta ao que era se algo falhar), a entrada em Aplicativos instalados e a desinstalação. Quem
# usa é o TechInfoCare.Setup.ps1. Sem atualização pela internet (TechInfoCare 4, Fase 2, lote 1): versão nova entra pelo
# TechInfoCare-Setup.cmd da pasta dela.
#
# Os arquivos do TechInfoCare são os da raiz (TechInfoCare*.cmd, TechInfoCare.*.ps1, README*.md, CHANGELOG.md, LICENSE e o
# SHA256SUMS.txt e o MANIFEST.sha256 do zip, e o TechInfoCare.cer público quando a cópia é assinada) e os das pastas modules, gui, lang, assets e brand. Os padrões WinForge.* entram só para a
# troca/desinstalação reconhecerem arquivos de uma cópia antiga na mesma pasta. Só eles são trocados ou apagados: o que a pessoa
# puser na pasta fica. O tools\New-TechInfoCarePackage.ps1 monta o zip da versão com esta mesma lista.

$script:WinForgeUninstallKey = "HKLM:\Software\Microsoft\Windows\CurrentVersion\Uninstall\TechInfoCare"
$script:WinForgePackageFolders = @("modules", "gui", "lang", "assets", "brand")
$script:WinForgePackageRootFiles = @("TechInfoCare*.cmd", "TechInfoCare.*.ps1", "WinForge.cmd", "WinForge-*.cmd", "WinForge.*.ps1", "README*.md", "CHANGELOG.md", "LICENSE", "SHA256SUMS.txt", "MANIFEST.sha256", "TechInfoCare.cer")
$script:WinForgePublisher = "2HBorges"
# Fica na pasta do TechInfoCare só durante a troca dos arquivos (Write-WinForgeSwapMarker). O nome também está no começo
# dos scripts que abrem o TechInfoCare, que rodam sem os módulos: com a marca presente, eles não abrem e mandam reinstalar
# pelo TechInfoCare-Setup.cmd de uma cópia completa (nada roda sozinho a partir da marca).
$script:WinForgeSwapMarkerName = "TechInfoCare.troca.json"


# ---------------------------------------------------------------------------
# O pacote
# ---------------------------------------------------------------------------

function ConvertTo-WinForgeVersion {
    # "v3.7", "Build 3.7" e "3.7.0" viram o mesmo [version] (sem componentes -1, que fariam 3.7 ser menor que 3.7.0).
    # Texto sem número vira $null.
    param (
        [string]$Text
    )

    if ([string]::IsNullOrWhiteSpace($Text)) {
        return $null
    }

    # O primeiro número com ponto que não é pedaço de outro: em "TechInfoCare 2026 v3.45" é 3.45 (e não 2026), e ".44"
    # sozinho não é versão. Sem ponto, só um número que é o texto inteiro ("v4", "Build 4").
    $match = [regex]::Match($Text, '(?<![0-9.])v?([0-9]+\.[0-9]+(?:\.[0-9]+){0,2})(?![0-9.])')

    if ($match.Success) {
        $value = $match.Groups[1].Value
    }
    elseif ($Text -match '^\s*(?:v|Build\s+)?([0-9]+)\s*$') {
        $value = "$($Matches[1]).0"
    }
    else {
        return $null
    }

    $parsed = $null

    if (-not [version]::TryParse($value, [ref]$parsed)) {
        return $null
    }

    return (New-Object System.Version -ArgumentList $parsed.Major, $parsed.Minor, ([Math]::Max($parsed.Build, 0)), ([Math]::Max($parsed.Revision, 0)))
}


function Get-WinForgeFullPath {
    # O caminho completo, sem a barra do fim: duas grafias da mesma pasta ("C:\TechInfoCare\" e "C:\techinfocare") comparam iguais.
    param ([Parameter(Mandatory)][string]$Path)

    return ([System.IO.Path]::GetFullPath($Path)).TrimEnd([char[]]@('\', '/'))
}


function Test-WinForgeSamePath {
    param ([string]$Path, [string]$Other)

    if ([string]::IsNullOrWhiteSpace($Path) -or [string]::IsNullOrWhiteSpace($Other)) { return $false }

    return ((Get-WinForgeFullPath -Path $Path) -ieq (Get-WinForgeFullPath -Path $Other))
}


function Test-WinForgePathInside {
    # Se Path está dentro de Folder (ou é a própria pasta).
    param ([string]$Path, [string]$Folder)

    if ([string]::IsNullOrWhiteSpace($Path) -or [string]::IsNullOrWhiteSpace($Folder)) { return $false }

    $full = Get-WinForgeFullPath -Path $Path
    $base = Get-WinForgeFullPath -Path $Folder

    return ($full -ieq $base -or $full.StartsWith($base + [System.IO.Path]::DirectorySeparatorChar, [StringComparison]::OrdinalIgnoreCase))
}


function Get-WinForgePackageFiles {
    # Os arquivos do TechInfoCare numa pasta, como caminhos relativos a ela (modules\Core.psm1). Lista vazia se a pasta não existe.
    param ([Parameter(Mandatory)][string]$Root)

    if (-not (Test-Path -LiteralPath $Root -PathType Container)) { return @() }

    $base = Get-WinForgeFullPath -Path $Root
    $files = New-Object System.Collections.Generic.List[string]

    foreach ($pattern in $script:WinForgePackageRootFiles) {
        # O -like confirma o nome: o -Filter do Windows também compara com o nome curto (8.3) do arquivo.
        foreach ($file in @(Get-ChildItem -LiteralPath $base -Filter $pattern -File -Force -ErrorAction SilentlyContinue | Where-Object { $_.Name -like $pattern })) {
            if (-not $files.Contains($file.Name)) { $files.Add($file.Name) }
        }
    }

    foreach ($folder in $script:WinForgePackageFolders) {
        $path = Join-Path $base $folder

        if (-not (Test-Path -LiteralPath $path -PathType Container)) { continue }

        foreach ($file in @(Get-ChildItem -LiteralPath $path -Recurse -File -Force -ErrorAction Stop)) {
            $files.Add($file.FullName.Substring($base.Length + 1))
        }
    }

    return @($files | Sort-Object -Unique)
}


function Get-WinForgePackageBuild {
    # A versão escrita no Core.psm1 de uma pasta do TechInfoCare ("" quando não dá para ler).
    param ([Parameter(Mandatory)][string]$Root)

    try {
        $core = Join-Path (Join-Path $Root "modules") "Core.psm1"
        $match = [regex]::Match([System.IO.File]::ReadAllText($core, [System.Text.Encoding]::UTF8), '\$script:WinForgeBuild\s*=\s*"([0-9.]+)"')

        if ($match.Success) { return $match.Groups[1].Value }
    }
    catch {
        Write-Verbose "Versão do pacote: $($_.Exception.Message)"
    }

    return ""
}


function Test-WinForgePackageFolder {
    # Se a pasta tem um TechInfoCare inteiro (os scripts de entrada e os módulos): só uma pasta assim vira instalação.
    param ([Parameter(Mandatory)][string]$Root)

    foreach ($name in @("TechInfoCare.Gui.ps1", "TechInfoCare.Console.ps1", "TechInfoCare.cmd", "modules\Modules.psd1", "modules\Core.psm1", "gui\MainWindow.xaml")) {
        $path = $Root

        foreach ($part in ($name -split '\\')) { $path = Join-Path $path $part }

        if (-not (Test-Path -LiteralPath $path -PathType Leaf)) { return $false }
    }

    return $true
}


# ---------------------------------------------------------------------------
# A troca dos arquivos
# ---------------------------------------------------------------------------

function Sync-WinForgeFile {
    # Manda o Windows gravar no disco, agora, o que ainda está na memória dele: sem isto, uma queda de energia logo depois de
    # uma cópia deixa um arquivo com o tamanho certo e só zeros.
    param ([Parameter(Mandatory)][string]$Path)

    $stream = [System.IO.File]::Open($Path, [System.IO.FileMode]::Open, [System.IO.FileAccess]::ReadWrite, [System.IO.FileShare]::Read)
    try { $stream.Flush($true) } finally { $stream.Dispose() }
}


function Invoke-WinForgeFileStep {
    <#
    Faz um passo da troca dos arquivos (Step: copiar, apagar ou ler um deles) e, se o Windows recusa, tenta de novo: o
    antivírus, o backup e o OneDrive seguram um arquivo por instantes. Clock soma só a espera, a da troca inteira, e desiste
    em Seconds. Um disco cheio não melhora esperando. Desistindo por um arquivo em uso, o erro sai no idioma do TechInfoCare,
    com o nome dele (Name).
    #>
    param (
        [Parameter(Mandatory)][scriptblock]$Step,
        [Parameter(Mandatory)][string]$Name,
        [Parameter(Mandatory)][System.Diagnostics.Stopwatch]$Clock,
        [double]$Seconds = 10
    )

    try {
        while ($true) {
            try {
                & $Step
                return
            }
            catch {
                # Os códigos do Windows: 32 e 33, em uso por outro programa; 39 e 112, disco cheio.
                $code = $_.Exception.GetBaseException().HResult -band 0xFFFF

                if ($code -in @(39, 112) -or $Clock.Elapsed.TotalSeconds -ge $Seconds) {
                    if ($code -in @(32, 33)) { throw (Get-WinForgeText 'outro programa está usando o arquivo {0}' "$Name") }
                    throw
                }

                Write-Verbose "Tentar de novo ($Name): $($_.Exception.Message)"
                $Clock.Start()
                Start-Sleep -Milliseconds 250
            }
        }
    }
    finally {
        $Clock.Stop()
    }
}


function Test-WinForgeSameFile {
    # Se os dois arquivos têm o mesmo conteúdo. Um arquivo que outro programa segura, sem deixar ler, vale pelo tamanho e pela
    # data: uma cópia guarda a data do original.
    param ([Parameter(Mandatory)][string]$Path, [Parameter(Mandatory)][string]$Other)

    $one = New-Object System.IO.FileInfo($Path)
    $two = New-Object System.IO.FileInfo($Other)

    if (-not $one.Exists -or -not $two.Exists -or $one.Length -ne $two.Length) { return $false }

    try {
        return ((Get-FileHash -LiteralPath $Path -Algorithm SHA256 -ErrorAction Stop).Hash -eq (Get-FileHash -LiteralPath $Other -Algorithm SHA256 -ErrorAction Stop).Hash)
    }
    catch {
        Write-Verbose "Comparar $(Split-Path -Leaf $Path): $($_.Exception.Message)"
        return ($one.LastWriteTimeUtc -eq $two.LastWriteTimeUtc)
    }
}


function Copy-WinForgeFile {
    <#
    Copia um arquivo por cima de outro, criando a pasta; um arquivo somente leitura no destino não impede a troca. A cópia
    é gravada ao lado, vai para o disco e só então toma o lugar do arquivo: se o PC desligar ou o disco encher no meio,
    ele está inteiro, o de antes ou o novo. Onde o Windows não troca assim (alguns discos de rede), copia por cima.
    #>
    param ([Parameter(Mandatory)][string]$From, [Parameter(Mandatory)][string]$To)

    $folder = Split-Path -Parent $To
    if (-not (Test-Path -LiteralPath $folder)) { [void](New-Item -ItemType Directory -Path $folder -Force -ErrorAction Stop) }

    if ([System.IO.File]::Exists($To)) { [System.IO.File]::SetAttributes($To, [System.IO.FileAttributes]::Normal) }

    $beside = "$To.novo"

    try {
        [System.IO.File]::Copy($From, $beside, $true)
        [System.IO.File]::SetAttributes($beside, [System.IO.FileAttributes]::Normal)
        try { Sync-WinForgeFile -Path $beside } catch { Write-Verbose "Gravar no disco: $($_.Exception.Message)" }

        try {
            if ([System.IO.File]::Exists($To)) { [System.IO.File]::Replace($beside, $To, [NullString]::Value) } else { [System.IO.File]::Move($beside, $To) }
        }
        catch {
            Write-Verbose "Troca de $(Split-Path -Leaf $To): $($_.Exception.Message)"
            [System.IO.File]::Copy($From, $To, $true)
        }
    }
    finally {
        try { [System.IO.File]::Delete($beside) } catch { Write-Verbose "Cópia ao lado: $($_.Exception.Message)" }
    }
}


function Get-WinForgeSwapMarkerPath {
    param ([Parameter(Mandatory)][string]$Root)

    return (Join-Path $Root $script:WinForgeSwapMarkerName)
}


function Read-WinForgeSwapMarker {
    # A troca de arquivos que começou nesta pasta e não terminou (o PC desligou no meio): Source, Backup, From e Agent, e o
    # texto do arquivo (Text). $null quando não há, ou quando ele não se lê (a troca nem começou).
    param ([Parameter(Mandatory)][string]$Root)

    $path = Get-WinForgeSwapMarkerPath -Root $Root
    if (-not [System.IO.File]::Exists($path)) { return $null }

    try {
        $text = [System.IO.File]::ReadAllText($path)
        $swap = ($text -split "\r?\n")[0] | ConvertFrom-Json
        if ([string]::IsNullOrWhiteSpace([string](Get-WinForgeJsonValue -Object $swap -Name "Source" -Default ""))) { return $null }

        return [PSCustomObject]@{
            Text   = $text
            Source = [string]$swap.Source
            Backup = [string](Get-WinForgeJsonValue -Object $swap -Name "Backup" -Default "")
            From   = [string](Get-WinForgeJsonValue -Object $swap -Name "From" -Default "")
            Agent  = [bool](Get-WinForgeJsonValue -Object $swap -Name "Agent" -Default $false)
        }
    }
    catch {
        Write-Verbose "Troca dos arquivos: $($_.Exception.Message)"
        return $null
    }
}


function Write-WinForgeSwapMarker {
    <#
    Anota na pasta do TechInfoCare que a troca dos arquivos vai começar, já gravado no disco, e devolve o arquivo aberto: quem
    abre o TechInfoCare enquanto isso sabe que ela está acontecendo e não abre. Numa troca retomada pelo instalador local, as
    tentativas anotadas (as linhas depois da primeira) continuam.
    #>
    param (
        [Parameter(Mandatory)][string]$Root,
        [Parameter(Mandatory)][string]$Source,
        [Parameter(Mandatory)][string]$Backup,
        [string]$From = "",
        [bool]$Agent = $false,
        $Pending = $null
    )

    $path = Get-WinForgeSwapMarkerPath -Root $Root
    $line = ConvertTo-Json -Compress -InputObject ([ordered]@{ Source = $Source; Backup = $Backup; From = $From; Agent = $Agent })
    $tries = $(if ($null -ne $Pending) { @(([string]$Pending.Text -split "\r?\n") | Select-Object -Skip 1 | Where-Object { $_ }) } else { @() })

    # Gravado ao lado e trocado inteiro, como os outros arquivos: nunca fica pela metade.
    $beside = "$path.tmp"
    [System.IO.File]::WriteAllText($beside, "$((@($line) + $tries) -join "`r`n")`r`n", (New-Object System.Text.UTF8Encoding($false)))
    Copy-WinForgeFile -From $beside -To $path
    [System.IO.File]::Delete($beside)

    return [System.IO.File]::Open($path, [System.IO.FileMode]::Open, [System.IO.FileAccess]::Read, [System.IO.FileShare]::Read)
}


function Install-WinForgeFiles {
    <#
    Troca os arquivos do TechInfoCare da pasta Target pelos da pasta Source, como uma coisa só: primeiro guarda em
    BackupFolder uma cópia de cada arquivo do TechInfoCare que está em Target; depois copia os novos, apaga os que a versão
    nova não tem e confere cada um pelo SHA-256. Um arquivo em uso por outro programa ganha alguns segundos
    (Invoke-WinForgeFileStep). Se qualquer passo falha, tudo volta ao que era (os arquivos novos saem, os guardados voltam).
    Devolve Ok, Copied, Removed, Error, RolledBack e RollbackFailed (algum arquivo não voltou: a cópia guardada continua em
    BackupFolder; o que a troca não chegou a mudar conta como de volta).

    Se o PC desliga no meio, o TechInfoCare.troca.json fica na pasta (Write-WinForgeSwapMarker) e o TechInfoCare não abre: a
    pessoa roda o TechInfoCare-Setup.cmd da cópia nova de novo, e esta troca recomeça daqui. A cópia guardada na primeira vez
    é reaproveitada: a pasta agora tem arquivos das duas versões, e guardá-los por cima perderia a de antes. FromBuild
    (a versão da pasta) e AgentWasOpen (o monitor aberto) vão nele.
    #>
    param (
        [Parameter(Mandatory)][string]$Source,
        [Parameter(Mandatory)][string]$Target,
        [Parameter(Mandatory)][string]$BackupFolder,
        [string]$FromBuild = "",
        [switch]$AgentWasOpen
    )

    $result = [PSCustomObject]@{ Ok = $false; Copied = 0; Removed = 0; Error = ""; RolledBack = $false; RollbackFailed = $false; BackupFolder = $BackupFolder }

    $from = Get-WinForgeFullPath -Path $Source
    $to = Get-WinForgeFullPath -Path $Target
    $backup = Get-WinForgeFullPath -Path $BackupFolder

    if ($from -ieq $to) {
        $result.Error = (Get-WinForgeText 'a versão nova já está nesta pasta')
        return $result
    }

    if (-not (Test-WinForgePackageFolder -Root $from)) {
        $result.Error = (Get-WinForgeText 'a pasta da versão nova não tem todos os arquivos do TechInfoCare')
        return $result
    }

    # Integridade antes de tocar em qualquer arquivo: com manifesto na cópia nova, todos os arquivos dela conferem
    # agora, ou nada é instalado. Sem manifesto (clone de desenvolvimento), segue com o aviso no log de confiança e
    # sem desbloquear arquivo nenhum no fim: desbloqueio só depois de o manifesto conferir inteiro.
    $integrity = Test-WinForgePackageIntegrity -Root $from
    $manifestVerified = ($integrity.Status -eq "Ok")

    if ($integrity.Status -eq "Failed") {
        $detail = $(if ([string]::IsNullOrWhiteSpace([string]$integrity.Detail)) { "manifesto ilegivel" } else { [string]$integrity.Detail })
        Write-WinForgeTrustLog -Message "INSTALACAO-RECUSADA integridade detalhe=$detail origem=$from"
        $result.Error = (Get-WinForgeText 'a conferência de integridade da cópia nova falhou ({0}); nada foi instalado' "$detail")
        return $result
    }

    if ($integrity.Status -eq "MissingManifest") {
        Write-WinForgeTrustLog -Message "INSTALACAO-SEM-MANIFESTO origem=$from (clone de desenvolvimento ou copia antiga)"
    }
    else {
        Write-WinForgeTrustLog -Message "INSTALACAO-INTEGRIDADE-OK arquivos-conferidos=$($integrity.Checked) origem=$from"
    }

    if ((Test-WinForgePathInside -Path $backup -Folder $to) -or (Test-WinForgePathInside -Path $backup -Folder $from)) {
        $result.Error = (Get-WinForgeText 'a pasta da cópia de segurança não pode ficar dentro da pasta do TechInfoCare')
        return $result
    }

    # A cópia de antes só serve se está inteira e, com o TechInfoCare em Arquivos de Programas, numa pasta que só o
    # Administrador altera: em %LOCALAPPDATA%, um programa da conta poderia ter mexido nela desde então.
    $pending = Read-WinForgeSwapMarker -Root $to
    $programFiles = (Get-WinForgeProgramFilesFolders).Native
    $reuse = ($null -ne $pending -and (Test-WinForgeSamePath -Path $pending.Backup -Other $backup) -and (Test-WinForgePackageFolder -Root $backup) -and
        ((Test-WinForgePathInside -Path $backup -Folder $programFiles) -or -not (Test-WinForgePathInside -Path $to -Folder $programFiles)))

    $hold = $null
    $newFiles = @()
    $oldFiles = @()
    $written = New-Object System.Collections.Generic.List[string]
    $removed = New-Object System.Collections.Generic.List[string]
    $clock = New-Object System.Diagnostics.Stopwatch

    try {
        # Os scripts que abrem o TechInfoCare vão primeiro: são eles que reconhecem uma troca que parou no meio.
        $newFiles = @(Get-WinForgePackageFiles -Root $from | Sort-Object -Property @{ Expression = { $(if ($_ -like "TechInfoCare.*.ps1" -or $_ -like "WinForge.*.ps1") { 0 } else { 1 }) } }, @{ Expression = { $_ } })
        $present = @(Get-WinForgePackageFiles -Root $to)
        $oldFiles = $(if ($reuse) { @(Get-WinForgePackageFiles -Root $backup) } else { $present })

        if (-not (Test-Path -LiteralPath $to)) { [void](New-Item -ItemType Directory -Path $to -Force -ErrorAction Stop) }

        if (-not $reuse) {
            Remove-WinForgeFolder -Path $backup
            [void](New-Item -ItemType Directory -Path $backup -Force -ErrorAction Stop)

            foreach ($relative in $oldFiles) {
                Invoke-WinForgeFileStep -Name $relative -Clock $clock -Step { Copy-WinForgeFile -From (Join-Path $to $relative) -To (Join-Path $backup $relative) }
            }
        }

        # Com a cópia guardada e a versão nova no disco, a troca pode parar em qualquer ponto e ser terminada depois. Numa
        # pasta sem o TechInfoCare, não há duas versões para misturar.
        if ($present.Count -gt 0) {
            foreach ($relative in $newFiles) {
                try { Sync-WinForgeFile -Path (Join-Path $from $relative) } catch { Write-Verbose "Gravar no disco: $($_.Exception.Message)" }
            }

            $hold = Write-WinForgeSwapMarker -Root $to -Source $from -Backup $backup -From $FromBuild -Agent ([bool]$AgentWasOpen) -Pending $pending
        }

        # Cada arquivo entra na lista do que volta antes de ser tocado: uma cópia que falha no meio (o disco cheio) já
        # apagou ou cortou o arquivo de antes, e ele também precisa voltar.
        foreach ($relative in $newFiles) {
            $written.Add($relative)
            Invoke-WinForgeFileStep -Name $relative -Clock $clock -Step { Copy-WinForgeFile -From (Join-Path $from $relative) -To (Join-Path $to $relative) }
        }

        foreach ($relative in @($oldFiles + $present | Select-Object -Unique | Where-Object { $newFiles -notcontains $_ })) {
            $path = Join-Path $to $relative
            $removed.Add($relative)
            if (-not [System.IO.File]::Exists($path)) { continue }

            Invoke-WinForgeFileStep -Name $relative -Clock $clock -Step {
                [System.IO.File]::SetAttributes($path, [System.IO.FileAttributes]::Normal)
                [System.IO.File]::Delete($path)
            }
        }

        foreach ($relative in $newFiles) {
            $expected = (Get-FileHash -LiteralPath (Join-Path $from $relative) -Algorithm SHA256 -ErrorAction Stop).Hash
            $actual = Invoke-WinForgeFileStep -Name $relative -Clock $clock -Step { (Get-FileHash -LiteralPath (Join-Path $to $relative) -Algorithm SHA256 -ErrorAction Stop).Hash }

            if ($expected -ne $actual) { throw (Get-WinForgeText 'o arquivo {0} não foi gravado como devia' "$relative") }
        }

        # A marca de "baixado da internet" faria o Windows perguntar antes de cada script. O desbloqueio é por arquivo
        # instalado, nunca da pasta inteira, e só quando o manifesto da cópia nova conferiu inteiro antes da cópia:
        # sem manifesto, nada é desbloqueado (o Bypass de processo cobre a cópia não assinada, e a assinada roda
        # AllSigned). Sem a linha de cada arquivo no log detalhado do instalador: só o que falhar.
        if ($manifestVerified) {
            foreach ($relative in $newFiles) {
                try { Unblock-File -LiteralPath (Join-Path $to $relative) -ErrorAction Stop -Verbose:$false } catch { Write-Verbose "Desbloqueio: $($_.Exception.Message)" }
            }
        }

        $result.Ok = $true
        $result.Copied = $written.Count
        $result.Removed = $removed.Count
    }
    catch {
        $result.Error = Get-WinForgeErrorReason -ErrorRecord $_
        $result.RolledBack = $true

        # Na ordem contrária: os scripts que abrem o TechInfoCare são os últimos a voltar. Numa troca retomada, voltam
        # todos, e não só os que esta mexeu.
        $back = @($(if ($reuse) { @($newFiles) + @($oldFiles | Where-Object { $newFiles -notcontains $_ }) } else { @($written) + @($removed) }))
        [array]::Reverse($back)
        $clock.Reset()

        foreach ($relative in $back) {
            $path = Join-Path $to $relative
            $saved = Join-Path $backup $relative

            try {
                if ($oldFiles -contains $relative) {
                    # O arquivo em uso que parou a troca não chegou a mudar: já está como antes.
                    if (Test-WinForgeSameFile -Path $path -Other $saved) { continue }

                    Invoke-WinForgeFileStep -Name $relative -Clock $clock -Step { Copy-WinForgeFile -From $saved -To $path }
                }
                elseif ([System.IO.File]::Exists($path)) {
                    Invoke-WinForgeFileStep -Name $relative -Clock $clock -Step {
                        [System.IO.File]::SetAttributes($path, [System.IO.FileAttributes]::Normal)
                        [System.IO.File]::Delete($path)
                    }
                }
            }
            catch {
                Write-Verbose "Não voltou ($relative): $($_.Exception.Message)"
                $result.RollbackFailed = $true
            }
        }
    }

    # A pasta está inteira, na versão nova ou na de antes: a troca acabou. O arquivo fica se algo não voltou e quando esta
    # troca começou de uma pasta já misturada, sem a cópia de antes: com o texto que ela tinha.
    if ($null -ne $hold) { $hold.Dispose() }

    try {
        $marker = Get-WinForgeSwapMarkerPath -Root $to

        if ($result.Ok -or (-not $result.RollbackFailed -and ($null -eq $pending -or $reuse))) { [System.IO.File]::Delete($marker) }
        elseif ($null -ne $pending -and -not $reuse) { [System.IO.File]::WriteAllText($marker, $pending.Text, (New-Object System.Text.UTF8Encoding($false))) }
    }
    catch {
        Write-Verbose "Troca dos arquivos: $($_.Exception.Message)"
    }

    return $result
}


# ---------------------------------------------------------------------------
# Aplicativos instalados
# ---------------------------------------------------------------------------

function Get-WinForgeInstallRegistration {
    # A entrada do TechInfoCare em Aplicativos instalados: Location (a pasta) e Version, ou $null quando não está instalado.
    try {
        if (-not (Test-Path -LiteralPath $script:WinForgeUninstallKey)) { return $null }

        $key = Get-ItemProperty -LiteralPath $script:WinForgeUninstallKey -ErrorAction Stop
        $location = [string](Get-WinForgeJsonValue -Object $key -Name "InstallLocation" -Default "")

        if ([string]::IsNullOrWhiteSpace($location)) { return $null }

        return [PSCustomObject]@{ Location = $location.TrimEnd('\'); Version = [string](Get-WinForgeJsonValue -Object $key -Name "DisplayVersion" -Default "") }
    }
    catch {
        return $null
    }
}


function Test-WinForgeInstalledHere {
    # Se esta cópia do TechInfoCare é a que está em Aplicativos instalados.
    param ([string]$Root = (Get-WinForgeAppRoot))

    $registration = Get-WinForgeInstallRegistration

    return ($null -ne $registration -and (Test-WinForgeSamePath -Path $registration.Location -Other $Root))
}


function Get-WinForgeFolderSizeKb {
    param ([Parameter(Mandatory)][string]$Root)

    $bytes = 0L

    foreach ($relative in @(Get-WinForgePackageFiles -Root $Root)) {
        try { $bytes += (Get-Item -LiteralPath (Join-Path $Root $relative) -Force).Length } catch { Write-Verbose "Tamanho: $($_.Exception.Message)" }
    }

    return [int][Math]::Ceiling($bytes / 1KB)
}


function Register-WinForgeInstall {
    # Grava a entrada em Aplicativos instalados (Configurações > Aplicativos), de onde o TechInfoCare se desinstala.
    param (
        [Parameter(Mandatory)][string]$Root,
        [Parameter(Mandatory)][string]$Build
    )

    $setup = Join-Path $Root "TechInfoCare.Setup.ps1"
    $uninstall = "$(ConvertTo-WinForgeCommandLineArgument -Value (Get-WinForgePowerShellPath)) $(Get-WinForgeLaunchArguments -ScriptPath $setup -ExtraArguments '-Uninstall')"

    if (-not (Test-Path -LiteralPath $script:WinForgeUninstallKey)) { [void](New-Item -Path $script:WinForgeUninstallKey -Force -ErrorAction Stop) }

    $values = [ordered]@{
        DisplayName     = "TechInfoCare"
        DisplayVersion  = $Build
        Publisher       = $script:WinForgePublisher
        InstallLocation = $Root
        DisplayIcon     = (Join-Path (Join-Path $Root "assets") "TechInfoCare.ico")
        UninstallString = $uninstall
        InstallDate     = (Get-Date).ToString("yyyyMMdd", [System.Globalization.CultureInfo]::InvariantCulture)
    }

    # Sem endereços do autor original na entrada (TechInfoCare 4, Fase 2, lote 1): os que uma instalação anterior
    # gravou saem aqui.
    foreach ($stale in @("URLInfoAbout", "HelpLink", "URLUpdateInfo")) {
        Remove-ItemProperty -LiteralPath $script:WinForgeUninstallKey -Name $stale -ErrorAction SilentlyContinue
    }

    foreach ($name in $values.Keys) {
        Set-ItemProperty -LiteralPath $script:WinForgeUninstallKey -Name $name -Value ([string]$values[$name]) -Type String -ErrorAction Stop
    }

    foreach ($flag in @("NoModify", "NoRepair")) {
        Set-ItemProperty -LiteralPath $script:WinForgeUninstallKey -Name $flag -Value 1 -Type DWord -ErrorAction Stop
    }

    Set-ItemProperty -LiteralPath $script:WinForgeUninstallKey -Name "EstimatedSize" -Value (Get-WinForgeFolderSizeKb -Root $Root) -Type DWord -ErrorAction Stop
}


function Unregister-WinForgeInstall {
    if (Test-Path -LiteralPath $script:WinForgeUninstallKey) { Remove-Item -LiteralPath $script:WinForgeUninstallKey -Recurse -Force -ErrorAction Stop }
}


# ---------------------------------------------------------------------------
# Atalhos e processos de uma pasta do TechInfoCare
# ---------------------------------------------------------------------------

function Get-WinForgeCommonShortcutPaths {
    # Os atalhos para todos os usuários que o instalador cria: Menu Iniciar e Área de Trabalho.
    $paths = @()

    foreach ($special in @("CommonPrograms", "CommonDesktopDirectory")) {
        try {
            $folder = [string][Environment]::GetFolderPath($special)
            if ($folder) { $paths += [PSCustomObject]@{ Id = $(if ($special -eq "CommonPrograms") { "StartMenu" } else { "Desktop" }); Folder = $folder; Path = (Join-Path $folder "TechInfoCare.lnk") } }
        }
        catch {
            Write-Verbose "Pasta comum: $($_.Exception.Message)"
        }
    }

    return @($paths)
}


function Test-WinForgeInstallerShortcut {
    # Se o atalho do instalador (para todos os usuários) no lugar Id (Desktop ou StartMenu) abre o TechInfoCare da pasta Root.
    param (
        [Parameter(Mandatory)][string]$Id,
        [string]$Root = (Get-WinForgeAppRoot)
    )

    $place = @(Get-WinForgeCommonShortcutPaths | Where-Object { $_.Id -eq $Id })[0]
    if ($null -eq $place) { return $false }

    return (Test-WinForgeShortcutOpens -Path $place.Path -Root $Root)
}


function Get-WinForgeInstallStateText {
    # Como esta cópia está, numa frase: instalada (com a entrada em Aplicativos, de onde se desinstala) ou aberta direto
    # da pasta extraída (com o TechInfoCare-Setup.cmd para instalar). Level: Normal ou Muted.
    $root = Get-WinForgeAppRoot

    if (Test-WinForgeInstalledHere -Root $root) {
        return [PSCustomObject]@{ Text = (Get-WinForgeText 'Instalado em {0}; para desinstalar, use Configurações > Aplicativos' "$root"); Level = "Normal" }
    }

    if (Test-Path -LiteralPath (Join-Path $root "TechInfoCare-Setup.cmd") -PathType Leaf) {
        return [PSCustomObject]@{ Text = (Get-WinForgeText 'Sem instalar; use Instalar o TechInfoCare, aqui no Sobre'); Level = "Muted" }
    }

    return [PSCustomObject]@{ Text = (Get-WinForgeText 'Sem instalar'); Level = "Muted" }
}


function Install-WinForgeApp {
    # Botão Instalar do Sobre (lote 24): instalado, mostra pasta e onde desinstala; sem instalar, abre o
    # instalador da própria pasta. Mutação: Servidor recusa no gate, Tecnico confirma no despacho.
    Enter-WinForgeAction -Title (Get-WinForgeText 'Instalar o TechInfoCare')
    $root = Get-WinForgeAppRoot
    if (Test-WinForgeInstalledHere -Root $root) {
        Write-WinForgeKeyValue -Label (Get-WinForgeText 'Pasta de instalação') -Value $root
        Write-WinForgeStatus -Type Info -Message (Get-WinForgeText 'Já está instalado. Para desinstalar, use Configurações > Aplicativos > TechInfoCare.')
        Exit-WinForgeAction -Result (New-WinForgeResult -Kind Ok -Detail (Get-WinForgeText 'já instalado em {0}' "$root"))
        return
    }
    $setup = Join-Path $root "TechInfoCare-Setup.cmd"
    if (-not (Test-Path -LiteralPath $setup -PathType Leaf)) {
        Write-WinForgeStatus -Type Error -Message (Get-WinForgeText 'O instalador não está nesta pasta. Baixe o pacote completo de novo.')
        Exit-WinForgeAction -Result (New-WinForgeResult -Kind Failed -Detail (Get-WinForgeText 'instalador não encontrado nesta pasta'))
        return
    }
    Start-Process -FilePath $setup -WorkingDirectory $root -ErrorAction Stop
    Write-WinForgeStatus -Type Success -Message (Get-WinForgeText 'O instalador abriu numa janela própria: escolha a pasta e clique Instalar.')
    Exit-WinForgeAction -Result (New-WinForgeResult -Kind Ok -Detail (Get-WinForgeText 'instalador aberto'))
}

function Test-WinForgeShortcutOpens {
    # Se o atalho abre o TechInfoCare desta pasta (um atalho que não pôde ser lido não conta).
    param ([Parameter(Mandatory)][string]$Path, [Parameter(Mandatory)][string]$Root)

    if (-not (Test-Path -LiteralPath $Path -PathType Leaf)) { return $false }

    try {
        $target = Get-WinForgeShortcutTarget -Path $Path
        $script = Join-Path $Root "TechInfoCare.Gui.ps1"

        return ($null -ne $target -and ([string]$target.Arguments).IndexOf($script, [StringComparison]::OrdinalIgnoreCase) -ge 0)
    }
    catch {
        return $false
    }
}


function Save-WinForgeInstallShortcut {
    # Grava (ou regrava) um atalho que abre o TechInfoCare da pasta Root.
    param ([Parameter(Mandatory)][string]$Path, [Parameter(Mandatory)][string]$Root)

    $launch = Get-WinForgeLaunchDefinition -Root $Root

    [void](Save-WinForgeShortcutFile -Path $Path -Target $launch.Executable -Arguments $launch.Arguments -WorkingDirectory $launch.WorkingDirectory `
            -IconLocation $launch.IconLocation -Description $launch.Description -AppId $launch.AppId)
}


function Get-WinForgeRunningCopies {
    <#
    Os processos que rodam o TechInfoCare da pasta Root (a janela, o menu de texto e o monitor), pela linha de comando. Cada
    um: ProcessId e Kind (Gui, Console ou Agent). Lista vazia quando não dá para ler. O próprio processo não entra.
    #>
    param ([Parameter(Mandatory)][string]$Root)

    $found = @()

    try {
        $processes = @(Get-CimInstance -ClassName Win32_Process -Filter "Name = 'powershell.exe' OR Name = 'pwsh.exe'" -OperationTimeoutSec 15 -ErrorAction Stop)
    }
    catch {
        return @()
    }

    foreach ($process in $processes) {
        if ([int]$process.ProcessId -eq $PID) { continue }

        $line = [string]$process.CommandLine

        foreach ($kind in @("Gui", "Console", "Agent")) {
            $scripts = @((Join-Path $Root "TechInfoCare.$kind.ps1"), (Join-Path $Root "WinForge.$kind.ps1"))

            if (@($scripts | Where-Object { $line.IndexOf($_, [StringComparison]::OrdinalIgnoreCase) -ge 0 }).Count -gt 0) {
                $found += [PSCustomObject]@{ ProcessId = [int]$process.ProcessId; Kind = $kind }
                break
            }
        }
    }

    return @($found)
}


# ---------------------------------------------------------------------------
# Cópia de segurança da instalação e limpeza de preparos antigos
# ---------------------------------------------------------------------------

function Get-WinForgeUpdateFolder {
    # Onde a instalação local guarda a cópia dos arquivos de antes ("anterior"), para voltar ao que era se algo falhar.
    return (Join-Path (Get-WinForgeDataPath) "update")
}


function Remove-WinForgeProtectedUpdateFolders {
    # Apaga as pastas que o atualizador antigo preparava (Arquivos de Programas\TechInfoCare-update-<guid>), na
    # desinstalação. Sem Administrador, não faz nada; o que não puder ser apagado agora fica para a próxima vez.
    if (-not (Test-WinForgeAdministrator)) { return }

    Get-ChildItem -LiteralPath (Get-WinForgeProgramFilesFolders).Native -Directory -Filter "TechInfoCare-update-*" -Force -ErrorAction SilentlyContinue |
        Where-Object { $_.Name -match '^TechInfoCare-update-[0-9a-f]{32}$' } |
        ForEach-Object { Remove-WinForgeFolder -Path $_.FullName -Quiet }
}


function Open-WinForgeCopy {
    # Abre a janela (ou o menu de texto) do TechInfoCare da pasta Root, numa execução nova.
    param (
        [Parameter(Mandatory)][string]$Root,
        [ValidateSet("Gui", "Console")][string]$Kind = "Gui",
        [string]$Page = ""
    )

    try {
        if ($Kind -eq "Console") {
            Start-Process -FilePath (Join-Path $Root "TechInfoCare-Console.cmd") -WorkingDirectory $Root -ErrorAction Stop
            return
        }

        $arguments = Get-WinForgeLaunchArguments -ScriptPath (Join-Path $Root 'TechInfoCare.Gui.ps1') -STA -Hidden
        if ($Page -match '^[a-z]+$') { $arguments += " -Page $Page" }

        Start-Process -FilePath (Get-WinForgePowerShellPath) -ArgumentList $arguments -WindowStyle Hidden -WorkingDirectory $Root -ErrorAction Stop
    }
    catch {
        Write-Verbose "Abrir o TechInfoCare: $($_.Exception.Message)"
    }
}


# ---------------------------------------------------------------------------
# Desinstalar
# ---------------------------------------------------------------------------

function Remove-WinForgeEmptyFolders {
    # Apaga as pastas do TechInfoCare que ficaram vazias (de dentro para fora) e, vazia, a própria pasta Root.
    param ([Parameter(Mandatory)][string]$Root)

    foreach ($folder in $script:WinForgePackageFolders) {
        $path = Join-Path $Root $folder
        if (-not (Test-Path -LiteralPath $path -PathType Container)) { continue }

        foreach ($child in @(Get-ChildItem -LiteralPath $path -Recurse -Directory -Force -ErrorAction SilentlyContinue | Sort-Object { $_.FullName.Length } -Descending)) {
            if (@(Get-ChildItem -LiteralPath $child.FullName -Force -ErrorAction SilentlyContinue).Count -eq 0) { Remove-Item -LiteralPath $child.FullName -Force -ErrorAction SilentlyContinue }
        }

        if (@(Get-ChildItem -LiteralPath $path -Force -ErrorAction SilentlyContinue).Count -eq 0) { Remove-Item -LiteralPath $path -Force -ErrorAction SilentlyContinue }
    }

    if ((Test-Path -LiteralPath $Root -PathType Container) -and @(Get-ChildItem -LiteralPath $Root -Force -ErrorAction SilentlyContinue).Count -eq 0) {
        Remove-Item -LiteralPath $Root -Force -ErrorAction SilentlyContinue
    }
}


function Get-WinForgeSetupInstallArguments {
    <#
    Os argumentos de opção de Install-WinForgePackage, montados num lugar só (lote 23): a janela e o console chamam
    com splatting (@argumentos), então nenhum parâmetro pode ser especificado duas vezes — o erro que o teste no
    BRGS mostrou ("o parâmetro 'EnableMonitor' foi especificado mais de uma vez"). Desktop/Monitor/Schedule são as
    escolhas da tela; ScheduleDay só vale com a manutenção ligada.
    #>
    param (
        [bool]$Desktop = $false,
        [bool]$Monitor = $false,
        [bool]$Schedule = $false
    )

    return @{
        DesktopShortcut   = [bool]$Desktop
        EnableMonitor     = [bool]$Monitor
        EnableScheduleDay = $(if ($Schedule) { 1 } else { 0 })
    }
}


function Resolve-WinForgeSetupInstallFolder {
    <#
    A pasta de instalação escolhida (lote 23): caminho completo e válido, ou "" quando não serve. Aceita unidade
    (C:\Pasta) e rede (\\servidor\pasta); recusa vazio, relativo, raiz da unidade, caractere inválido e a pasta do
    Windows. -FromBrowse: a pessoa escolheu a pasta mãe no seletor, então TechInfoCare entra no fim (se já não
    estiver); digitado no campo, o caminho vale como está.
    #>
    param (
        [AllowEmptyString()][string]$Path = "",
        [switch]$FromBrowse
    )

    $candidate = ([string]$Path).Trim().Trim('"')
    if (-not $candidate) { return "" }
    $candidate = [Environment]::ExpandEnvironmentVariables($candidate)
    if ($candidate -match '[<>|?*]') { return "" }
    # O ':' só pode ser o da unidade.
    if ($candidate -match '^[^\\]{2,}:') { return "" }
    if ($candidate -notmatch '^[A-Za-z]:\\' -and $candidate -notmatch '^\\\\[^\\]+\\[^\\]+') { return "" }

    $candidate = $candidate.TrimEnd('\')
    if ($candidate -match '^[A-Za-z]:$') { return "" }
    if ($FromBrowse -and ($candidate -split '\\')[-1] -ne 'TechInfoCare') { $candidate = "$candidate\TechInfoCare" }

    $windows = [Environment]::GetFolderPath('Windows')
    if ($windows -and ($candidate -eq $windows -or $candidate.StartsWith("$windows\", [StringComparison]::OrdinalIgnoreCase))) { return "" }

    return $candidate
}


function Get-WinForgeSetupInstallMode {
    <#
    O que o TechInfoCare.Setup.ps1 vai fazer, pela versão do pacote (Build) e a da pasta (Current, "" sem TechInfoCare nela):
    Install (a primeira vez), Update (uma versão mais nova), Reinstall (a mesma versão) ou Downgrade (uma versão mais
    velha que a instalada). Uma versão que não se lê conta como atualização.
    #>
    param (
        [string]$Build = "",
        [string]$Current = ""
    )

    if ([string]::IsNullOrWhiteSpace($Current)) { return "Install" }

    $new = ConvertTo-WinForgeVersion -Text $Build
    $old = ConvertTo-WinForgeVersion -Text $Current

    if ($null -ne $new -and $null -ne $old) {
        if ($old -gt $new) { return "Downgrade" }
        if ($old -eq $new) { return "Reinstall" }
    }

    return "Update"
}


function Install-WinForgePackage {
    <#
    O trabalho do TechInfoCare.Setup.ps1 depois da pergunta, o mesmo com a janela e no console: troca os arquivos de Root
    pelos de Source (guardando os de antes, para voltar ao que era se algo falhar), entra em Configurações > Aplicativos,
    grava os atalhos (o da Área de Trabalho só com -DesktopShortcut, na primeira instalação; numa atualização, o que já
    existe é regravado, para continuar abrindo esta pasta), passa o monitor e a manutenção agendada que abriam outra
    pasta para a instalada e abre de novo o monitor que estava aberto. Quem chama já conferiu que a janela e o menu desta
    pasta estão fechados.
    Os passos são os de Get-WinForgeSetupInstallSteps: 0 os arquivos, 1 Configurações > Aplicativos, 2 os atalhos, 3 o
    monitor e a manutenção agendada. OnStep é chamado ao começar cada um, e com 4 no fim, com os avisos e as notas até
    ali (um erro dele não para a instalação). Devolve Ok, ErrorText (a frase do erro, a do console), Reason (só o motivo),
    Failed (o passo que falhou, -1 nenhum), RollbackFailed, BackupFolder, Warnings e Notes (@{ <passo> = "frase" }).
    #>
    param (
        [Parameter(Mandatory)][string]$Source,
        [Parameter(Mandatory)][string]$Root,
        [string]$Build = "",
        [string]$Current = "",
        [switch]$DesktopShortcut,

        # Opt-in explícito do instalador (caixas desmarcadas, lote 6): só valem na primeira instalação. Numa
        # atualização/reinstalação, quem já tinha ligado continua e quem desligou não é religado.
        [switch]$EnableMonitor,
        [int]$EnableScheduleDay = 0,
        [scriptblock]$OnStep = $null
    )

    $warnings = @{}
    $notes = @{}
    $callback = $OnStep

    $report = {
        param ([int]$Index)

        if ($null -eq $callback) { return }

        try { & $callback $Index $warnings $notes } catch { Write-Verbose "Andamento: $($_.Exception.Message)" }
    }

    $add = {
        # Junta a frase às que o passo já tem (uma por linha).
        param ([hashtable]$Table, [int]$Index, [string]$Text)

        $Table[$Index] = $(if ($Table.ContainsKey($Index)) { "$($Table[$Index])`n$Text" } else { $Text })
    }

    & $report 0

    $agentWasOpen = (@(Get-WinForgeRunningCopies -Root $Root | Where-Object { $_.Kind -eq "Agent" }).Count -gt 0)
    if ($agentWasOpen) { [void](Stop-WinForgeAgent) }

    $outcome = Install-WinForgeFiles -Source $Source -Target $Root -BackupFolder (Join-Path (Get-WinForgeUpdateFolder) "anterior") -FromBuild $Current -AgentWasOpen:$agentWasOpen

    if (-not $outcome.Ok) {
        $text = $(if ($outcome.RollbackFailed) { (Get-WinForgeText 'Não foi possível instalar ({0}), e alguns arquivos não voltaram sozinhos. A cópia dos arquivos anteriores está em {1}.' "$($outcome.Error)" "$($outcome.BackupFolder)") }
            elseif ($Current) { (Get-WinForgeText 'Não foi possível instalar ({0}). Nada mudou: o TechInfoCare continua na versão {1}.' "$($outcome.Error)" "$Current") }
            else { (Get-WinForgeText 'Não foi possível instalar: {0}.' "$($outcome.Error)") })

        if ($agentWasOpen) { try { [void](Start-WinForgeAgent -Root $Root) } catch { Write-Verbose "Monitor: $($_.Exception.Message)" } }

        return [PSCustomObject]@{ Ok = $false; ErrorText = $text; Reason = [string]$outcome.Error; Failed = 0; RollbackFailed = [bool]$outcome.RollbackFailed; BackupFolder = [string]$outcome.BackupFolder; Warnings = $warnings; Notes = $notes }
    }

    & $report 1

    try {
        Register-WinForgeInstall -Root $Root -Build $Build
    }
    catch {
        & $add $warnings 1 (Get-WinForgeText 'O TechInfoCare não entrou em Aplicativos instalados: {0}' "$(Get-WinForgeErrorReason -ErrorRecord $_)")
    }

    & $report 2

    foreach ($place in @(Get-WinForgeCommonShortcutPaths)) {
        $exists = Test-Path -LiteralPath $place.Path -PathType Leaf

        if ($place.Id -eq "Desktop" -and -not $exists -and ($Current -or -not $DesktopShortcut)) { continue }

        try {
            Save-WinForgeInstallShortcut -Path $place.Path -Root $Root
        }
        catch {
            & $add $warnings 2 (Get-WinForgeText 'Não foi possível criar o atalho {0}: {1}' "$(if ($place.Id -eq 'Desktop') { (Get-WinForgeText 'na Área de Trabalho') } else { (Get-WinForgeText 'no Menu Iniciar') })" "$(Get-WinForgeErrorReason -ErrorRecord $_)")
        }
    }

    # Os atalhos desta conta que abriam a pasta extraída passam a abrir a instalada; onde o instalador já pôs o atalho para
    # todos os usuários, o desta conta sai (ficaria repetido no Menu Iniciar ou na Área de Trabalho).
    foreach ($place in @(Get-WinForgeShortcutLocation)) {
        if (Test-WinForgeShortcutOpens -Path $place.Path -Root $Source) {
            try {
                if (Test-WinForgeInstallerShortcut -Id $place.Id -Root $Root) { Remove-Item -LiteralPath $place.Path -Force -ErrorAction Stop }
                else { Save-WinForgeInstallShortcut -Path $place.Path -Root $Root }
            }
            catch {
                Write-Verbose "Atalho: $($_.Exception.Message)"
            }
        }
    }

    & $report 3

    # O monitor e a manutenção agendada que abriam outra pasta do TechInfoCare (a extraída do zip) passam a abrir a
    # instalada: as atualizações trocam só ela, e a outra pasta pode ser apagada. Com a conta de outro Administrador, o
    # monitor é o da conta de quem usa o PC (a entrada dele não está aqui) e fica como está.
    if (-not (Test-WinForgeUserContextMismatch)) {
        try {
            if (Move-WinForgeAgentEntry -Root $Root) {
                & $add $notes 3 (Get-WinForgeText 'O monitor na bandeja passa a abrir da pasta instalada.')
                $agentScript = Get-WinForgeAgentScriptPath -Root $Root

                if (@(Get-WinForgeAgentProcesses | Where-Object { ([string]$_.CommandLine).IndexOf($agentScript, [StringComparison]::OrdinalIgnoreCase) -lt 0 }).Count -gt 0) {
                    [void](Stop-WinForgeAgent)
                    $agentWasOpen = $true
                }
            }
        }
        catch {
            & $add $warnings 3 (Get-WinForgeText 'O monitor na bandeja continua abrindo da pasta antiga ({0}); para trocar, use Sobre o TechInfoCare > Monitor na bandeja.' "$(Get-WinForgeErrorReason -ErrorRecord $_)")
        }
    }

    try {
        $schedule = Get-WinForgeScheduleStatus
        $console = Join-Path $Root "TechInfoCare.Console.ps1"

        if ($schedule.Installed -and $schedule.Enabled -and -not $schedule.OtherUser -and $schedule.ScriptPath -and
            (Split-Path -Leaf $schedule.ScriptPath) -ieq "TechInfoCare.Console.ps1" -and -not (Test-WinForgeSchedulePathSame -Path $schedule.ScriptPath -Other $console)) {
            $day = $(if ($null -ne $schedule.Day -and [int]$schedule.Day -ge 1 -and [int]$schedule.Day -le 28) { [int]$schedule.Day } else { 1 })
            & $add $notes 3 (Get-WinForgeText 'A manutenção agendada rodava o TechInfoCare de outra pasta; ela passa a rodar o da pasta instalada.')
            [void](Register-WinForgeScheduledMaintenance -Day $day -Root $Root -OptInSource PreserveExisting)
        }
    }
    catch {
        Write-Verbose "Manutenção agendada: $($_.Exception.Message)"
    }

    # Primeira instalação com opt-in marcado no instalador: liga agora, registrado. Sem marca, nada nasce ligado;
    # numa atualização, as marcas nem chegam aqui (quem chamou só oferece na primeira instalação).
    if (-not $Current -and $EnableMonitor -and -not (Test-WinForgeUserContextMismatch)) {
        try {
            [void](Enable-WinForgeAgent -Root $Root -OptInSource Installer)
            & $add $notes 3 (Get-WinForgeText 'Monitor na bandeja ligado (abre com o Windows). Para desligar: Sobre o TechInfoCare > Monitor na bandeja.')
            $agentWasOpen = $false
        }
        catch {
            & $add $warnings 3 (Get-WinForgeText 'O monitor na bandeja não foi ligado: {0}. Dá para ligar depois em Sobre o TechInfoCare > Monitor na bandeja.' "$(Get-WinForgeErrorReason -ErrorRecord $_)")
        }
    }

    if (-not $Current -and $EnableScheduleDay -ge 1 -and $EnableScheduleDay -le 28) {
        $scheduled = Register-WinForgeScheduledMaintenance -Day $EnableScheduleDay -Root $Root -OptInSource Installer
        if ($scheduled.Kind -eq "Ok") {
            & $add $notes 3 (Get-WinForgeText 'Manutenção agendada ligada (todo dia {0}). Para desligar: Manutenção > Manutenção agendada.' "$EnableScheduleDay")
        }
        else {
            & $add $warnings 3 (Get-WinForgeText 'A manutenção agendada não foi ligada: {0}. Dá para ligar depois em Manutenção > Manutenção agendada.' "$($scheduled.Detail)")
        }
    }

    if ($agentWasOpen) { try { [void](Start-WinForgeAgent -Root $Root) } catch { Write-Verbose "Monitor: $($_.Exception.Message)" } }

    # A cópia da versão de antes só serve para voltar atrás: com tudo instalado, ela sai.
    Remove-WinForgeFolder -Path ([string]$outcome.BackupFolder) -Quiet

    & $report 4

    return [PSCustomObject]@{ Ok = $true; ErrorText = ""; Reason = ""; Failed = -1; RollbackFailed = $false; BackupFolder = [string]$outcome.BackupFolder; Warnings = $warnings; Notes = $notes }
}


function Get-WinForgeSetupFiles {
    <#
    Os arquivos de que o TechInfoCare.Setup.ps1 precisa para desinstalar desta pasta, como caminhos relativos: ele mesmo, os
    scripts que mostram que a pasta é do TechInfoCare (Test-WinForgePackageFolder), os módulos que ele carrega (os de todas as
    ações e os da janela dele), a janela, as traduções e o ícone da entrada em Aplicativos instalados.
    #>
    param ([Parameter(Mandatory)][string]$Root)

    $files = @("TechInfoCare.Setup.ps1", "TechInfoCare-Setup.cmd", "TechInfoCare.Gui.ps1", "TechInfoCare.Console.ps1", "TechInfoCare.cmd",
        (Join-Path "modules" "Modules.psd1"), (Join-Path "modules" "Core.psm1"), (Join-Path "gui" "MainWindow.xaml"), (Join-Path "gui" "SetupWindow.xaml"),
        (Join-Path "assets" "TechInfoCare.ico"))

    try {
        $manifest = Import-PowerShellDataFile -LiteralPath (Join-Path (Join-Path $Root "modules") "Modules.psd1") -ErrorAction Stop
        foreach ($name in (@($manifest.Common) + @($manifest.Setup))) { $files += (Join-Path "modules" "$name.psm1") }
    }
    catch {
        Write-Verbose "Módulos do Setup: $($_.Exception.Message)"
    }

    foreach ($file in @(Get-WinForgePackageFiles -Root $Root)) {
        if (($file -split '[\\/]')[0] -eq "lang") { $files += $file }
    }

    return @($files | Select-Object -Unique)
}


function Remove-WinForgePackageFileList {
    # Apaga arquivos do TechInfoCare (caminhos relativos a Root). O que não sai na primeira vez (preso por um instante, pelo
    # antivírus ou pelo indexador) ganha mais uma tentativa um segundo depois. Devolve os que ficaram.
    param (
        [Parameter(Mandatory)][string]$Root,
        [string[]]$Files = @()
    )

    $left = @($Files)

    for ($attempt = 0; $attempt -lt 2 -and $left.Count -gt 0; $attempt++) {
        if ($attempt -gt 0) { Start-Sleep -Seconds 1 }

        $failed = @()

        foreach ($relative in $left) {
            $path = Join-Path $Root $relative

            try {
                if (Test-Path -LiteralPath $path -PathType Leaf) {
                    [System.IO.File]::SetAttributes($path, [System.IO.FileAttributes]::Normal)
                    [System.IO.File]::Delete($path)
                }
            }
            catch {
                $failed += $relative
            }
        }

        $left = @($failed)
    }

    return @($left)
}


function Get-WinForgeInteractiveUserPlaces {
    <#
    Com o TechInfoCare elevado pela conta de outro Administrador: onde ficam o monitor e os atalhos da conta de quem usa o PC
    (a chave Run dela e as pastas Área de Trabalho e Menu Iniciar\Programas), para o desinstalar alcançá-los. $null fora
    desse caso ou sem leitura (a conta precisa estar com a sessão aberta).
    #>
    if (-not (Test-WinForgeUserContextMismatch)) { return $null }

    try {
        $account = Get-WinForgeInteractiveUser
        $sid = (New-Object System.Security.Principal.NTAccount($account)).Translate([System.Security.Principal.SecurityIdentifier]).Value
        $hive = "Registry::HKEY_USERS\$sid"

        if (-not (Test-Path -LiteralPath $hive)) { return $null }

        $folders = Get-ItemProperty -LiteralPath "$hive\Software\Microsoft\Windows\CurrentVersion\Explorer\Shell Folders" -ErrorAction Stop
        $shortcutFolders = @(@([string](Get-WinForgeJsonValue -Object $folders -Name "Desktop" -Default ""), [string](Get-WinForgeJsonValue -Object $folders -Name "Programs" -Default "")) |
                Where-Object { $_ -and (Test-Path -LiteralPath $_ -PathType Container) })

        return [PSCustomObject]@{ Account = $account; RunKey = "$hive\Software\Microsoft\Windows\CurrentVersion\Run"; ShortcutFolders = @($shortcutFolders) }
    }
    catch {
        Write-Verbose "Conta de quem usa o PC: $($_.Exception.Message)"
        return $null
    }
}


function Uninstall-TechInfoCare {
    <#
    Tira o TechInfoCare da pasta Root e do Windows: fecha o monitor e tira a entrada que o abre com o Windows, apaga a
    manutenção agendada desta pasta, os atalhos que abrem esta pasta (os do instalador e os criados pelo TechInfoCare), a
    entrada em Aplicativos instalados e os arquivos do TechInfoCare (o que a pessoa pôs na pasta fica). -RemoveData apaga
    também %LOCALAPPDATA%\TechInfoCare (históricos, relatórios, logs e backups). Os ajustes do Windows aplicados continuam.
    Devolve Ok, Steps (o que foi feito) e Problems (o que não deu).
    #>
    param (
        [Parameter(Mandatory)][string]$Root,
        [switch]$RemoveData
    )

    $steps = @()
    $problems = @()

    # Elevado pela conta de outro Administrador, o monitor e os atalhos da conta de quem usa o PC também saem.
    $person = Get-WinForgeInteractiveUserPlaces

    # O monitor: fecha e não abre mais com o Windows (se a entrada é desta pasta).
    try {
        if (@(Get-WinForgeRunningCopies -Root $Root | Where-Object { $_.Kind -eq "Agent" }).Count -gt 0) { [void](Stop-WinForgeAgent) }

        $agentScript = Join-Path $Root "TechInfoCare.Agent.ps1"
        $removedEntry = Remove-WinForgeAgentStaleEntry -ScriptPath $agentScript
        if ($null -ne $person -and (Remove-WinForgeAgentStaleEntry -ScriptPath $agentScript -RunKey $person.RunKey)) { $removedEntry = $true }
        if ($removedEntry) { $steps += (Get-WinForgeText 'monitor na bandeja desligado') }
    }
    catch {
        $problems += (Get-WinForgeText 'monitor na bandeja: {0}' "$(Get-WinForgeErrorReason -ErrorRecord $_)")
    }

    # A manutenção agendada, se ela roda esta pasta.
    try {
        $schedule = Get-WinForgeScheduleStatus

        if ($schedule.Installed -and $schedule.ScriptPath -and (Test-WinForgePathInside -Path $schedule.ScriptPath -Folder $Root)) {
            $removed = Unregister-WinForgeScheduledMaintenance
            if ($removed.Kind -eq "Ok") { $steps += (Get-WinForgeText 'manutenção agendada removida') } else { $problems += (Get-WinForgeText 'manutenção agendada: {0}' "$($removed.Detail)") }
        }
    }
    catch {
        $problems += (Get-WinForgeText 'manutenção agendada: {0}' "$(Get-WinForgeErrorReason -ErrorRecord $_)")
    }

    # O que sobrou de uma execução sem Administrador interrompida (uma tarefa de uma vez só, sem horário): nunca dá erro.
    Remove-WinForgeLimitedRunLeftovers -All

    # As pastas que o atualizador antigo preparava em Arquivos de Programas.
    Remove-WinForgeProtectedUpdateFolders

    # O limite de pontos de restauração que uma criação interrompida deixou em zero volta ao original, e a chave do TechInfoCare
    # no registro do computador sai quando fica vazia (o backup do DNS, que também fica nela, só sai com os dados): nunca dá
    # erro.
    Restore-WinForgePendingRestorePointFrequency

    # Os atalhos que abrem esta pasta: os do instalador (todos os usuários) e os que o TechInfoCare criou para esta conta (e
    # para a de quem usa o PC).
    $links = @(Get-WinForgeCommonShortcutPaths | ForEach-Object { $_.Path })
    $names = @("TechInfoCare.lnk")

    foreach ($place in @(Get-WinForgeShortcutLocation)) {
        $links += $place.Path
        $names += (Split-Path -Leaf $place.Path)
    }

    if ($null -ne $person) {
        foreach ($folder in @($person.ShortcutFolders)) {
            foreach ($name in @($names | Select-Object -Unique)) { $links += (Join-Path $folder $name) }
        }
    }

    $linkCount = 0

    foreach ($link in @($links | Select-Object -Unique)) {
        if (-not (Test-WinForgeShortcutOpens -Path $link -Root $Root)) { continue }

        try {
            Remove-Item -LiteralPath $link -Force -ErrorAction Stop
            $linkCount++
        }
        catch {
            $problems += (Get-WinForgeText 'atalho {0}: {1}' "$link" "$(Get-WinForgeErrorReason -ErrorRecord $_)")
        }
    }

    if ($linkCount -gt 0) { $steps += (Format-WinForgeCount -Count $linkCount -One (Get-WinForgeText 'atalho removido') -Many (Get-WinForgeText 'atalhos removidos')) }

    # Os arquivos do TechInfoCare (e as pastas que ficarem vazias). Os de que desinstalar precisa (Get-WinForgeSetupFiles)
    # saem por último, só quando todos os outros saíram: com algum arquivo preso, o TechInfoCare continua em Aplicativos
    # instalados, e desinstalar de novo por lá termina o serviço.
    $files = @(Get-WinForgePackageFiles -Root $Root)
    $setupFiles = @(Get-WinForgeSetupFiles -Root $Root)
    $failed = @(Remove-WinForgePackageFileList -Root $Root -Files @($files | Where-Object { $setupFiles -notcontains $_ }))
    $keepEntry = ($failed.Count -gt 0)

    # O que uma troca de arquivos que parou no meio deixou.
    try { [System.IO.File]::Delete((Get-WinForgeSwapMarkerPath -Root $Root)) } catch { Write-Verbose "Troca dos arquivos: $($_.Exception.Message)" }

    if (-not $keepEntry) { $failed = @(Remove-WinForgePackageFileList -Root $Root -Files @($files | Where-Object { $setupFiles -contains $_ })) }

    Remove-WinForgeEmptyFolders -Root $Root

    # Aplicativos instalados: a entrada sai com os arquivos.
    if (-not $keepEntry) {
        try {
            $registration = Get-WinForgeInstallRegistration

            if ($null -ne $registration -and (Test-WinForgeSamePath -Path $registration.Location -Other $Root)) {
                Unregister-WinForgeInstall
                $steps += (Get-WinForgeText 'saiu de Aplicativos instalados')
            }
        }
        catch {
            $problems += (Get-WinForgeText 'Aplicativos instalados: {0}' "$(Get-WinForgeErrorReason -ErrorRecord $_)")
        }
    }

    if ($failed.Count -gt 0) {
        $problems += $(if ($failed.Count -eq 1) { (Get-WinForgeText '1 arquivo não pôde ser apagado de {0}' "$Root") }
            else { (Get-WinForgeText '{0} não puderam ser apagados de {1}' "$(Format-WinForgeCount -Count $failed.Count -One (Get-WinForgeText 'arquivo') -Many (Get-WinForgeText 'arquivos'))" "$Root") })
        if ($keepEntry -and (Test-WinForgeInstalledHere -Root $Root)) { $problems += (Get-WinForgeText 'o TechInfoCare continua em Configurações > Aplicativos: desinstale de novo por lá para terminar') }
    }
    else {
        $steps += (Get-WinForgeText 'arquivos do TechInfoCare apagados')
    }

    if (Test-Path -LiteralPath $Root -PathType Container) { $steps += (Get-WinForgeText 'a pasta {0} ficou, com o que não é do TechInfoCare' "$Root") }

    if ($RemoveData) {
        try {
            # Sempre um caminho completo: um "TechInfoCare" relativo apagaria a pasta de mesmo nome do diretório atual.
            $data = Join-Path (Get-WinForgeLocalAppDataPath) "TechInfoCare"

            # O log desta desinstalação fica aberto até o fim: tudo o mais sai, com o backup do DNS de antes, que fica no
            # registro do computador (Rede > Trocar o servidor DNS).
            Stop-WinForgeLogging
            Remove-WinForgeDnsBackup
            Remove-WinForgeFolder -Path $data
            $steps += (Get-WinForgeText 'dados do TechInfoCare apagados')
        }
        catch {
            $problems += (Get-WinForgeText 'dados do TechInfoCare: {0}' "$(Get-WinForgeErrorReason -ErrorRecord $_)")
        }
    }

    return [PSCustomObject]@{ Ok = ($problems.Count -eq 0); Steps = @($steps); Problems = @($problems) }
}


function Test-WinForgeUninstallCopyFolder {
    <#
    Se Path é a cópia que o Setup da pasta instalada faz para desinstalar dela (New-WinForgePrivateFolder -Prefix
    "TechInfoCare-uninstall"): C:\Windows\Temp\TechInfoCare-uninstall-<32 dígitos hexadecimais>, na Temp do Windows. Só uma pasta
    assim sai no fim da desinstalação (Start-WinForgeUninstallCopyCleanup): nem a Temp da conta, nem um nome parecido.
    #>
    param ([AllowEmptyString()][string]$Path)

    if ([string]::IsNullOrWhiteSpace($Path)) { return $false }

    try {
        $full = Get-WinForgeFullPath -Path $Path
        $temp = Join-Path (Get-WinForgeWindowsFolder) "Temp"

        return ((Split-Path -Leaf $full) -match '^TechInfoCare-uninstall-[0-9a-f]{32}$' -and (Test-WinForgeSamePath -Path (Split-Path -Parent $full) -Other $temp))
    }
    catch {
        return $false
    }
}


function Start-WinForgeUninstallCopyCleanup {
    <#
    Apaga a cópia que desinstalou (Test-WinForgeUninstallCopyFolder) depois que o processo ProcessId (o Setup que roda
    dela) fechar: um PowerShell escondido espera por ele e apaga a pasta, tentando de novo por um minuto (um arquivo preso
    pelo antivírus por um instante). Ele começa na pasta do Windows, e não na cópia, que a pasta de trabalho dele
    prenderia. Apaga com Directory.Delete, que não segue junções (o Remove-Item -Recurse do Windows PowerShell 5.1 segue,
    Remove-WinForgeFolder). Devolve se o pedido saiu; uma pasta que não é a cópia nunca é apagada.
    #>
    param (
        [Parameter(Mandatory)][string]$Path,
        [int]$ProcessId = $PID
    )

    if (-not (Test-WinForgeUninstallCopyFolder -Path $Path)) { return $false }

    $folder = (Get-WinForgeFullPath -Path $Path).Replace("'", "''")
    $command = "`$p = '$folder'; Wait-Process -Id $ProcessId -ErrorAction SilentlyContinue; for (`$i = 0; `$i -lt 30 -and (Test-Path -LiteralPath `$p); `$i++) { try { [System.IO.Directory]::Delete(`$p, `$true) } catch { Start-Sleep -Seconds 2 } }"
    $arguments = "-NoProfile -NonInteractive -WindowStyle Hidden -Command $(ConvertTo-WinForgeCommandLineArgument -Value $command)"

    try {
        Start-Process -FilePath (Get-WinForgePowerShellPath) -ArgumentList $arguments -WindowStyle Hidden -WorkingDirectory (Get-WinForgeWindowsFolder) -ErrorAction Stop
        return $true
    }
    catch {
        Write-Verbose "Cópia da desinstalação: $($_.Exception.Message)"
        return $false
    }
}


Export-ModuleMember -Function *
