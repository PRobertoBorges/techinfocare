# SPDX-License-Identifier: GPL-3.0-only
# Copyright (C) 2026 Guilherme Henn

# Pacote Office (TechInfoCare 4, lote 14): auditoria somente leitura, erros recentes, limpeza de cache,
# reparo oficial Click-to-Run e análise/correção de arquivos de dados do Outlook (OST/PST).
# Coleta separada da avaliação, como no Audit.psm1: o que falhar vira "não foi possível ler", nunca chute.
# Nenhuma chave de produto é lida; nenhum conteúdo de e-mail é lido; nenhum processo é encerrado daqui.

$script:WinForgeOfficeAppProcesses = @('WINWORD', 'EXCEL', 'POWERPNT', 'OUTLOOK', 'MSACCESS', 'MSPUB', 'ONENOTE', 'VISIO', 'WINPROJ', 'LYNC', 'TEAMS')
$script:WinForgeOfficeCacheNames = @('OfficeFileCache', 'RoamCache', 'Content.Outlook', 'UploadCenter')

function Write-WinForgeOfficeLog {
    param ([Parameter(Mandatory)][string]$Message)
    try {
        $directory = Join-Path (Get-WinForgeDataPath) "logs"
        if (-not (Test-Path -LiteralPath $directory)) { [void](New-Item -Path $directory -ItemType Directory -Force) }
        $line = "$((Get-Date).ToString('yyyy-MM-dd HH:mm:ss', [System.Globalization.CultureInfo]::InvariantCulture)) OFFICE perfil=$(Get-WinForgeProfile) $Message"
        Add-Content -LiteralPath (Join-Path $directory "office.log") -Value $line -Encoding UTF8
    }
    catch { Write-Verbose "Office: log não gravado: $($_.Exception.Message)" }
}

function Get-WinForgeOfficeOpenApps {
    # Nomes amigáveis dos aplicativos do Office abertos agora. Só leitura; fechar é sempre da pessoa.
    if ([string]$env:OS -ne "Windows_NT") { return @() }
    $names = @{ WINWORD = 'Word'; EXCEL = 'Excel'; POWERPNT = 'PowerPoint'; OUTLOOK = 'Outlook'; MSACCESS = 'Access'; MSPUB = 'Publisher'; ONENOTE = 'OneNote'; VISIO = 'Visio'; WINPROJ = 'Project'; LYNC = 'Skype for Business'; TEAMS = 'Teams' }
    $open = @()
    foreach ($process in $script:WinForgeOfficeAppProcesses) {
        try {
            if (@(Get-Process -Name $process -ErrorAction SilentlyContinue).Count -gt 0) { $open += $names[$process] }
        }
        catch { Write-Verbose "Office, processo ${process}: $($_.Exception.Message)" }
    }
    return @($open)
}

# ---------------------------------------------------------------------------
# Auditoria do pacote Office (somente leitura)
# ---------------------------------------------------------------------------

function Get-WinForgeOfficeChannelName {
    param ([AllowEmptyString()][string]$AudienceId = "")
    switch -Regex ($AudienceId) {
        "Production::CC" { return (Get-WinForgeText 'Atual (Current Channel)') }
        "Production::MEC" { return (Get-WinForgeText 'Mensal Empresarial (Monthly Enterprise)') }
        "Production::LTSC" { return "LTSC" }
        "Production::DC|SemiAnnual" { return (Get-WinForgeText 'Semestral (Semi-Annual)') }
        default { return $AudienceId }
    }
}

