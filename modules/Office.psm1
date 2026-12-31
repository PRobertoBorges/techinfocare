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
    <#
    Nome amigável do canal de atualização (lote 23): o Click-to-Run guarda AudienceId (Production::CC) e/ou o
    endereço do CDN com o GUID do canal (UpdateChannel/CDNBaseUrl). GUIDs conforme a documentação da Microsoft
    (Microsoft Learn, canais de atualização do Microsoft 365 Apps): 5440fd1f... é o Beta, não o Current.
    Desconhecido: mostra o código com explicação, nunca um nome chutado.
    #>
    param ([AllowEmptyString()][string]$AudienceId = "")

    $guid = [regex]::Match($AudienceId, '[0-9a-fA-F]{8}(-[0-9a-fA-F]{4}){3}-[0-9a-fA-F]{12}')
    if ($guid.Success) {
        switch ($guid.Value.ToLowerInvariant()) {
            '492350f6-3a01-4f97-b9c0-c7c6ddf67d60' { return (Get-WinForgeText 'Atual (Current Channel)') }
            '64256afe-f5d9-4f86-8936-8840a6a4f5be' { return (Get-WinForgeText 'Atual, prévia (Current Channel Preview)') }
            '55336b82-a18d-4dd6-b5f6-9e5095c314a6' { return (Get-WinForgeText 'Mensal Empresarial (Monthly Enterprise)') }
            '7ffbc6bf-bc32-4f92-8982-f9dd17fd3114' { return (Get-WinForgeText 'Semestral Empresarial (Semi-Annual Enterprise)') }
            'b8f9b850-328d-4355-9145-c59439a0c4cf' { return (Get-WinForgeText 'Semestral Empresarial, prévia (Semi-Annual Preview)') }
            '5440fd1f-7ecb-4221-8110-145efaa6372f' { return (Get-WinForgeText 'Beta (Insider, recebe antes de todo mundo)') }
            default { return (Get-WinForgeText 'canal não reconhecido (código {0})' "$($guid.Value.ToLowerInvariant())") }
        }
    }

    switch -Regex ($AudienceId) {
        "Production::CC" { return (Get-WinForgeText 'Atual (Current Channel)') }
        "Production::MEC" { return (Get-WinForgeText 'Mensal Empresarial (Monthly Enterprise)') }
        "Production::LTSC" { return "LTSC" }
        "Production::DC|SemiAnnual" { return (Get-WinForgeText 'Semestral (Semi-Annual)') }
        default { return $AudienceId }
    }
}

