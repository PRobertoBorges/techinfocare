# SPDX-License-Identifier: GPL-3.0-only
# Copyright (C) 2026 Guilherme Henn
# Modo Bancada do TechInfoCare (TechInfoCare 4, Fase 3, lote 11): o diferencial do TechInfoCare v3.1.0 dentro da
# base nova. Uma tela só, somente leitura por padrão: auditoria resumida por faixa de risco (lote 10), programas
# desatualizados pelo winget só listando, prévia de limpeza só com totais, espaço livre, o que abre com o Windows
# e um plano de ação montado dos achados. Nada é corrigido pela coleta: executar é um segundo passo, com plano
# aprovável item a item (lote 3), e cada ação aprovada cai no fluxo que já existe, com a confirmação e a trava de
# perfil dele. No perfil Servidor a bancada é só leitura, sem plano executável e sem gravar snapshot.
#
# A comparação antes/depois usa um snapshot local mascarado (só contagens, faixas e números: sem nome de usuário,
# de máquina, de programa ou caminho), gravado na pasta de dados do próprio TechInfoCare nos perfis Casa e
# Técnico. As funções puras (plano de ação, snapshot, comparação) são as que os testes exercitam com dados
# fictícios; os coletores só leem.

# Os únicos comandos que um item executável do plano da bancada pode chamar: fluxos existentes, cada um com a
# confirmação própria. Item fora desta lista, ou com comando trocado, não executa.
$script:WinForgeBenchCommands = @{
    "bench.security-scan" = "Invoke-WinForgeSecurityCheck"
    "bench.signatures"    = "Update-WinForgeDefenderSignatures"
    "bench.cleanup"       = "Invoke-WinForgeQuickCleanup"
    "bench.features"      = "Set-WinForgeWindowsFeatures"
    "bench.winget"        = "Update-WinForgeSoftware"
    "bench.startup"       = "Set-WinForgeStartupItems"
}


function New-WinForgeBenchPlanItem {
    param (
        [Parameter(Mandatory)][string]$Id,
        [Parameter(Mandatory)][string]$Title,
        [Parameter(Mandatory)][string]$Description,
        [Parameter(Mandatory)][ValidateSet("Critico", "Alto", "Medio", "Baixo")][string]$Risk,
        [AllowEmptyString()][string]$Undo = "",
        [AllowEmptyString()][string]$Command = ""
    )

    return [PSCustomObject]@{
        Id          = $Id
        Title       = $Title
        Description = $Description
        Risk        = $Risk
        Undo        = $Undo
        Command     = $Command
        Executable  = (-not [string]::IsNullOrWhiteSpace($Command))
    }
}