function Get-WinForgeOfficeAssessment {
    # Avaliação pura a partir dos dados coletados (ou fictícios, nos testes).
    # Devolve Lines (Label/Value/Level) e Verdict em pt-BR.
    param ([Parameter(Mandatory)]$Data)

    $get = { param($name) Get-WinForgeAuditDataValue -Data $Data -Name $name }
    $lines = @()
    $installed = [bool](& $get 'Installed')

    if (-not $installed) {
        return [PSCustomObject]@{
            Lines   = @(@{ Label = (Get-WinForgeText 'Microsoft Office'); Value = (Get-WinForgeText 'não encontrado neste PC'); Level = 'Warn' })
            Verdict = (Get-WinForgeText 'Nenhuma instalação do Office foi encontrada. Se ele deveria estar aqui, instale pelo site oficial da Microsoft ou pelo portal da sua empresa.')
        }
    }

    $kind = [string](& $get 'Kind')
    $lines += @{ Label = (Get-WinForgeText 'Tipo de instalação'); Value = $(if ($kind -eq 'ClickToRun') { 'Click-to-Run' } elseif ($kind -eq 'MSI') { 'MSI (clássico)' } else { (Get-WinForgeText 'não foi possível ler') }); Level = 'Normal' }

    $version = [string](& $get 'Version')
    $lines += @{ Label = (Get-WinForgeText 'Versão'); Value = $(if ($version) { $version } else { (Get-WinForgeText 'não foi possível ler') }); Level = 'Normal' }

    $platform = [string](& $get 'Platform')
    if ($platform) {
        $lines += @{ Label = (Get-WinForgeText 'Plataforma'); Value = $(if ($platform -match '64') { '64 bits (x64)' } else { '32 bits (x86)' }); Level = $(if ($platform -match '64') { 'Ok' } else { 'Warn' }) }
    }

    $channel = [string](& $get 'Channel')
    if ($channel) { $lines += @{ Label = (Get-WinForgeText 'Canal de atualização'); Value = $channel; Level = 'Normal' } }

    $updates = & $get 'UpdatesEnabled'
    if ($null -ne $updates) {
        $lines += @{ Label = (Get-WinForgeText 'Atualizações automáticas'); Value = $(if ([bool]$updates) { (Get-WinForgeText 'ligadas') } else { (Get-WinForgeText 'desligadas') }); Level = $(if ([bool]$updates) { 'Ok' } else { 'Warn' }) }
    }

    $licensed = & $get 'Licensed'
    if ($null -ne $licensed) {
        $lines += @{ Label = (Get-WinForgeText 'Ativação'); Value = $(if ([bool]$licensed) { (Get-WinForgeText 'ativado') } else { (Get-WinForgeText 'não ativado ou licença não confirmada') }); Level = $(if ([bool]$licensed) { 'Ok' } else { 'Bad' }) }
    }

    $apps = @(& $get 'Apps')
    if ($apps.Count -gt 0 -and $apps[0]) {
        $lines += @{ Label = (Get-WinForgeText 'Aplicativos presentes'); Value = ($apps -join ', '); Level = 'Normal' }
    }

    $problems = @($lines | Where-Object { $_.Level -in @('Warn', 'Bad') })
    $verdict = if ($problems.Count -eq 0) {
        (Get-WinForgeText 'Office em ordem: instalado, ativado e recebendo atualizações.')
    }
    else {
        (Get-WinForgeText 'Office instalado, com {0} ponto(s) de atenção acima. Atualizações desligadas e falta de ativação são os mais importantes.' "$($problems.Count)")
    }

    return [PSCustomObject]@{ Lines = @($lines); Verdict = $verdict }
}

function Get-WinForgeOfficeData {
    # Coleta somente leitura: registro Click-to-Run/MSI e estado da licença (nenhuma chave é lida).
    $data = @{ Installed = $false }
    if ([string]$env:OS -ne "Windows_NT") { return $data }

    try {
        $clickToRun = "HKLM:\SOFTWARE\Microsoft\Office\ClickToRun\Configuration"
        if (Test-Path -LiteralPath $clickToRun) {
            $configuration = Get-ItemProperty -LiteralPath $clickToRun -ErrorAction Stop
            $data.Installed = $true
            $data.Kind = 'ClickToRun'
            $data.Version = [string]$configuration.VersionToReport
            $data.Platform = [string]$configuration.Platform
            $data.Culture = [string]$configuration.ClientCulture
            $data.Channel = Get-WinForgeOfficeChannelName -AudienceId ([string]$configuration.AudienceId)
            $data.InstallationPath = [string]$configuration.InstallationPath
            try {
                $updates = (Get-ItemProperty -LiteralPath "HKLM:\SOFTWARE\Microsoft\Office\ClickToRun\Updates" -Name "UpdatesEnabled" -ErrorAction Stop).UpdatesEnabled
                $data.UpdatesEnabled = ([string]$updates -eq "True")
            }
            catch { Write-Verbose "Office, atualizações: $($_.Exception.Message)" }
        }
        else {
            foreach ($version in @("16.0", "15.0", "14.0")) {
                $root = "HKLM:\SOFTWARE\Microsoft\Office\$version\Common\InstallRoot"
                if (Test-Path -LiteralPath $root) {
                    $data.Installed = $true
                    $data.Kind = 'MSI'
                    $data.Version = $version
                    $data.InstallationPath = [string](Get-ItemProperty -LiteralPath $root -ErrorAction Stop).Path
                    break
                }
            }
        }
    }
    catch { Write-Verbose "Office, instalação: $($_.Exception.Message)" }

    if ($data.Installed) {
        try {
            $products = @(Get-CimInstance -ClassName SoftwareLicensingProduct -Filter "Name LIKE 'Office%'" -ErrorAction Stop |
                Where-Object { $null -ne $_.LicenseStatus })
            if ($products.Count -gt 0) {
                $data.Licensed = [bool](@($products | Where-Object { [int]$_.LicenseStatus -eq 1 }).Count -gt 0)
            }
        }
        catch { Write-Verbose "Office, licença: $($_.Exception.Message)" }

        try {
            $appNames = @{ 'WINWORD.EXE' = 'Word'; 'EXCEL.EXE' = 'Excel'; 'POWERPNT.EXE' = 'PowerPoint'; 'OUTLOOK.EXE' = 'Outlook'; 'MSACCESS.EXE' = 'Access'; 'MSPUB.EXE' = 'Publisher'; 'ONENOTE.EXE' = 'OneNote'; 'VISIO.EXE' = 'Visio'; 'WINPROJ.EXE' = 'Project' }
            $folders = @()
            if ($data.InstallationPath) {
                $folders += (Join-Path ([string]$data.InstallationPath) "root\Office16")
                $folders += [string]$data.InstallationPath
            }
            $found = @()
            foreach ($folder in $folders) {
                if (-not (Test-Path -LiteralPath $folder)) { continue }
                foreach ($exe in $appNames.Keys) {
                    if ((Test-Path -LiteralPath (Join-Path $folder $exe)) -and $appNames[$exe] -notin $found) { $found += $appNames[$exe] }
                }
            }
            if ($found.Count -gt 0) { $data.Apps = @($found | Sort-Object) }
        }
        catch { Write-Verbose "Office, aplicativos: $($_.Exception.Message)" }
    }

    return $data
}