function Get-WinForgeOfficeLicenseState {
    <#
    Estado da ativação a partir das evidências (lote 23), sem ler chave nenhuma: Licensed $true só com evidência
    positiva (SPP licenciado, arquivo de licença de assinatura presente ou registro Licensing), $false só quando o
    SPP diz explicitamente não licenciado e não há evidência de assinatura, e $null (inconclusivo) no resto —
    assinatura do Microsoft 365 nem sempre aparece no SPP, então ausência não prova falta de ativação.
    #>
    param (
        [int[]]$SppStatuses = @(),
        [int]$SubscriptionLicenseCount = 0,
        [bool]$LicensingRegistryPresent = $false
    )

    if (@($SppStatuses | Where-Object { $_ -eq 1 }).Count -gt 0) {
        return [PSCustomObject]@{ Licensed = $true; Source = 'SPP' }
    }
    if ($SubscriptionLicenseCount -gt 0 -or $LicensingRegistryPresent) {
        return [PSCustomObject]@{ Licensed = $true; Source = 'Assinatura' }
    }
    if (@($SppStatuses).Count -gt 0 -and @($SppStatuses | Where-Object { $_ -ne 0 }).Count -eq 0) {
        return [PSCustomObject]@{ Licensed = $false; Source = 'SPP' }
    }
    return [PSCustomObject]@{ Licensed = $null; Source = '' }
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
    $licenseSource = [string](& $get 'LicenseSource')
    if ($null -ne $licensed -and [bool]$licensed) {
        $value = $(if ($licenseSource -eq 'Assinatura') { (Get-WinForgeText 'ativado (assinatura Microsoft 365)') } else { (Get-WinForgeText 'ativado') })
        $lines += @{ Label = (Get-WinForgeText 'Ativação'); Value = $value; Level = 'Ok' }
    }
    elseif ($null -ne $licensed) {
        $lines += @{ Label = (Get-WinForgeText 'Ativação'); Value = (Get-WinForgeText 'não foi possível confirmar a ativação (confira em Arquivo, Conta, num aplicativo do Office)'); Level = 'Warn' }
    }
    else {
        $lines += @{ Label = (Get-WinForgeText 'Ativação'); Value = (Get-WinForgeText 'não foi possível confirmar a ativação (confira em Arquivo, Conta, num aplicativo do Office)'); Level = 'Warn' }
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
        (Get-WinForgeText 'Office instalado, com {0} acima. Atualizações desligadas e ativação não confirmada são os mais importantes.' "$(Format-WinForgeCount -Count $problems.Count -One (Get-WinForgeText 'ponto de atenção') -Many (Get-WinForgeText 'pontos de atenção'))")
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
            $channelRaw = @([string]$configuration.AudienceId, [string]$configuration.UpdateChannel, [string]$configuration.CDNBaseUrl) |
                Where-Object { $_ } | Select-Object -First 1
            $data.Channel = Get-WinForgeOfficeChannelName -AudienceId ([string]$channelRaw)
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
        $sppStatuses = @()
        try {
            $products = @(Get-CimInstance -ClassName SoftwareLicensingProduct -Filter "Name LIKE 'Office%'" -ErrorAction Stop |
                Where-Object { $null -ne $_.LicenseStatus })
            $sppStatuses = @($products | ForEach-Object { [int]$_.LicenseStatus })
        }
        catch { Write-Verbose "Office, licença: $($_.Exception.Message)" }

        # Assinatura Microsoft 365 (lote 23): só a presença dos arquivos de licença e do registro, sem abrir
        # arquivo nenhum nem ler chave — a assinatura nem sempre aparece no SPP.
        $subscriptionCount = 0
        try {
            $licenseFolder = Join-Path ([Environment]::GetFolderPath('LocalApplicationData')) 'Microsoft\Office\Licenses'
            if (Test-Path -LiteralPath $licenseFolder) {
                $subscriptionCount = @(Get-ChildItem -LiteralPath $licenseFolder -Recurse -File -ErrorAction SilentlyContinue).Count
            }
        }
        catch { Write-Verbose "Office, licença de assinatura: $($_.Exception.Message)" }

        $licensingRegistry = $false
        try {
            foreach ($licensingKey in @('HKCU:\Software\Microsoft\Office\16.0\Common\Licensing', 'HKCU:\Software\Microsoft\Office\16.0\Common\Licensing\Next')) {
                if (Test-Path -LiteralPath $licensingKey) {
                    $values = Get-ItemProperty -LiteralPath $licensingKey -ErrorAction SilentlyContinue
                    if (@($values.PSObject.Properties | Where-Object { $_.Name -notmatch '^PS' }).Count -gt 0) { $licensingRegistry = $true }
                }
            }
        }
        catch { Write-Verbose "Office, registro de licença: $($_.Exception.Message)" }

        $licenseState = Get-WinForgeOfficeLicenseState -SppStatuses $sppStatuses -SubscriptionLicenseCount $subscriptionCount -LicensingRegistryPresent $licensingRegistry
        $data.Licensed = $licenseState.Licensed
        $data.LicenseSource = [string]$licenseState.Source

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

# ---------------------------------------------------------------------------
# OneDrive (somente leitura), Teams (cache) e complementos do Outlook (lote 16)
# ---------------------------------------------------------------------------

$script:WinForgeTeamsCacheNames = @('TeamsNovo', 'TeamsClassicoCache', 'TeamsClassicoCodeCache', 'TeamsClassicoGpuCache', 'TeamsClassicoBlob', 'TeamsClassicoDatabases', 'TeamsClassicoIndexedDb', 'TeamsClassicoLocalStorage')

function ConvertTo-WinForgeMaskedEmail {
    # paulo@empresa.com.br vira p***@empresa.com.br: identifica a conta sem expor o endereço inteiro.
    param ([AllowEmptyString()][string]$Email = "")
    $email = ([string]$Email).Trim()
    if ($email -notmatch '^[^@\s]+@[^@\s]+$') { return "" }
    $parts = $email -split '@', 2
    return "$($parts[0].Substring(0, 1))***@$($parts[1])"
}

function Get-WinForgeOneDriveAccountSummary {
    # Avaliação pura das contas coletadas (ou fictícias): tipo, e-mail mascarado e pasta.
    param ([AllowEmptyCollection()][object[]]$Entries = @())
    $accounts = @()
    foreach ($entry in @($Entries)) {
        if ($null -eq $entry) { continue }
        $name = [string](Get-WinForgeAuditDataValue -Data $entry -Name 'Name')
        $kind = if ($name -match '^Business') { Get-WinForgeText 'Empresa' }
                elseif ($name -match '^Personal') { Get-WinForgeText 'Pessoal' }
                else { $name }
        $accounts += [PSCustomObject]@{
            Kind   = $kind
            Email  = ConvertTo-WinForgeMaskedEmail -Email ([string](Get-WinForgeAuditDataValue -Data $entry -Name 'UserEmail'))
            Folder = [string](Get-WinForgeAuditDataValue -Data $entry -Name 'UserFolder')
        }
    }
    return @($accounts)
}

function Get-WinForgeOneDriveData {
    $data = @{ Accounts = @(); Running = $null; FilesOnDemand = $null; RecentErrorCount = $null }
    if ([string]$env:OS -ne "Windows_NT") { return $data }
    try {
        $accountsKey = 'HKCU:\Software\Microsoft\OneDrive\Accounts'
        if (Test-Path -LiteralPath $accountsKey) {
            foreach ($key in @(Get-ChildItem -LiteralPath $accountsKey -ErrorAction SilentlyContinue)) {
                try {
                    $values = Get-ItemProperty -LiteralPath $key.PSPath -ErrorAction Stop
                    $data.Accounts += @{ Name = $key.PSChildName; UserEmail = [string]$values.UserEmail; UserFolder = [string]$values.UserFolder }
                }
                catch { Write-Verbose "OneDrive, conta: $($_.Exception.Message)" }
            }
        }
    }
    catch { Write-Verbose "OneDrive, contas: $($_.Exception.Message)" }
    try { $data.Running = (@(Get-Process -Name 'OneDrive' -ErrorAction SilentlyContinue).Count -gt 0) }
    catch { Write-Verbose "OneDrive, processo: $($_.Exception.Message)" }
    try {
        $root = Get-ItemProperty -LiteralPath 'HKCU:\Software\Microsoft\OneDrive' -ErrorAction Stop
        if ($null -ne $root.FilesOnDemandEnabled) { $data.FilesOnDemand = ([int]$root.FilesOnDemandEnabled -eq 1) }
    }
    catch { Write-Verbose "OneDrive, arquivos sob demanda: $($_.Exception.Message)" }
    # Erros recentes: só a contagem de linhas com erro no log mais novo (cauda de até 2 MB),
    # sem mostrar conteúdo, que pode trazer nomes de arquivos.
    try {
        $logRoot = Join-Path ([string]$env:LOCALAPPDATA) 'Microsoft\OneDrive\logs'
        if (Test-Path -LiteralPath $logRoot) {
            $log = @(Get-ChildItem -LiteralPath $logRoot -Recurse -File -Filter '*.log' -ErrorAction SilentlyContinue |
                Where-Object { $_.LastWriteTime -gt (Get-Date).AddDays(-7) } |
                Sort-Object LastWriteTime -Descending) | Select-Object -First 1
            if ($null -ne $log) {
                $stream = [System.IO.File]::Open($log.FullName, 'Open', 'Read', 'ReadWrite')
                try {
                    $start = [Math]::Max(0, $stream.Length - 2097152)
                    [void]$stream.Seek($start, 'Begin')
                    $reader = New-Object System.IO.StreamReader($stream)
                    $text = $reader.ReadToEnd()
                }
                finally { $stream.Dispose() }
                $data.RecentErrorCount = @([regex]::Matches($text, '(?im)\b(error|erro|failed|falha)\b')).Count
            }
        }
    }
    catch { Write-Verbose "OneDrive, erros recentes: $($_.Exception.Message)" }
    return $data
}

function Show-WinForgeOneDriveStatus {
    [void](Assert-WinForgeProfileAllows -Access "Read" -Name "Show-WinForgeOneDriveStatus")
    Write-WinForgeSection -Title (Get-WinForgeText 'Estado do OneDrive')
    $data = Get-WinForgeOneDriveData
    $accounts = @(Get-WinForgeOneDriveAccountSummary -Entries @($data.Accounts))
    if ($accounts.Count -eq 0) {
        Write-WinForgeStatus -Type Warning -Message (Get-WinForgeText 'Nenhuma conta do OneDrive configurada foi encontrada neste usuário. Se você usa o OneDrive, abra o aplicativo e entre na conta.')
        return
    }
    foreach ($account in $accounts) {
        $label = Get-WinForgeText 'Conta {0}' "$($account.Kind)"
        $value = if ($account.Email) { $account.Email } else { Get-WinForgeText 'e-mail não lido' }
        Write-WinForgeKeyValue -Label $label -Value $value
        if ($account.Folder) {
            $exists = Test-Path -LiteralPath $account.Folder
            $bytes = [int64]0
            if ($exists) {
                try { $bytes = [int64](@(Get-ChildItem -LiteralPath $account.Folder -Recurse -File -Force -ErrorAction SilentlyContinue) | Measure-Object -Property Length -Sum).Sum }
                catch { Write-Verbose "OneDrive, tamanho da pasta: $($_.Exception.Message)" }
            }
            Write-WinForgeKeyValue -Label (Get-WinForgeText 'Pasta local') -Value $(if ($exists) { Get-WinForgeText '{0} ({1} em arquivos locais)' "$($account.Folder)" "$(Format-WinForgeBytes -Bytes $bytes)" } else { Get-WinForgeText '{0} (não existe neste PC)' "$($account.Folder)" }) -Level $(if ($exists) { 'Ok' } else { 'Warn' })
        }
    }
    if ($null -ne $data.Running) {
        Write-WinForgeKeyValue -Label (Get-WinForgeText 'OneDrive rodando') -Value $(if ($data.Running) { Get-WinForgeText 'Sim' } else { Get-WinForgeText 'Não' }) -Level $(if ($data.Running) { 'Ok' } else { 'Warn' })
        if (-not $data.Running) {
            Write-WinForgeStatus -Type Warning -Message (Get-WinForgeText 'O OneDrive não está rodando: nada está sincronizando agora. Abra o OneDrive pelo menu Iniciar.')
        }
    }
    if ($null -ne $data.FilesOnDemand) {
        Write-WinForgeKeyValue -Label (Get-WinForgeText 'Arquivos sob demanda') -Value $(if ($data.FilesOnDemand) { Get-WinForgeText 'Ligado (baixa só o que você abre)' } else { Get-WinForgeText 'Desligado (tudo fica no PC)' })
    }
    if ($null -ne $data.RecentErrorCount) {
        Write-WinForgeKeyValue -Label (Get-WinForgeText 'Erros no log (7 dias)') -Value ([string]$data.RecentErrorCount) -Level $(if ($data.RecentErrorCount -gt 0) { 'Warn' } else { 'Ok' })
        if ($data.RecentErrorCount -gt 0) {
            Write-WinForgeStatus -Type Info -Message (Get-WinForgeText 'Há registros de erro recentes no log do OneDrive. Confira o ícone do OneDrive perto do relógio: ele mostra qual arquivo está com problema.')
        }
    }
    else {
        Write-WinForgeStatus -Type Info -Message (Get-WinForgeText 'Não foi possível ler o log de erros do OneDrive; o estado acima é o que deu para conferir.')
    }
}

function Get-WinForgeTeamsCacheRoots {
    # As únicas pastas que a limpeza pode tocar: caches conhecidos do Teams novo e do clássico.
    $local = [string]$env:LOCALAPPDATA
    $roaming = [string]$env:APPDATA
    if ([string]::IsNullOrWhiteSpace($local)) { return @() }
    $roots = @(
        @{ Name = 'TeamsNovo'; Label = (Get-WinForgeText 'Cache do Teams novo'); Path = (Join-Path $local 'Packages\MSTeams_8wekyb3d8bbwe\LocalCache\Microsoft\MSTeams') }
    )
    if (-not [string]::IsNullOrWhiteSpace($roaming)) {
        $classic = Join-Path $roaming 'Microsoft\Teams'
        $roots += @(
            @{ Name = 'TeamsClassicoCache'; Label = (Get-WinForgeText 'Cache do Teams clássico'); Path = (Join-Path $classic 'Cache') },
            @{ Name = 'TeamsClassicoCodeCache'; Label = (Get-WinForgeText 'Cache de código do Teams clássico'); Path = (Join-Path $classic 'Code Cache') },
            @{ Name = 'TeamsClassicoGpuCache'; Label = (Get-WinForgeText 'Cache de vídeo do Teams clássico'); Path = (Join-Path $classic 'GPUCache') },
            @{ Name = 'TeamsClassicoBlob'; Label = (Get-WinForgeText 'Cache de arquivos do Teams clássico'); Path = (Join-Path $classic 'blob_storage') },
            @{ Name = 'TeamsClassicoDatabases'; Label = (Get-WinForgeText 'Bancos locais do Teams clássico'); Path = (Join-Path $classic 'databases') },
            @{ Name = 'TeamsClassicoIndexedDb'; Label = (Get-WinForgeText 'Dados locais do Teams clássico (IndexedDB)'); Path = (Join-Path $classic 'IndexedDB') },
            @{ Name = 'TeamsClassicoLocalStorage'; Label = (Get-WinForgeText 'Armazenamento local do Teams clássico'); Path = (Join-Path $classic 'Local Storage') }
        )
    }
    return @($roots)
}

function Get-WinForgeTeamsCachePlan {
    # Plano puro: só entradas da lista conhecida; o resto é recusado antes de apagar.
    param ([AllowEmptyCollection()][object[]]$Entries = @())
    $plan = @()
    foreach ($entry in @($Entries)) {
        if ($null -eq $entry) { continue }
        if ([string]$entry.Name -notin $script:WinForgeTeamsCacheNames) { continue }
        if ([string]::IsNullOrWhiteSpace([string]$entry.Path)) { continue }
        $plan += [PSCustomObject]@{ Name = [string]$entry.Name; Label = [string]$entry.Label; Path = [string]$entry.Path; Bytes = [int64]$entry.Bytes }
    }
    return @($plan)
}

function Test-WinForgeTeamsOpen {
    if ([string]$env:OS -ne "Windows_NT") { return $false }
    foreach ($process in @('ms-teams', 'Teams', 'MSTeams')) {
        try { if (@(Get-Process -Name $process -ErrorAction SilentlyContinue).Count -gt 0) { return $true } }
        catch { Write-Verbose "Teams, processo ${process}: $($_.Exception.Message)" }
    }
    return $false
}

function Clear-WinForgeTeamsCache {
    [void](Assert-WinForgeProfileAllows -Access "Mutation" -Name "Clear-WinForgeTeamsCache")
    Write-WinForgeSection -Title (Get-WinForgeText 'Limpeza de cache do Teams')
    if (Test-WinForgeTeamsOpen) {
        Write-WinForgeStatus -Type Warning -Message (Get-WinForgeText 'Feche o Teams (inclusive o ícone perto do relógio) e tente de novo. Nada foi apagado.')
        return
    }
    $entries = @()
    foreach ($root in Get-WinForgeTeamsCacheRoots) {
        if (-not (Test-Path -LiteralPath $root.Path)) { continue }
        $bytes = [int64]0
        try { $bytes = [int64](@(Get-ChildItem -LiteralPath $root.Path -Recurse -File -Force -ErrorAction SilentlyContinue) | Measure-Object -Property Length -Sum).Sum }
        catch { Write-Verbose "Teams, tamanho do cache: $($_.Exception.Message)" }
        $entries += @{ Name = $root.Name; Label = $root.Label; Path = $root.Path; Bytes = $bytes }
    }
    $plan = @(Get-WinForgeTeamsCachePlan -Entries $entries | Where-Object { $_.Bytes -gt 0 })
    if ($plan.Count -eq 0) {
        Write-WinForgeStatus -Type Ok -Message (Get-WinForgeText 'Nenhum cache do Teams com conteúdo foi encontrado. Nada a limpar.')
        return
    }
    $total = [int64](@($plan) | Measure-Object -Property Bytes -Sum).Sum
    foreach ($item in $plan) {
        Write-WinForgeKeyValue -Label $item.Label -Value (Format-WinForgeBytes -Bytes $item.Bytes)
    }
    Write-WinForgeStatus -Type Info -Message (Get-WinForgeText 'Só o conteúdo destas pastas de cache é apagado. Conversas e arquivos ficam na nuvem; o Teams pode pedir para entrar de novo e vai recriar os caches.')
    if (-not (Confirm-WinForgeHighImpact -Id 'teams-cache' -Message (Get-WinForgeText 'Apagar {0} de cache do Teams das pastas acima? Não dá para desfazer, mas são só caches recriados pelo Teams.' "$(Format-WinForgeBytes -Bytes $total)"))) {
        Write-WinForgeStatus -Type Info -Message (Get-WinForgeText 'Nada foi apagado.')
        Write-WinForgeOfficeLog -Message "teams cache recusado bytes=$total"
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
    Write-WinForgeOfficeLog -Message "teams cache limpo pastas=$($plan.Count) bytes=$removed"
    Write-WinForgeStatus -Type Ok -Message (Get-WinForgeText 'Cache do Teams limpo: cerca de {0} liberados.' "$(Format-WinForgeBytes -Bytes $removed)")
}

function Get-WinForgeOutlookAddinState {
    # LoadBehavior: 3 carrega ao abrir; 2 desativado pela pessoa; 0/1 não carrega.
    param ($LoadBehavior = $null)
    if ($null -eq $LoadBehavior) { return [PSCustomObject]@{ Enabled = $false; Level = 'Warn'; Text = (Get-WinForgeText 'não foi possível ler') } }
    switch ([int]$LoadBehavior) {
        3 { return [PSCustomObject]@{ Enabled = $true; Level = 'Ok'; Text = (Get-WinForgeText 'ativo') } }
        2 { return [PSCustomObject]@{ Enabled = $false; Level = 'Warn'; Text = (Get-WinForgeText 'desativado') } }
        default { return [PSCustomObject]@{ Enabled = $false; Level = 'Warn'; Text = (Get-WinForgeText 'não carrega ao abrir') } }
    }
}

function ConvertFrom-WinForgeDisabledItemValue {
    # Os valores de DisabledItems são binários; tenta extrair textos legíveis (nome/caminho do
    # complemento). Sem texto legível, devolve vazio e a tela diz que não foi possível ler o nome.
    param ([AllowNull()]$Value)
    if ($null -eq $Value) { return "" }
    if ($Value -is [string]) { return [string]$Value }
    try {
        $bytes = [byte[]]$Value
        $unicode = [System.Text.Encoding]::Unicode.GetString($bytes)
        $found = @([regex]::Matches($unicode, '[\p{L}\p{N}][\p{L}\p{N} ._\-\\]{3,}') | ForEach-Object { $_.Value.Trim() } |
            Where-Object { $_ -match '[A-Za-z]{3,}' })
        if ($found.Count -eq 0) { return "" }
        return [string]($found | Sort-Object Length -Descending | Select-Object -First 1)
    }
    catch { return "" }
}

function Get-WinForgeOutlookAddinsData {
    $addins = @()
    $disabled = @()
    if ([string]$env:OS -ne "Windows_NT") { return @{ Addins = @(); Disabled = @() } }
    foreach ($hive in @('HKCU', 'HKLM')) {
        foreach ($officeKey in @('Software\Microsoft\Office\Outlook\Addins', 'Software\WOW6432Node\Microsoft\Office\Outlook\Addins')) {
            $path = "${hive}:\$officeKey"
            if (-not (Test-Path -LiteralPath $path)) { continue }
            foreach ($key in @(Get-ChildItem -LiteralPath $path -ErrorAction SilentlyContinue)) {
                try {
                    $values = Get-ItemProperty -LiteralPath $key.PSPath -ErrorAction Stop
                    $addins += [PSCustomObject]@{
                        ProgId = $key.PSChildName
                        FriendlyName = [string]$values.FriendlyName
                        LoadBehavior = $values.LoadBehavior
                        Hive = $hive
                    }
                }
                catch { Write-Verbose "Outlook, complemento: $($_.Exception.Message)" }
            }
        }
    }
    # Mesmo complemento em HKCU e HKLM: vale o HKCU, que é o que a pessoa pode mudar.
    $unique = @{}
    foreach ($addin in $addins) {
        if (-not $unique.ContainsKey($addin.ProgId) -or $addin.Hive -eq 'HKCU') { $unique[$addin.ProgId] = $addin }
    }
    foreach ($resiliency in @('Software\Microsoft\Office\16.0\Outlook\Resiliency\DisabledItems', 'Software\Microsoft\Office\16.0\Outlook\Resiliency\CrashingAddinList')) {
        $path = "HKCU:\$resiliency"
        if (-not (Test-Path -LiteralPath $path)) { continue }
        try {
            $values = Get-ItemProperty -LiteralPath $path -ErrorAction Stop
            foreach ($property in $values.PSObject.Properties) {
                if ($property.Name -match '^PS') { continue }
                $disabled += [PSCustomObject]@{
                    Key = $path
                    ValueName = $property.Name
                    Decoded = ConvertFrom-WinForgeDisabledItemValue -Value $property.Value
                }
            }
        }
        catch { Write-Verbose "Outlook, desativados: $($_.Exception.Message)" }
    }
    return @{ Addins = @($unique.Values); Disabled = @($disabled) }
}

function Show-WinForgeOutlookAddins {
    [void](Assert-WinForgeProfileAllows -Access "Read" -Name "Show-WinForgeOutlookAddins")
    Write-WinForgeSection -Title (Get-WinForgeText 'Complementos do Outlook')
    $data = Get-WinForgeOutlookAddinsData
    if (@($data.Addins).Count -eq 0 -and @($data.Disabled).Count -eq 0) {
        Write-WinForgeStatus -Type Info -Message (Get-WinForgeText 'Nenhum complemento do Outlook foi encontrado neste usuário.')
        return
    }
    $inactive = 0
    foreach ($addin in @($data.Addins | Sort-Object ProgId)) {
        $state = Get-WinForgeOutlookAddinState -LoadBehavior $addin.LoadBehavior
        if (-not $state.Enabled) { $inactive++ }
        $label = if ($addin.FriendlyName) { $addin.FriendlyName } else { $addin.ProgId }
        Write-WinForgeKeyValue -Label $label -Value (Get-WinForgeText '{0} ({1})' "$($state.Text)" "$($addin.ProgId)") -Level $state.Level
    }
    foreach ($item in @($data.Disabled)) {
        $inactive++
        $name = if ($item.Decoded) { $item.Decoded } else { Get-WinForgeText 'nome não legível no registro' }
        Write-WinForgeKeyValue -Label (Get-WinForgeText 'Desativado pelo Outlook') -Value $name -Level 'Warn'
    }
    if ($inactive -gt 0) {
        Write-WinForgeStatus -Type Warning -Message (Get-WinForgeText 'Há complemento desativado ou sem carregar. O Outlook costuma desativar o que trava ou demora; reative um por vez em "Reativar complemento do Outlook" e observe.')
    }
    else {
        Write-WinForgeStatus -Type Ok -Message (Get-WinForgeText 'Todos os complementos encontrados estão ativos.')
    }
}

function Enable-WinForgeOutlookAddin {
    [void](Assert-WinForgeProfileAllows -Access "Mutation" -Name "Enable-WinForgeOutlookAddin")
    Write-WinForgeSection -Title (Get-WinForgeText 'Reativar complemento do Outlook')
    if ('Outlook' -in @(Get-WinForgeOfficeOpenApps)) {
        Write-WinForgeStatus -Type Warning -Message (Get-WinForgeText 'Feche o Outlook e tente de novo. Nada foi alterado.')
        return
    }
    $data = Get-WinForgeOutlookAddinsData
    $candidates = @($data.Addins | Where-Object { -not (Get-WinForgeOutlookAddinState -LoadBehavior $_.LoadBehavior).Enabled })
    if ($candidates.Count -eq 0) {
        Write-WinForgeStatus -Type Ok -Message (Get-WinForgeText 'Nenhum complemento desativado foi encontrado para reativar.')
        return
    }
    $options = @()
    $index = 0
    foreach ($addin in $candidates) {
        $index++
        $label = if ($addin.FriendlyName) { $addin.FriendlyName } else { $addin.ProgId }
        $options += @{ Key = [string]$index; Label = $label; Description = $addin.ProgId }
    }
    $options += @{ Key = '0'; Label = (Get-WinForgeText 'Cancelar'); Exit = $true }
    $choice = Read-WinForgeChoice -Message (Get-WinForgeText 'Qual complemento reativar?') -Options $options -DefaultKey '0'
    if ($choice -eq '0' -or [string]::IsNullOrWhiteSpace([string]$choice)) {
        Write-WinForgeStatus -Type Info -Message (Get-WinForgeText 'Nada foi alterado.')
        return
    }
    $selected = $candidates[[int]$choice - 1]
    $label = if ($selected.FriendlyName) { $selected.FriendlyName } else { $selected.ProgId }
    if (-not (Confirm-WinForgeHighImpact -Id 'outlook-addin-enable' -Message (Get-WinForgeText 'Reativar o complemento {0}? Se ele foi desativado por travar ou demorar, o Outlook pode voltar a travar; nesse caso desative de novo em Arquivo, Opções, Suplementos.' "$label"))) {
        Write-WinForgeStatus -Type Info -Message (Get-WinForgeText 'Nada foi alterado.')
        return
    }
    # Backup do estado anterior no log, antes de mexer: valor antigo e entradas removidas.
    Write-WinForgeOfficeLog -Message "outlook complemento reativar progid=$($selected.ProgId) loadbehavior-antes=$($selected.LoadBehavior) hive=$($selected.Hive)"
    $keyPath = "HKCU:\Software\Microsoft\Office\Outlook\Addins\$($selected.ProgId)"
    try {
        if (-not (Test-Path -LiteralPath $keyPath)) { [void](New-Item -Path $keyPath -Force) }
        Set-ItemProperty -LiteralPath $keyPath -Name 'LoadBehavior' -Value 3 -ErrorAction Stop
        if ($selected.FriendlyName) { Set-ItemProperty -LiteralPath $keyPath -Name 'FriendlyName' -Value $selected.FriendlyName -ErrorAction SilentlyContinue }
    }
    catch {
        Write-WinForgeStatus -Type Error -Message (Get-WinForgeText 'Não foi possível reativar: {0}' "$($_.Exception.Message)")
        return
    }
    $removed = 0
    foreach ($item in @($data.Disabled)) {
        if ($item.Decoded -and ($item.Decoded -like "*$($selected.ProgId)*" -or ($selected.FriendlyName -and $item.Decoded -like "*$($selected.FriendlyName)*"))) {
            try {
                Remove-ItemProperty -LiteralPath $item.Key -Name $item.ValueName -ErrorAction Stop
                $removed++
            }
            catch { Write-Verbose "Outlook, remover desativado: $($_.Exception.Message)" }
        }
    }
    Write-WinForgeOfficeLog -Message "outlook complemento reativado progid=$($selected.ProgId) entradas-desativadas-removidas=$removed"
    Write-WinForgeStatus -Type Ok -Message (Get-WinForgeText 'Complemento {0} reativado. Abra o Outlook e observe; o estado anterior ficou registrado no log.' "$label")
}

Export-ModuleMember -Function *