function Get-WinForgeBenchActionPlan {
    <#
    O plano de ação, puro: achados da auditoria + contagens da bancada -> itens. Item executável só aponta para
    um fluxo existente da lista fechada acima; o resto vira item manual, com a recomendação do achado, para o
    técnico fazer fora da bancada. Gerar o plano não executa nada.
    #>
    param (
        [AllowEmptyCollection()][object[]]$Findings = @(),
        [int]$OutdatedCount = 0,
        [int64]$CleanupBytes = 0,
        [int]$StartupEnabled = 0
    )

    $items = @()
    $byId = @{}
    foreach ($finding in @($Findings)) { $byId[[string]$finding.Id] = $finding }
    $covered = @{}

    $worst = {
        param ([string[]]$Ids)
        $order = Get-WinForgeAuditRiskOrder
        $best = $null
        foreach ($id in $Ids) {
            if ($byId.ContainsKey($id) -and $byId[$id].Risk -ne "Ok") {
                if ($null -eq $best -or $order.IndexOf([string]$byId[$id].Risk) -lt $order.IndexOf([string]$best.Risk)) { $best = $byId[$id] }
            }
        }
        return $best
    }

    $scan = & $worst @("protecao.antivirus", "protecao.ameacas")
    if ($null -ne $scan) {
        $items += New-WinForgeBenchPlanItem -Id "bench.security-scan" -Risk ([string]$scan.Risk) `
            -Title (Get-WinForgeText 'Verificar vírus') `
            -Description (Get-WinForgeText 'Atualiza o antivírus e faz a verificação rápida do Defender, pelo fluxo de Segurança') `
            -Undo (Get-WinForgeText 'pela quarentena do Defender') -Command $script:WinForgeBenchCommands["bench.security-scan"]
        $covered["protecao.antivirus"] = $true; $covered["protecao.ameacas"] = $true; $covered["protecao.assinaturas"] = $true
    }
    elseif ($byId.ContainsKey("protecao.assinaturas") -and $byId["protecao.assinaturas"].Risk -ne "Ok") {
        $items += New-WinForgeBenchPlanItem -Id "bench.signatures" -Risk ([string]$byId["protecao.assinaturas"].Risk) `
            -Title (Get-WinForgeText 'Atualizar o antivírus') `
            -Description (Get-WinForgeText 'Baixa a lista mais nova de vírus do Windows Defender, pelo fluxo de Segurança') `
            -Undo (Get-WinForgeText 'não precisa desfazer') -Command $script:WinForgeBenchCommands["bench.signatures"]
        $covered["protecao.assinaturas"] = $true
    }

    $diskFinding = @($Findings | Where-Object { [string]$_.Id -like "disco.espaco.*" -and $_.Risk -in @("Critico", "Alto", "Medio") }) | Select-Object -First 1
    if ($null -ne $diskFinding -or $CleanupBytes -ge 1GB) {
        $risk = $(if ($null -ne $diskFinding) { [string]$diskFinding.Risk } else { "Baixo" })
        $items += New-WinForgeBenchPlanItem -Id "bench.cleanup" -Risk $risk `
            -Title (Get-WinForgeText 'Limpeza rápida') `
            -Description (Get-WinForgeText 'Apaga os temporários do usuário e do Windows pelo fluxo de Limpeza; a Lixeira, só se você confirmar lá') `
            -Undo (Get-WinForgeText 'não dá para desfazer') -Command $script:WinForgeBenchCommands["bench.cleanup"]
        foreach ($finding in @($Findings | Where-Object { [string]$_.Id -like "disco.espaco.*" })) { $covered[[string]$finding.Id] = $true }
    }

    $legacy = & $worst @("legado.smb1", "legado.powershell2", "legado.telnet")
    if ($null -ne $legacy) {
        $items += New-WinForgeBenchPlanItem -Id "bench.features" -Risk ([string]$legacy.Risk) `
            -Title (Get-WinForgeText 'Desligar recurso antigo do Windows') `
            -Description (Get-WinForgeText 'Abre os recursos opcionais para desligar o item antigo achado, com o aviso e a confirmação daquele fluxo') `
            -Undo (Get-WinForgeText 'religar o recurso, se um programa antigo precisar') -Command $script:WinForgeBenchCommands["bench.features"]
        $covered["legado.smb1"] = $true; $covered["legado.powershell2"] = $true; $covered["legado.telnet"] = $true
    }

    if ($OutdatedCount -gt 0) {
        $items += New-WinForgeBenchPlanItem -Id "bench.winget" -Risk "Medio" `
            -Title (Get-WinForgeText 'Atualizar programas') `
            -Description (Get-WinForgeText 'Abre a lista do winget para você escolher quais dos {0} programas com versão nova atualizar' "$OutdatedCount") `
            -Undo (Get-WinForgeText 'reinstalar a versão anterior, quando existir') -Command $script:WinForgeBenchCommands["bench.winget"]
    }

    if ($StartupEnabled -ge 10) {
        $items += New-WinForgeBenchPlanItem -Id "bench.startup" -Risk "Baixo" `
            -Title (Get-WinForgeText 'Revisar o que abre com o Windows') `
            -Description (Get-WinForgeText 'São {0} itens ligados na inicialização; abre a revisão para desligar o que não precisa' "$StartupEnabled") `
            -Undo (Get-WinForgeText 'pelo Histórico de mudanças') -Command $script:WinForgeBenchCommands["bench.startup"]
    }

    # O que sobrou de Médio para cima, sem fluxo executável seguro a partir da bancada, vira item manual com a
    # recomendação do achado: o plano mostra, a pessoa faz onde deve.
    foreach ($finding in @($Findings)) {
        if ($finding.Risk -notin @("Critico", "Alto", "Medio")) { continue }
        if ($covered.ContainsKey([string]$finding.Id)) { continue }
        $items += New-WinForgeBenchPlanItem -Id "manual.$($finding.Id)" -Risk ([string]$finding.Risk) `
            -Title ([string]$finding.Title) `
            -Description ([string]$finding.Recommendation)
    }

    $order = Get-WinForgeAuditRiskOrder
    return @($items | Sort-Object { $order.IndexOf($_.Risk) })
}


function Get-WinForgeBenchSnapshot {
    <#
    O snapshot da comparação, puro e mascarado: data, contagens por faixa, faixa de cada achado pelo Id e os
    números da bancada. Nenhum nome, caminho ou evidência entra — é o que pode ficar gravado e ser comparado
    depois sem carregar dado da máquina.
    #>
    param (
        [AllowEmptyCollection()][object[]]$Findings = @(),
        [int]$OutdatedCount = 0,
        [int64]$CleanupBytes = 0,
        [AllowNull()]$FreePercentMin = $null,
        [int]$StartupEnabled = 0,
        [datetime]$TakenAt = (Get-Date)
    )

    $summary = Get-WinForgeAuditSummary -Findings $Findings
    $risks = [ordered]@{}
    foreach ($finding in @($Findings)) { $risks[[string]$finding.Id] = [string]$finding.Risk }

    return [PSCustomObject]@{
        Format         = "TechInfoCare.Bancada"
        Version        = 1
        TakenAt        = $TakenAt.ToString("yyyy-MM-dd HH:mm:ss", [System.Globalization.CultureInfo]::InvariantCulture)
        Counts         = $summary.Counts
        FindingRisks   = $risks
        OutdatedCount  = $OutdatedCount
        CleanupBytes   = $CleanupBytes
        FreePercentMin = $FreePercentMin
        StartupEnabled = $StartupEnabled
    }
}