function Show-WinForgeOfficeAudit {
    [void](Assert-WinForgeProfileAllows -Access "Read" -Name "Show-WinForgeOfficeAudit")
    Write-WinForgeSection -Title (Get-WinForgeText 'Auditoria do Office')
    Write-WinForgeStatus -Type Info -Message (Get-WinForgeText 'Somente leitura: nada é alterado e nenhuma chave de produto é lida.')
    $assessment = Get-WinForgeOfficeAssessment -Data (Get-WinForgeOfficeData)
    foreach ($line in $assessment.Lines) {
        Write-WinForgeKeyValue -Label $line.Label -Value $line.Value -Level $line.Level
    }
    Write-WinForgeStatus -Type Info -Message $assessment.Verdict
}

# ---------------------------------------------------------------------------
# Erros recentes do Office (somente leitura)
# ---------------------------------------------------------------------------

function Group-WinForgeOfficeEvents {
    # Agrupa eventos por origem+Id: contagem, última ocorrência e mensagem curta truncada.
    param ([AllowEmptyCollection()][object[]]$Events = @())

    $groups = @{}
    foreach ($event in @($Events)) {
        if ($null -eq $event) { continue }
        $key = "$($event.ProviderName)|$($event.Id)"
        if (-not $groups.ContainsKey($key)) {
            $message = ([string]$event.Message -replace '\s+', ' ').Trim()
            if ($message.Length -gt 160) { $message = $message.Substring(0, 157) + '...' }
            $groups[$key] = [PSCustomObject]@{
                Source = [string]$event.ProviderName
                Id     = [int]$event.Id
                Count  = 0
                Last   = $event.TimeCreated
                Message = $message
            }
        }
        $groups[$key].Count++
        if ($event.TimeCreated -gt $groups[$key].Last) { $groups[$key].Last = $event.TimeCreated }
    }
    return @($groups.Values | Sort-Object -Property @{ Expression = 'Count'; Descending = $true }, @{ Expression = 'Last'; Descending = $true })
}