function Get-WinForgeBenchSnapshotPath {
    return (Join-Path (Join-Path (Get-WinForgeDataPath) "bancada") "ultimo-snapshot.json")
}


function Save-WinForgeBenchSnapshot {
    # Grava o snapshot mascarado na pasta de dados do TechInfoCare. No Servidor não grava: somente leitura.
    param ([Parameter(Mandatory)]$Snapshot)

    if (Test-WinForgeServerProfile) { return $false }

    try {
        $path = Get-WinForgeBenchSnapshotPath
        $directory = Split-Path -Parent $path
        if (-not (Test-Path -LiteralPath $directory)) { [void](New-Item -Path $directory -ItemType Directory -Force) }
        $json = $Snapshot | ConvertTo-Json -Depth 5
        [System.IO.File]::WriteAllText($path, $json, (New-Object System.Text.UTF8Encoding $false))
        return $true
    }
    catch {
        Write-Verbose "Bancada: snapshot não gravado: $($_.Exception.Message)"
        return $false
    }
}


function Read-WinForgeBenchSnapshot {
    # O snapshot anterior, ou $null. Arquivo é dado: formato e versão conferidos, tamanho limitado, nada executado.
    param ([AllowEmptyString()][string]$Path = "")

    if ([string]::IsNullOrWhiteSpace($Path)) { $Path = Get-WinForgeBenchSnapshotPath }
    try {
        if (-not (Test-Path -LiteralPath $Path)) { return $null }
        if ((Get-Item -LiteralPath $Path).Length -gt 256KB) { return $null }
        $snapshot = [System.IO.File]::ReadAllText($Path) | ConvertFrom-Json
        if ([string]$snapshot.Format -ne "TechInfoCare.Bancada" -or [int]$snapshot.Version -ne 1) { return $null }
        return $snapshot
    }
    catch {
        Write-Verbose "Bancada: snapshot não lido: $($_.Exception.Message)"
        return $null
    }
}


function Compare-WinForgeBenchSnapshot {
    <#
    A comparação antes/depois, pura: devolve linhas com Direction (Melhorou, Piorou, Igual) e texto em pt-BR.
    Faixa que cai é melhora; programa desatualizado, temporário e item de inicialização a menos também; espaço
    livre a mais também. Achado que mudou de faixa aparece pelo Id.
    #>
    param (
        [Parameter(Mandatory)]$Before,
        [Parameter(Mandatory)]$After
    )

    $lines = @()
    $order = Get-WinForgeAuditRiskOrder

    foreach ($risk in @("Critico", "Alto", "Medio")) {
        $beforeCount = [int](Get-WinForgeAuditDataValue -Data $Before.Counts -Name $risk)
        $afterCount = [int](Get-WinForgeAuditDataValue -Data $After.Counts -Name $risk)
        if ($beforeCount -eq $afterCount) { continue }
        $lines += [PSCustomObject]@{
            Direction = $(if ($afterCount -lt $beforeCount) { "Melhorou" } else { "Piorou" })
            Text      = (Get-WinForgeText 'Achados {0}: de {1} para {2}.' (Get-WinForgeAuditRiskLabel -Risk $risk) "$beforeCount" "$afterCount")
        }
    }

    $numbers = @(
        @{ Name = "OutdatedCount"; LowerIsBetter = $true; Text = (Get-WinForgeText 'Programas desatualizados: de {0} para {1}.') },
        @{ Name = "StartupEnabled"; LowerIsBetter = $true; Text = (Get-WinForgeText 'Itens ligados na inicialização: de {0} para {1}.') }
    )
    foreach ($number in $numbers) {
        $beforeValue = [int](Get-WinForgeAuditDataValue -Data $Before -Name $number.Name)
        $afterValue = [int](Get-WinForgeAuditDataValue -Data $After -Name $number.Name)
        if ($beforeValue -eq $afterValue) { continue }
        $improved = $(if ($number.LowerIsBetter) { $afterValue -lt $beforeValue } else { $afterValue -gt $beforeValue })
        $lines += [PSCustomObject]@{
            Direction = $(if ($improved) { "Melhorou" } else { "Piorou" })
            Text      = ($number.Text -f $beforeValue, $afterValue)
        }
    }

    $beforeCleanup = [int64](Get-WinForgeAuditDataValue -Data $Before -Name "CleanupBytes")
    $afterCleanup = [int64](Get-WinForgeAuditDataValue -Data $After -Name "CleanupBytes")
    if ($beforeCleanup -ne $afterCleanup) {
        $lines += [PSCustomObject]@{
            Direction = $(if ($afterCleanup -lt $beforeCleanup) { "Melhorou" } else { "Piorou" })
            Text      = (Get-WinForgeText 'Temporários e Lixeira na prévia: de {0} para {1}.' (Format-WinForgeBytes -Bytes $beforeCleanup) (Format-WinForgeBytes -Bytes $afterCleanup))
        }
    }

    $beforeFree = Get-WinForgeAuditDataValue -Data $Before -Name "FreePercentMin"
    $afterFree = Get-WinForgeAuditDataValue -Data $After -Name "FreePercentMin"
    if ($null -ne $beforeFree -and $null -ne $afterFree -and [double]$beforeFree -ne [double]$afterFree) {
        $lines += [PSCustomObject]@{
            Direction = $(if ([double]$afterFree -gt [double]$beforeFree) { "Melhorou" } else { "Piorou" })
            Text      = (Get-WinForgeText 'Espaço livre no disco mais cheio: de {0}% para {1}%.' ("{0:N0}" -f [double]$beforeFree) ("{0:N0}" -f [double]$afterFree))
        }
    }

    $beforeRisks = Get-WinForgeAuditDataValue -Data $Before -Name "FindingRisks"
    $afterRisks = Get-WinForgeAuditDataValue -Data $After -Name "FindingRisks"
    if ($null -ne $beforeRisks -and $null -ne $afterRisks) {
        $ids = @()
        if ($beforeRisks -is [hashtable] -or $beforeRisks -is [System.Collections.Specialized.OrderedDictionary]) { $ids += @($beforeRisks.Keys) }
        else { $ids += @($beforeRisks.PSObject.Properties | ForEach-Object { $_.Name }) }
        foreach ($id in ($ids | Select-Object -Unique)) {
            $beforeRisk = [string](Get-WinForgeAuditDataValue -Data $beforeRisks -Name ([string]$id))
            $afterRisk = [string](Get-WinForgeAuditDataValue -Data $afterRisks -Name ([string]$id))
            if ([string]::IsNullOrWhiteSpace($afterRisk) -or $beforeRisk -eq $afterRisk) { continue }
            $lines += [PSCustomObject]@{
                Direction = $(if ($order.IndexOf($afterRisk) -gt $order.IndexOf($beforeRisk)) { "Melhorou" } else { "Piorou" })
                Text      = (Get-WinForgeText 'Achado {0}: de {1} para {2}.' "$id" (Get-WinForgeAuditRiskLabel -Risk $beforeRisk) (Get-WinForgeAuditRiskLabel -Risk $afterRisk))
            }
        }
    }

    if ($lines.Count -eq 0) {
        $lines += [PSCustomObject]@{ Direction = "Igual"; Text = (Get-WinForgeText 'Nada mudou nos números comparados desde a última bancada.') }
    }

    return $lines
}


function Get-WinForgeBenchCleanupPreview {
    <#
    A prévia de limpeza, só totais: temporários do usuário, temporários do Windows, cache de downloads do
    Windows Update e Lixeira (contagem e tamanho). Nenhum arquivo é listado nem apagado. O que não der para ler
    vem $null, diferente de zero.
    #>
    $preview = [PSCustomObject]@{
        UserTempBytes    = $null
        WindowsTempBytes = $null
        UpdateCacheBytes = $null
        RecycleCount     = $null
        RecycleBytes     = $null
        TotalBytes       = [int64]0
    }
    if ([string]$env:OS -ne "Windows_NT") { return $preview }

    try {
        if (Get-Command Get-WinForgeFolderSize -ErrorAction SilentlyContinue) {
            $preview.UserTempBytes = Get-WinForgeFolderSize -Path (Get-WinForgeUserTempPath) -Cleanup
            $preview.WindowsTempBytes = Get-WinForgeFolderSize -Path (Get-WinForgeWindowsTempPath) -Cleanup
            $preview.UpdateCacheBytes = Get-WinForgeFolderSize -Path (Join-Path (Get-WinForgeWindowsFolder) "SoftwareDistribution\Download")
        }
    }
    catch { Write-Verbose "Bancada, prévia de limpeza: $($_.Exception.Message)" }

    try {
        if (Get-Command Get-WinForgeRecycleBinContents -ErrorAction SilentlyContinue) {
            $recycle = Get-WinForgeRecycleBinContents
            if ($null -ne $recycle) {
                $preview.RecycleCount = [int]$recycle.Count
                $preview.RecycleBytes = [int64]$recycle.SizeBytes
            }
        }
    }
    catch { Write-Verbose "Bancada, Lixeira: $($_.Exception.Message)" }

    foreach ($value in @($preview.UserTempBytes, $preview.WindowsTempBytes, $preview.UpdateCacheBytes, $preview.RecycleBytes)) {
        if ($null -ne $value) { $preview.TotalBytes += [int64]$value }
    }

    return $preview
}