function Show-WinForgeOfficeErrors {
    [void](Assert-WinForgeProfileAllows -Access "Read" -Name "Show-WinForgeOfficeErrors")
    Write-WinForgeSection -Title (Get-WinForgeText 'Erros recentes do Office')
    if ([string]$env:OS -ne "Windows_NT") {
        Write-WinForgeStatus -Type Warning -Message (Get-WinForgeText 'Não foi possível ler os eventos neste sistema.')
        return
    }
    $events = @()
    try {
        $since = (Get-Date).AddDays(-14)
        $events = @(Get-WinEvent -FilterHashtable @{ LogName = 'Application'; Level = @(1, 2, 3); StartTime = $since } -ErrorAction Stop |
            Where-Object { $_.ProviderName -match 'Office|Outlook|ClickToRun|Microsoft-Windows-Office' } |
            Select-Object -First 500)
    }
    catch {
        if ($_.Exception.Message -match 'No events were found|Nenhum evento') { $events = @() }
        else {
            Write-WinForgeStatus -Type Warning -Message (Get-WinForgeText 'Não foi possível ler os eventos do Office: {0}' "$($_.Exception.Message)")
            return
        }
    }
    $groups = @(Group-WinForgeOfficeEvents -Events $events)
    if ($groups.Count -eq 0) {
        Write-WinForgeStatus -Type Ok -Message (Get-WinForgeText 'Nenhum erro ou aviso do Office nos últimos 14 dias.')
        return
    }
    foreach ($group in $groups) {
        Write-WinForgeKeyValue -Label (Get-WinForgeText '{0} (Id {1})' "$($group.Source)" "$($group.Id)") `
            -Value (Get-WinForgeText '{0} vez(es), última em {1}. {2}' "$($group.Count)" "$($group.Last.ToString('dd/MM/yyyy HH:mm'))" "$($group.Message)") -Level Warn
    }
    Write-WinForgeStatus -Type Info -Message (Get-WinForgeText 'Erro repetido todo dia costuma pedir reparo do Office; erro isolado, só observar.')
}

# ---------------------------------------------------------------------------
# Limpeza de cache do Office (mutação com plano e confirmação padrão Não)
# ---------------------------------------------------------------------------

function Get-WinForgeOfficeCacheRoots {
    # As únicas pastas que a limpeza pode tocar: caches conhecidos, nunca documentos nem dados do Outlook.
    $local = [string]$env:LOCALAPPDATA
    if ([string]::IsNullOrWhiteSpace($local)) { return @() }
    return @(
        @{ Name = 'OfficeFileCache'; Label = (Get-WinForgeText 'Cache de arquivos do Office (OfficeFileCache)'); Path = (Join-Path $local 'Microsoft\Office\16.0\OfficeFileCache') },
        @{ Name = 'RoamCache'; Label = (Get-WinForgeText 'Cache do Outlook (RoamCache)'); Path = (Join-Path $local 'Microsoft\Outlook\RoamCache') },
        @{ Name = 'Content.Outlook'; Label = (Get-WinForgeText 'Anexos temporários do Outlook (Content.Outlook)'); Path = (Join-Path $local 'Microsoft\Windows\INetCache\Content.Outlook') },
        @{ Name = 'UploadCenter'; Label = (Get-WinForgeText 'Cache da Central de Upload'); Path = (Join-Path $local 'Microsoft\Office\16.0\OfficeFileCache\UploadCenter') }
    )
}

function Get-WinForgeOfficeCachePlan {
    # Plano puro: só entradas da lista conhecida, com tamanho; o resto é recusado aqui, antes de apagar.
    param ([AllowEmptyCollection()][object[]]$Entries = @())
    $plan = @()
    foreach ($entry in @($Entries)) {
        if ($null -eq $entry) { continue }
        if ([string]$entry.Name -notin $script:WinForgeOfficeCacheNames) { continue }
        if ([string]::IsNullOrWhiteSpace([string]$entry.Path)) { continue }
        $plan += [PSCustomObject]@{ Name = [string]$entry.Name; Label = [string]$entry.Label; Path = [string]$entry.Path; Bytes = [int64]$entry.Bytes }
    }
    return @($plan)
}

function Clear-WinForgeOfficeCache {
    [void](Assert-WinForgeProfileAllows -Access "Mutation" -Name "Clear-WinForgeOfficeCache")
    Write-WinForgeSection -Title (Get-WinForgeText 'Limpeza de cache do Office')

    $open = @(Get-WinForgeOfficeOpenApps)
    if ($open.Count -gt 0) {
        Write-WinForgeStatus -Type Warning -Message (Get-WinForgeText 'Feche os aplicativos do Office abertos ({0}) e tente de novo. Nada foi apagado.' "$($open -join ', ')")
        return
    }

    $entries = @()
    foreach ($root in Get-WinForgeOfficeCacheRoots) {
        if (-not (Test-Path -LiteralPath $root.Path)) { continue }
        $bytes = [int64]0
        try { $bytes = [int64](@(Get-ChildItem -LiteralPath $root.Path -Recurse -File -Force -ErrorAction SilentlyContinue) | Measure-Object -Property Length -Sum).Sum }
        catch { Write-Verbose "Office, tamanho do cache: $($_.Exception.Message)" }
        $entries += @{ Name = $root.Name; Label = $root.Label; Path = $root.Path; Bytes = $bytes }
    }
    $plan = @(Get-WinForgeOfficeCachePlan -Entries $entries | Where-Object { $_.Bytes -gt 0 })
    if ($plan.Count -eq 0) {
        Write-WinForgeStatus -Type Ok -Message (Get-WinForgeText 'Nenhum cache do Office com conteúdo foi encontrado. Nada a limpar.')
        return
    }

    $total = [int64](@($plan) | Measure-Object -Property Bytes -Sum).Sum
    foreach ($item in $plan) {
        Write-WinForgeKeyValue -Label $item.Label -Value (Format-WinForgeBytes -Bytes $item.Bytes)
    }
    Write-WinForgeStatus -Type Info -Message (Get-WinForgeText 'Só o conteúdo destas pastas de cache é apagado. Documentos, e-mails e arquivos OST/PST não são tocados; o Office recria os caches sozinho.')

    if (-not (Confirm-WinForgeHighImpact -Id 'office-cache' -Message (Get-WinForgeText 'Apagar {0} de cache do Office das pastas acima? Não dá para desfazer, mas são só caches recriados pelo Office.' "$(Format-WinForgeBytes -Bytes $total)"))) {
        Write-WinForgeStatus -Type Info -Message (Get-WinForgeText 'Nada foi apagado.')
        Write-WinForgeOfficeLog -Message "cache recusado bytes=$total"
        return
    }

    $removed = [int64]0
    foreach ($item in $plan) {
        try {
            Get-ChildItem -LiteralPath $item.Path -Force -ErrorAction Stop | Remove-Item -Recurse -Force -ErrorAction SilentlyContinue
            $removed += $item.Bytes
        }
        catch { Write-WinForgeStatus -Type Warning -Message (Get-WinForgeText 'Não foi possível limpar {0}: {1}' "$($item.Label)" "$($_.Exception.Message)") }
    }
    Write-WinForgeOfficeLog -Message "cache limpo pastas=$($plan.Count) bytes=$removed"
    Write-WinForgeStatus -Type Ok -Message (Get-WinForgeText 'Cache limpo: cerca de {0} liberados.' "$(Format-WinForgeBytes -Bytes $removed)")
}

# ---------------------------------------------------------------------------
# Reparo do Office (mutação, comando oficial Click-to-Run)
# ---------------------------------------------------------------------------

function Get-WinForgeOfficeRepairArguments {
    # Argumentos oficiais do OfficeClickToRun.exe. forceappshutdown=False sempre: nunca fechar
    # aplicativo com documento aberto por conta própria.
    param (
        [AllowEmptyString()][string]$Platform = 'x64',
        [AllowEmptyString()][string]$Culture = 'pt-br',
        [ValidateSet('QuickRepair', 'FullRepair')][string]$Type = 'QuickRepair'
    )
    if ($Platform -notmatch '^(x64|x86)$') { $Platform = 'x64' }
    if ([string]::IsNullOrWhiteSpace($Culture)) { $Culture = 'pt-br' }
    return "scenario=Repair platform=$Platform culture=$($Culture.ToLowerInvariant()) RepairType=$Type DisplayLevel=True forceappshutdown=False"
}

function Repair-WinForgeOffice {
    [void](Assert-WinForgeProfileAllows -Access "Mutation" -Name "Repair-WinForgeOffice")
    Write-WinForgeSection -Title (Get-WinForgeText 'Reparo do Office')
    $data = Get-WinForgeOfficeData
    if (-not $data.Installed) {
        Write-WinForgeStatus -Type Warning -Message (Get-WinForgeText 'Nenhuma instalação do Office foi encontrada neste PC.')
        return
    }
    if ($data.Kind -eq 'MSI') {
        Write-WinForgeStatus -Type Info -Message (Get-WinForgeText 'Este Office é do tipo MSI (clássico): o reparo é feito em Configurações, Aplicativos, Microsoft Office, Modificar, Reparar. Nenhum comando foi executado daqui.')
        return
    }

    $open = @(Get-WinForgeOfficeOpenApps)
    if ($open.Count -gt 0) {
        Write-WinForgeStatus -Type Warning -Message (Get-WinForgeText 'Feche os aplicativos do Office abertos ({0}), salvando o que estiver aberto, e tente de novo.' "$($open -join ', ')")
        return
    }

    $choice = Read-WinForgeChoice -Message (Get-WinForgeText 'Qual reparo do Office você quer fazer?') -Options @(
        @{ Key = 'rapido'; Label = (Get-WinForgeText 'Reparo rápido'); Description = (Get-WinForgeText 'Offline, alguns minutos; corrige a maioria dos problemas') },
        @{ Key = 'completo'; Label = (Get-WinForgeText 'Reparo completo (online)'); Description = (Get-WinForgeText 'Baixa o Office de novo; demora e usa internet, mas resolve o que o rápido não resolve') },
        @{ Key = 'cancelar'; Label = (Get-WinForgeText 'Cancelar'); Exit = $true }
    )
    if ($choice -eq 'cancelar') {
        Write-WinForgeStatus -Type Info -Message (Get-WinForgeText 'Nada foi alterado.')
        return
    }
    $type = $(if ($choice -eq 'completo') { 'FullRepair' } else { 'QuickRepair' })
    $label = $(if ($type -eq 'FullRepair') { (Get-WinForgeText 'reparo completo (online), que baixa o Office de novo e pode demorar bastante') } else { (Get-WinForgeText 'reparo rápido (offline)') })

    if (-not (Confirm-WinForgeHighImpact -Id 'office-repair' -Message (Get-WinForgeText 'Iniciar o {0} do Office agora? Os aplicativos do Office precisam ficar fechados até terminar.' "$label"))) {
        Write-WinForgeStatus -Type Info -Message (Get-WinForgeText 'Nada foi alterado.')
        Write-WinForgeOfficeLog -Message "reparo recusado tipo=$type"
        return
    }

    $exe = $null
    foreach ($candidate in @(
            (Join-Path ([string]$env:ProgramFiles) 'Common Files\Microsoft Shared\ClickToRun\OfficeClickToRun.exe'),
            (Join-Path ([string]${env:ProgramFiles(x86)}) 'Common Files\Microsoft Shared\ClickToRun\OfficeClickToRun.exe')
        )) {
        if ($candidate -and (Test-Path -LiteralPath $candidate)) { $exe = $candidate; break }
    }
    if (-not $exe) {
        Write-WinForgeStatus -Type Error -Message (Get-WinForgeText 'O programa de reparo do Office (OfficeClickToRun.exe) não foi encontrado. Use Configurações, Aplicativos, Microsoft Office, Modificar, Reparar.')
        return
    }

    $arguments = Get-WinForgeOfficeRepairArguments -Platform ([string]$data.Platform) -Culture ([string]$data.Culture) -Type $type
    Write-WinForgeOfficeLog -Message "reparo iniciado tipo=$type plataforma=$($data.Platform)"
    Write-WinForgeStatus -Type Info -Message (Get-WinForgeText 'Reparo iniciado na janela do Office. Aguarde terminar antes de abrir os aplicativos.')
    Start-Process -FilePath $exe -ArgumentList $arguments
}

# ---------------------------------------------------------------------------
# Arquivos de dados do Outlook: OST/PST (análise somente leitura + correção)
# ---------------------------------------------------------------------------

function Get-WinForgeOfficeDataFileRisk {
    # Perto do limite de 50 GB o Outlook trava e corrompe; acima de 20 GB já pede atenção.
    param ([int64]$Bytes)
    if ($Bytes -ge 45GB) { return 'Critico' }
    if ($Bytes -ge 20GB) { return 'Atencao' }
    return 'Ok'
}

function Get-WinForgeOfficeDataFiles {
    # Localiza OST/PST pelos perfis do Outlook no registro e pelas pastas padrão. Só metadados:
    # tamanho e data; nenhum conteúdo de e-mail é lido.
    $paths = New-Object System.Collections.Generic.List[string]
    if ([string]$env:OS -eq "Windows_NT") {
        foreach ($version in @('16.0', '15.0')) {
            $profiles = "HKCU:\Software\Microsoft\Office\$version\Outlook\Profiles"
            if (-not (Test-Path -LiteralPath $profiles)) { continue }
            try {
                foreach ($key in @(Get-ChildItem -LiteralPath $profiles -Recurse -ErrorAction SilentlyContinue)) {
                    $values = $null
                    try { $values = Get-ItemProperty -LiteralPath $key.PSPath -ErrorAction Stop } catch { continue }
                    foreach ($property in $values.PSObject.Properties) {
                        $text = $null
                        if ($property.Value -is [string]) { $text = [string]$property.Value }
                        elseif ($property.Value -is [byte[]]) { try { $text = [System.Text.Encoding]::Unicode.GetString($property.Value) } catch { $text = $null } }
                        if ($text -match '([A-Za-z]:\\[^"]+\.(ost|pst))') {
                            if (-not $paths.Contains($Matches[1])) { $paths.Add($Matches[1]) }
                        }
                    }
                }
            }
            catch { Write-Verbose "Office, perfis do Outlook: $($_.Exception.Message)" }
        }
        foreach ($folder in @(
                (Join-Path ([string]$env:USERPROFILE) 'Documents\Arquivos do Outlook'),
                (Join-Path ([string]$env:USERPROFILE) 'Documents\Outlook Files'),
                (Join-Path ([string]$env:LOCALAPPDATA) 'Microsoft\Outlook')
            )) {
            if (-not (Test-Path -LiteralPath $folder)) { continue }
            foreach ($file in @(Get-ChildItem -LiteralPath $folder -File -ErrorAction SilentlyContinue | Where-Object { $_.Extension -in @('.ost', '.pst') })) {
                if (-not $paths.Contains($file.FullName)) { $paths.Add($file.FullName) }
            }
        }
    }

    $files = @()
    foreach ($path in $paths) {
        if (-not (Test-Path -LiteralPath $path)) { continue }
        $item = Get-Item -LiteralPath $path -ErrorAction SilentlyContinue
        if ($null -eq $item) { continue }
        $files += [PSCustomObject]@{
            Path     = $item.FullName
            Kind     = $item.Extension.TrimStart('.').ToUpperInvariant()
            Bytes    = [int64]$item.Length
            Modified = $item.LastWriteTime
            Risk     = Get-WinForgeOfficeDataFileRisk -Bytes ([int64]$item.Length)
        }
    }
    return @($files | Sort-Object -Property Bytes -Descending)
}

function Show-WinForgeOfficeDataFiles {
    [void](Assert-WinForgeProfileAllows -Access "Read" -Name "Show-WinForgeOfficeDataFiles")
    Write-WinForgeSection -Title (Get-WinForgeText 'Arquivos de dados do Outlook (OST/PST)')
    Write-WinForgeStatus -Type Info -Message (Get-WinForgeText 'Somente leitura: só tamanho e data dos arquivos; nenhum e-mail é lido.')
    $files = @(Get-WinForgeOfficeDataFiles)
    if ($files.Count -eq 0) {
        Write-WinForgeStatus -Type Warning -Message (Get-WinForgeText 'Nenhum arquivo OST ou PST foi encontrado nos perfis do Outlook nem nas pastas padrão.')
        return
    }
    foreach ($file in $files) {
        $level = switch ($file.Risk) { 'Critico' { 'Bad' } 'Atencao' { 'Warn' } default { 'Ok' } }
        Write-WinForgeKeyValue -Label (Get-WinForgeText '{0}: {1}' "$($file.Kind)" "$([System.IO.Path]::GetFileName($file.Path))") `
            -Value (Get-WinForgeText '{0}, modificado em {1}. {2}' "$(Format-WinForgeBytes -Bytes $file.Bytes)" "$($file.Modified.ToString('dd/MM/yyyy HH:mm'))" "$($file.Path)") -Level $level
        if ($file.Risk -eq 'Critico') {
            Write-WinForgeStatus -Type Error -Message (Get-WinForgeText 'Tamanho perto do limite de 50 GB: o Outlook pode travar e corromper o arquivo. Arquive e-mails antigos ou recrie o OST.')
        }
        elseif ($file.Risk -eq 'Atencao') {
            Write-WinForgeStatus -Type Warning -Message (Get-WinForgeText 'Arquivo grande (acima de 20 GB): considere arquivar e-mails antigos para o Outlook ficar leve.')
        }
    }
}