function Get-WinForgeBenchOutdated {
    <#
    Programas desatualizados, só listando: a mesma consulta de leitura do winget ("winget upgrade", que não
    instala nem atualiza nada). A consulta pode atualizar o cache do catálogo da fonte e aceita o acordo da
    fonte, como nas outras telas — a bancada avisa isso antes. Sem winget ou sem resposta, Problem diz o motivo.
    #>
    $result = [PSCustomObject]@{ Packages = @(); Held = 0; Problem = "" }
    if ([string]$env:OS -ne "Windows_NT") {
        $result.Problem = (Get-WinForgeText 'o winget só existe no Windows')
        return $result
    }

    try {
        if (-not (Get-Command Start-WinForgeWingetUpgradeRead -ErrorAction SilentlyContinue)) {
            $result.Problem = (Get-WinForgeText 'o winget não está disponível')
            return $result
        }
        $read = Start-WinForgeWingetUpgradeRead
        if ($null -eq $read) {
            $result.Problem = (Get-WinForgeText 'o winget não está disponível')
            return $result
        }
        $received = Receive-WinForgeWingetRead -Task $read
        if ($null -eq $received.Run) {
            $result.Problem = [string]$received.Problem
            return $result
        }
        $run = $received.Run
        $result.Held = Get-WinForgeWingetHeldCount -Lines $run.Lines
        if (Test-WinForgeWingetNoUpgradeOutput -OutputText $run.Text -ExitCode $run.ExitCode) { return $result }
        $result.Packages = @(ConvertFrom-WinForgeWingetTable -Lines $run.Lines)
        if ($result.Packages.Count -eq 0 -and $run.ExitCode -ne 0) {
            $result.Problem = (Get-WinForgeText 'o winget não conseguiu listar as atualizações')
        }
    }
    catch {
        $result.Problem = $_.Exception.Message
    }

    return $result
}


function Get-WinForgeBenchStartup {
    # O que abre com o Windows, só contagem e nomes de exibição (para a tela local; o snapshot guarda só a
    # contagem). Leitura pelas entradas que a tela de inicialização já lê.
    $result = [PSCustomObject]@{ Total = 0; Enabled = 0; Labels = @() }
    if ([string]$env:OS -ne "Windows_NT") { return $result }

    try {
        if (Get-Command Get-WinForgeStartupEntries -ErrorAction SilentlyContinue) {
            $entries = @(Get-WinForgeStartupEntries)
            $result.Total = $entries.Count
            $enabled = @($entries | Where-Object { [bool](Get-WinForgeJsonValue -Object $_ -Name "Enabled" -Default $true) })
            $result.Enabled = $enabled.Count
            $result.Labels = @($enabled | ForEach-Object { [string](Get-WinForgeJsonValue -Object $_ -Name "Label" -Default "") } |
                Where-Object { -not [string]::IsNullOrWhiteSpace($_) })
        }
    }
    catch { Write-Verbose "Bancada, inicialização: $($_.Exception.Message)" }

    return $result
}


function Get-WinForgeBenchDisks {
    # Espaço livre por unidade fixa, só leitura.
    $disks = @()
    if ([string]$env:OS -ne "Windows_NT") { return $disks }

    try {
        $disks = @(Get-CimInstance -ClassName Win32_LogicalDisk -Filter "DriveType=3" -ErrorAction Stop |
            Where-Object { $_.Size -gt 0 } |
            ForEach-Object {
                [PSCustomObject]@{
                    Letter      = [string]$_.DeviceID
                    FreeBytes   = [int64]$_.FreeSpace
                    SizeBytes   = [int64]$_.Size
                    FreePercent = [Math]::Round(100.0 * $_.FreeSpace / $_.Size, 1)
                }
            })
    }
    catch { Write-Verbose "Bancada, discos: $($_.Exception.Message)" }

    return $disks
}


function Write-WinForgeBenchLog {
    # O registro da bancada no perfil Técnico (logs\bancada.log): só perfil e contagens, nenhum dado da máquina.
    param (
        [AllowEmptyCollection()][object[]]$Findings = @(),
        [int]$OutdatedCount = 0
    )

    try {
        $directory = Join-Path (Get-WinForgeDataPath) "logs"
        if (-not (Test-Path -LiteralPath $directory)) { [void](New-Item -Path $directory -ItemType Directory -Force) }
        $summary = Get-WinForgeAuditSummary -Findings $Findings
        $line = "$((Get-Date).ToString('yyyy-MM-dd HH:mm:ss', [System.Globalization.CultureInfo]::InvariantCulture)) BANCADA perfil=$(Get-WinForgeProfile) critico=$($summary.Counts['Critico']) alto=$($summary.Counts['Alto']) medio=$($summary.Counts['Medio']) desatualizados=$OutdatedCount"
        Add-Content -LiteralPath (Join-Path $directory "bancada.log") -Value $line -Encoding UTF8
    }
    catch {
        Write-Verbose "Bancada: log não gravado: $($_.Exception.Message)"
    }
}