function Find-WinForgeScanPst {
    foreach ($base in @([string]$env:ProgramFiles, [string]${env:ProgramFiles(x86)})) {
        if ([string]::IsNullOrWhiteSpace($base)) { continue }
        foreach ($relative in @(
                'Microsoft Office\root\Office16\SCANPST.EXE',
                'Microsoft Office\root\Office15\SCANPST.EXE',
                'Microsoft Office\Office16\SCANPST.EXE',
                'Microsoft Office\Office15\SCANPST.EXE'
            )) {
            $candidate = Join-Path $base $relative
            if (Test-Path -LiteralPath $candidate) { return $candidate }
        }
    }
    return $null
}

function Repair-WinForgeOfficeDataFile {
    [void](Assert-WinForgeProfileAllows -Access "Mutation" -Name "Repair-WinForgeOfficeDataFile")
    Write-WinForgeSection -Title (Get-WinForgeText 'Correção de arquivo OST/PST')

    if (@(Get-Process -Name 'OUTLOOK' -ErrorAction SilentlyContinue).Count -gt 0) {
        Write-WinForgeStatus -Type Warning -Message (Get-WinForgeText 'Feche o Outlook primeiro: corrigir o arquivo com ele aberto corrompe os dados. Nada foi alterado.')
        return
    }

    $files = @(Get-WinForgeOfficeDataFiles)
    if ($files.Count -eq 0) {
        Write-WinForgeStatus -Type Warning -Message (Get-WinForgeText 'Nenhum arquivo OST ou PST foi encontrado para corrigir.')
        return
    }

    $options = @()
    for ($i = 0; $i -lt $files.Count; $i++) {
        $options += @{ Key = "f$i"; Label = (Get-WinForgeText '{0}: {1} ({2})' "$($files[$i].Kind)" "$([System.IO.Path]::GetFileName($files[$i].Path))" "$(Format-WinForgeBytes -Bytes $files[$i].Bytes)"); Description = $files[$i].Path }
    }
    $options += @{ Key = 'cancelar'; Label = (Get-WinForgeText 'Cancelar'); Exit = $true }
    $choice = Read-WinForgeChoice -Message (Get-WinForgeText 'Qual arquivo você quer corrigir?') -Options $options
    if ($choice -eq 'cancelar') {
        Write-WinForgeStatus -Type Info -Message (Get-WinForgeText 'Nada foi alterado.')
        return
    }
    $file = $files[[int]($choice -replace '^f', '')]

    if ($file.Kind -eq 'OST') {
        # Orientação da Microsoft: OST de Exchange/Microsoft 365 se recria; ScanPST é para PST.
        Write-WinForgeStatus -Type Info -Message (Get-WinForgeText 'Este é um OST (cópia local da caixa do servidor). A correção recomendada é recriar: renomear o arquivo atual e deixar o Outlook baixar tudo de novo na próxima abertura. O arquivo renomeado fica guardado, nada é apagado.')
        if (-not (Confirm-WinForgeHighImpact -Id 'office-ost-recreate' -Message (Get-WinForgeText 'Renomear {0} para {1} e deixar o Outlook recriar o OST? A primeira abertura depois disso baixa os e-mails de novo e pode demorar.' "$([System.IO.Path]::GetFileName($file.Path))" "$([System.IO.Path]::GetFileName($file.Path)).antigo"))) {
            Write-WinForgeStatus -Type Info -Message (Get-WinForgeText 'Nada foi alterado.')
            return
        }
        $target = "$($file.Path).antigo"
        if (Test-Path -LiteralPath $target) { $target = "$($file.Path).antigo-$(Get-Date -Format 'yyyyMMdd-HHmmss')" }
        Rename-Item -LiteralPath $file.Path -NewName ([System.IO.Path]::GetFileName($target)) -ErrorAction Stop
        Write-WinForgeOfficeLog -Message "ost renomeado bytes=$($file.Bytes)"
        Write-WinForgeStatus -Type Ok -Message (Get-WinForgeText 'OST renomeado para {0}. Abra o Outlook: ele recria o arquivo e baixa os e-mails de novo.' "$target")
        return
    }

    # PST: backup antes, depois a ferramenta oficial de reparo (SCANPST.EXE).
    $backup = Confirm-WinForgeAction -DefaultKey 'S' -Message (Get-WinForgeText 'Fazer uma cópia de segurança do PST antes do reparo? Recomendado: o reparo altera o arquivo.') -YesLabel (Get-WinForgeText 'Fazer cópia') -NoLabel (Get-WinForgeText 'Sem cópia')
    if ($backup) {
        $copy = "$($file.Path).backup-$(Get-Date -Format 'yyyyMMdd-HHmmss')"
        Copy-Item -LiteralPath $file.Path -Destination $copy -ErrorAction Stop
        Write-WinForgeOfficeLog -Message "pst backup feito bytes=$($file.Bytes)"
        Write-WinForgeStatus -Type Ok -Message (Get-WinForgeText 'Cópia de segurança criada: {0}' "$copy")
    }

    $scanpst = Find-WinForgeScanPst
    if (-not $scanpst) {
        Write-WinForgeStatus -Type Error -Message (Get-WinForgeText 'A ferramenta de reparo do Outlook (SCANPST.EXE) não foi encontrada nas pastas do Office. Repare o Office primeiro ou procure SCANPST.EXE na pasta de instalação.')
        return
    }
    if (-not (Confirm-WinForgeHighImpact -Id 'office-pst-scan' -Message (Get-WinForgeText 'Abrir a ferramenta oficial de reparo (SCANPST.EXE) para o arquivo {0}? Na janela dela, clique em Iniciar e, se ela achar erros, em Reparar.' "$([System.IO.Path]::GetFileName($file.Path))"))) {
        Write-WinForgeStatus -Type Info -Message (Get-WinForgeText 'Nada foi alterado.')
        return
    }
    Write-WinForgeOfficeLog -Message "pst scanpst aberto bytes=$($file.Bytes)"
    Start-Process -FilePath $scanpst -ArgumentList "`"$($file.Path)`""
    Write-WinForgeStatus -Type Info -Message (Get-WinForgeText 'Ferramenta de reparo aberta já com o arquivo. Se o caminho não vier preenchido, cole: {0}' "$($file.Path)")
}

Export-ModuleMember -Function *