function Read-WinForgeBenchPlanApproval {
    <#
    O plano aprovável da bancada (regra do lote 3): itens executáveis, item a item, com o que fazem, o risco e o
    desfazer. Item de risco Alto ou Crítico nasce desmarcado. Devolve os Ids aprovados, ou $null sem aprovação:
    sem aprovar, nada executa. No Servidor o plano nem abre.
    #>
    param ([AllowEmptyCollection()][object[]]$Items = @())

    [void](Assert-WinForgeProfileAllows -Access "Mutation" -Name "Show-WinForgeBench" -Confirmed:$true)

    $executable = @($Items | Where-Object { $_.Executable })
    if ($executable.Count -eq 0) { return $null }

    Write-WinForgeSection -Title (Get-WinForgeText 'Plano de ação da bancada')
    Write-WinForgeStatus -Type Info -Passing -Message (Get-WinForgeText 'Confira o plano antes de executar: desmarque o que você não quer fazer. Cada item abre o fluxo dele, com a confirmação de lá. Nada roda sem a sua aprovação.')
    Write-Host ""

    $options = @(
        foreach ($item in $executable) {
            @{
                Key         = [string]$item.Id
                Label       = [string]$item.Title
                Description = (Get-WinForgeText '{0} · Risco: {1} · Desfazer: {2}' "$($item.Description)" (Get-WinForgeAuditRiskLabel -Risk ([string]$item.Risk)) "$($item.Undo)")
                Selected    = ([string]$item.Risk -in @("Medio", "Baixo"))
            }
        }
    )

    try {
        $picked = Read-WinForgeMultiSelect -Message (Get-WinForgeText 'Plano de ação da bancada: marcado entra na execução') -Options $options -AllowNone `
            -ConfirmLabel (Get-WinForgeText 'Aprovar o plano') -CancelLabel (Get-WinForgeText 'Cancelar')
    }
    catch {
        Write-Verbose "Plano da bancada sem resposta: $($_.Exception.Message)"
        $picked = $null
    }

    if ($null -eq $picked -or @($picked).Count -eq 0) {
        Write-WinForgePlanLog -Message "NAO-APROVADO perfil=$(Get-WinForgeProfile) plano=Bancada"
        return $null
    }

    $approved = @($executable | Where-Object { @($picked) -contains [string]$_.Id } | ForEach-Object { [string]$_.Id })
    $unchecked = @($executable | Where-Object { $approved -notcontains [string]$_.Id } | ForEach-Object { [string]$_.Id })
    Write-WinForgePlanLog -Message "APROVADO perfil=$(Get-WinForgeProfile) plano=Bancada itens=$($approved -join ',') desmarcados=$(if ($unchecked.Count -gt 0) { $unchecked -join ',' } else { '-' })"
    Set-WinForgeProfileFlowConfirmed -Confirmed $true

    return $approved
}


function Invoke-WinForgeBenchPlan {
    <#
    Executa só os itens aprovados, só os da lista fechada de comandos, um de cada vez, dentro do contexto de
    plano aprovado. Item desmarcado, manual, desconhecido ou com comando trocado não executa. Cada fluxo chamado
    mantém a confirmação e a trava dele. -Executor injeta a chamada nos testes. Devolve o resultado por item.
    #>
    param (
        [AllowEmptyCollection()][object[]]$Items = @(),
        [AllowEmptyCollection()][string[]]$ApprovedIds = @(),
        [AllowNull()][scriptblock]$Executor = $null
    )

    [void](Assert-WinForgeProfileAllows -Access "Mutation" -Name "Show-WinForgeBench" -Confirmed:$true)

    $results = @()
    $token = Start-WinForgeApprovedPlan -Name "Bancada" -ItemIds $ApprovedIds
    try {
        foreach ($item in @($Items)) {
            if ($ApprovedIds -notcontains [string]$item.Id) { continue }
            $expected = $script:WinForgeBenchCommands[[string]$item.Id]
            if ([string]::IsNullOrWhiteSpace([string]$expected) -or [string]$item.Command -ne [string]$expected) {
                $results += [PSCustomObject]@{ Id = [string]$item.Id; Kind = "Skipped" }
                continue
            }
            try {
                if ($null -ne $Executor) { [void](& $Executor ([string]$expected)) }
                else { [void](& ([string]$expected)) }
                $results += [PSCustomObject]@{ Id = [string]$item.Id; Kind = "Ok" }
            }
            catch {
                Write-Verbose "Bancada, item $($item.Id): $($_.Exception.Message)"
                $results += [PSCustomObject]@{ Id = [string]$item.Id; Kind = "Failed" }
            }
        }
    }
    finally {
        Stop-WinForgeApprovedPlan -Token $token
    }

    $ran = @($results | Where-Object { $_.Kind -eq "Ok" } | ForEach-Object { $_.Id })
    $failed = @($results | Where-Object { $_.Kind -eq "Failed" } | ForEach-Object { $_.Id })
    Write-WinForgePlanLog -Message "RESULTADO perfil=$(Get-WinForgeProfile) plano=Bancada executados=$(if ($ran.Count -gt 0) { $ran -join ',' } else { '-' }) falhos=$(if ($failed.Count -gt 0) { $failed -join ',' } else { '-' })"

    return $results
}


function Show-WinForgeBench {
    <#
    A tela da bancada (janela e console leem a mesma saída). Coleta somente leitura nos três perfis; o plano de
    ação só vira execução com pergunta padrão Não, plano aprovável item a item e os fluxos existentes. Servidor:
    sem plano executável e sem gravar snapshot. Casa: auditoria resumida e inicialização só em contagem.
    #>
    [void](Assert-WinForgeProfileAllows -Access "Read" -Name "Show-WinForgeBench")
    $profile = Get-WinForgeProfile

    Write-WinForgeSection -Title (Get-WinForgeText 'Modo Bancada')
    Write-WinForgeStatus -Type Info -Message (Get-WinForgeText 'Bancada somente leitura: auditoria, programas desatualizados, prévia de limpeza e inicialização, sem alterar nada. A consulta ao winget só lista; ela pode atualizar o cache do catálogo da fonte e aceita o acordo da fonte.')

    $findings = @(Invoke-WinForgeAudit)
    $outdated = Get-WinForgeBenchOutdated
    $cleanup = Get-WinForgeBenchCleanupPreview
    $startup = Get-WinForgeBenchStartup
    $disks = @(Get-WinForgeBenchDisks)

    Write-WinForgeKeyValue -Label (Get-WinForgeText 'Resumo por faixa de risco') -Value (Format-WinForgeAuditSummary -Findings $findings)
    foreach ($finding in @($findings | Where-Object { $_.Risk -in @("Critico", "Alto", "Medio") })) {
        $level = $(if ($finding.Risk -eq "Medio") { "Warn" } else { "Bad" })
        Write-WinForgeKeyValue -Label (Get-WinForgeText '{0} · {1}' (Get-WinForgeAuditRiskLabel -Risk $finding.Risk) "$($finding.Area)") `
            -Value (Get-WinForgeText '{0}: {1}' "$($finding.Title)" "$($finding.Evidence)") -Level $level
    }

    if (-not [string]::IsNullOrWhiteSpace([string]$outdated.Problem)) {
        Write-WinForgeKeyValue -Label (Get-WinForgeText 'Programas desatualizados') -Value (Get-WinForgeText 'Não foi possível listar: {0}.' "$($outdated.Problem)") -Level "Warn"
    }
    else {
        Write-WinForgeKeyValue -Label (Get-WinForgeText 'Programas desatualizados') -Value (Get-WinForgeText '{0} com versão nova no winget (só listados, nada foi atualizado).' "$(Format-WinForgeCount -Count @($outdated.Packages).Count -One (Get-WinForgeText 'programa') -Many (Get-WinForgeText 'programas'))")
        foreach ($package in @($outdated.Packages)) {
            Write-WinForgeKeyValue -Label ([string]$package.Nome) -Value (Get-WinForgeText '{0} → {1}' "$($package.Versao)" "$($package.Disponivel)")
        }
        if ([int]$outdated.Held -gt 0) {
            Write-WinForgeStatus -Type Info -Message (Get-WinForgeText '{0} com versão nova ficaram de fora: estão marcados para não atualizar.' "$(Format-WinForgeCount -Count ([int]$outdated.Held) -One (Get-WinForgeText 'programa') -Many (Get-WinForgeText 'programas'))")
        }
    }

    $cleanupParts = @()
    if ($null -ne $cleanup.UserTempBytes) { $cleanupParts += (Get-WinForgeText 'temporários do usuário {0}' (Format-WinForgeBytes -Bytes $cleanup.UserTempBytes)) }
    if ($null -ne $cleanup.WindowsTempBytes) { $cleanupParts += (Get-WinForgeText 'temporários do Windows {0}' (Format-WinForgeBytes -Bytes $cleanup.WindowsTempBytes)) }
    if ($null -ne $cleanup.UpdateCacheBytes) { $cleanupParts += (Get-WinForgeText 'cache do Windows Update {0}' (Format-WinForgeBytes -Bytes $cleanup.UpdateCacheBytes)) }
    if ($null -ne $cleanup.RecycleBytes) { $cleanupParts += (Get-WinForgeText 'Lixeira {0} ({1} item(ns))' (Format-WinForgeBytes -Bytes $cleanup.RecycleBytes) "$($cleanup.RecycleCount)") }
    Write-WinForgeKeyValue -Label (Get-WinForgeText 'Prévia de limpeza (só totais, nada foi apagado)') `
        -Value $(if ($cleanupParts.Count -gt 0) { $cleanupParts -join " · " } else { (Get-WinForgeText 'Não foi possível ler os totais agora.') })

    foreach ($disk in $disks) {
        Write-WinForgeKeyValue -Label (Get-WinForgeText 'Espaço livre na unidade {0}' "$($disk.Letter)") `
            -Value (Get-WinForgeText '{0} livres de {1} ({2}%).' (Format-WinForgeBytes -Bytes $disk.FreeBytes) (Format-WinForgeBytes -Bytes $disk.SizeBytes) ("{0:N0}" -f [double]$disk.FreePercent))
    }

    Write-WinForgeKeyValue -Label (Get-WinForgeText 'Abre com o Windows') `
        -Value (Get-WinForgeText '{0} de {1} itens ligados na inicialização.' "$($startup.Enabled)" "$($startup.Total)")
    if ($profile -ne "Casa") {
        foreach ($label in @($startup.Labels)) {
            Write-WinForgeKeyValue -Label (Get-WinForgeText 'Inicialização') -Value ([string]$label)
        }
    }

    $freePercentMin = $null
    if ($disks.Count -gt 0) { $freePercentMin = ($disks | Measure-Object -Property FreePercent -Minimum).Minimum }
    $snapshot = Get-WinForgeBenchSnapshot -Findings $findings -OutdatedCount @($outdated.Packages).Count `
        -CleanupBytes ([int64]$cleanup.TotalBytes) -FreePercentMin $freePercentMin -StartupEnabled ([int]$startup.Enabled)

    $previous = Read-WinForgeBenchSnapshot
    if ($null -ne $previous) {
        Write-WinForgeSection -Title (Get-WinForgeText 'Comparação com a última bancada')
        foreach ($line in @(Compare-WinForgeBenchSnapshot -Before $previous -After $snapshot)) {
            $level = switch ($line.Direction) { "Melhorou" { "Ok" } "Piorou" { "Bad" } default { "Normal" } }
            $directionLabel = switch ($line.Direction) { "Melhorou" { (Get-WinForgeText 'Melhorou') } "Piorou" { (Get-WinForgeText 'Piorou') } default { (Get-WinForgeText 'Igual') } }
            Write-WinForgeKeyValue -Label $directionLabel -Value ([string]$line.Text) -Level $level
        }
    }

    if ($profile -eq "Tecnico") { Write-WinForgeBenchLog -Findings $findings -OutdatedCount @($outdated.Packages).Count }
    if (-not (Save-WinForgeBenchSnapshot -Snapshot $snapshot) -and $profile -ne "Servidor") {
        Write-WinForgeStatus -Type Warning -Message (Get-WinForgeText 'O snapshot da bancada não foi gravado; a comparação da próxima vez fica sem esta referência.')
    }

    $plan = @(Get-WinForgeBenchActionPlan -Findings $findings -OutdatedCount @($outdated.Packages).Count `
        -CleanupBytes ([int64]$cleanup.TotalBytes) -StartupEnabled ([int]$startup.Enabled))

    Write-WinForgeSection -Title (Get-WinForgeText 'Plano de ação')
    if ($plan.Count -eq 0) {
        Write-WinForgeStatus -Type Success -Message (Get-WinForgeText 'Nada no plano de ação: nenhum achado de Médio para cima, programa desatualizado ou limpeza grande.')
        return
    }
    foreach ($item in $plan) {
        $kind = $(if ($item.Executable) { (Get-WinForgeText 'executável pelo plano aprovável') } else { (Get-WinForgeText 'manual') })
        Write-WinForgeKeyValue -Label (Get-WinForgeText '{0} · {1}' (Get-WinForgeAuditRiskLabel -Risk ([string]$item.Risk)) "$($item.Title)") `
            -Value (Get-WinForgeText '{0} ({1})' "$($item.Description)" "$kind")
    }

    if ($profile -eq "Servidor") {
        Write-WinForgeStatus -Type Info -Message (Get-WinForgeText 'Perfil Servidor: o plano fica só como recomendação, sem execução a partir da bancada.')
        return
    }

    if (@($plan | Where-Object { $_.Executable }).Count -eq 0) { return $plan }

    $execute = $false
    try {
        $execute = Confirm-WinForgeAction -Message (Get-WinForgeText 'Executar itens do plano de ação agora, com aprovação item a item?') -DefaultKey "N"
    }
    catch {
        Write-Verbose "Bancada sem resposta: $($_.Exception.Message)"
        $execute = $false
    }
    if (-not $execute) {
        Write-WinForgeStatus -Type Info -Message (Get-WinForgeText 'Nada foi executado. O plano fica como recomendação.')
        return
    }

    $approved = Read-WinForgeBenchPlanApproval -Items $plan
    if ($null -eq $approved) {
        Write-WinForgeStatus -Type Info -Message (Get-WinForgeText 'Plano não aprovado: nada foi executado.')
        return
    }

    [void](Invoke-WinForgeBenchPlan -Items $plan -ApprovedIds @($approved))
    return
}


Export-ModuleMember -Function *
