# SPDX-License-Identifier: GPL-3.0-only
# Copyright (C) 2026 Guilherme Henn
# Auditoria somente leitura do TechInfoCare (TechInfoCare 4, Fase 3, lote 10): os diferenciais do
# TechInfoCare v3.x (auditoria de servidor, auditoria Office e relatório por faixa de risco) dentro da base
# nova. Este módulo só lê: nenhum coletor altera sistema, serviço, registro ou arquivo da máquina auditada, e
# nenhum achado corrige nada — a recomendação diz o que fazer, e a correção, se a pessoa quiser, passa pelos
# fluxos que já existem (plano aprovável e confirmação). Por isso a auditoria é classificada como leitura no
# gate de perfil (lote 2) e roda nos três perfis: Servidor e Técnico com a auditoria completa (o Técnico com
# registro em logs\auditoria.log, só contagens), Casa com a versão resumida.
#
# A avaliação (Get-WinForgeAuditFindings) é pura: recebe os dados coletados e devolve achados com faixa de
# risco (Crítico/Alto/Médio/Baixo/OK), evidência curta e recomendação em português simples. É ela que os
# testes exercitam com dados fictícios. A coleta (Get-WinForgeAuditData) lê do Windows, bloco a bloco, e o que
# não der para ler vira "não foi possível ler", nunca um chute. Nomes de contas e de compartilhamentos não
# entram na evidência (só contagens), e chave de produto nunca é lida.

$script:WinForgeAuditCache = $null
$script:WinForgeAuditDataCache = $null


function New-WinForgeAuditFinding {
    param (
        [Parameter(Mandatory)][string]$Id,
        [Parameter(Mandatory)][string]$Area,
        [Parameter(Mandatory)][string]$Title,
        [Parameter(Mandatory)][ValidateSet("Critico", "Alto", "Medio", "Baixo", "Ok")][string]$Risk,
        [Parameter(Mandatory)][AllowEmptyString()][string]$Evidence,
        [AllowEmptyString()][string]$Recommendation = ""
    )

    return [PSCustomObject]@{
        Id             = $Id
        Area           = $Area
        Title          = $Title
        Risk           = $Risk
        Evidence       = $Evidence
        Recommendation = $Recommendation
    }
}


function Get-WinForgeAuditRiskLabel {
    param ([Parameter(Mandatory)][string]$Risk)

    switch ($Risk) {
        "Critico" { return (Get-WinForgeText 'Crítico') }
        "Alto"    { return (Get-WinForgeText 'Alto') }
        "Medio"   { return (Get-WinForgeText 'Médio') }
        "Baixo"   { return (Get-WinForgeText 'Baixo') }
        default   { return (Get-WinForgeText 'OK') }
    }
}


function Get-WinForgeAuditRiskOrder {
    # A ordem das faixas no relatório e na tela: do mais grave ao OK.
    return @("Critico", "Alto", "Medio", "Baixo", "Ok")
}


function Get-WinForgeAuditSummary {
    # A contagem por faixa, para o resumo no topo do relatório e da tela.
    param ([AllowEmptyCollection()][object[]]$Findings = @())

    $counts = [ordered]@{}
    foreach ($risk in (Get-WinForgeAuditRiskOrder)) {
        $counts[$risk] = @($Findings | Where-Object { $_.Risk -eq $risk }).Count
    }

    return [PSCustomObject]@{ Counts = $counts; Total = @($Findings).Count }
}


function Format-WinForgeAuditSummary {
    param ([AllowEmptyCollection()][object[]]$Findings = @())

    $summary = Get-WinForgeAuditSummary -Findings $Findings
    $parts = @()
    foreach ($risk in (Get-WinForgeAuditRiskOrder)) {
        $parts += (Get-WinForgeText '{0}: {1}' (Get-WinForgeAuditRiskLabel -Risk $risk) "$($summary.Counts[$risk])")
    }

    return ($parts -join " · ")
}


function Get-WinForgeAuditDataValue {
    # Um valor dos dados coletados; ausente ou nulo devolve $null (não lido), sem inventar padrão.
    param (
        [AllowNull()]$Data,
        [Parameter(Mandatory)][string]$Name
    )

    if ($null -eq $Data) { return $null }
    if ($Data -is [hashtable]) {
        if ($Data.ContainsKey($Name)) { return $Data[$Name] }
        return $null
    }
    $property = $Data.PSObject.Properties[$Name]
    if ($null -ne $property) { return $property.Value }
    return $null
}


function New-WinForgeAuditUnreadFinding {
    # O que não deu para ler aparece como Baixo com a evidência honesta, em vez de sumir ou virar OK.
    param (
        [Parameter(Mandatory)][string]$Id,
        [Parameter(Mandatory)][string]$Area,
        [Parameter(Mandatory)][string]$Title
    )

    return (New-WinForgeAuditFinding -Id $Id -Area $Area -Title $Title -Risk "Baixo" `
        -Evidence (Get-WinForgeText 'Não foi possível ler esta parte agora.') `
        -Recommendation (Get-WinForgeText 'Rode a auditoria de novo, se puder como Administrador, para esta parte ser lida.'))
}


function Get-WinForgeCertificateRisk {
    # A faixa de um certificado pelo vencimento: vencido é crítico (assinatura e acesso param), 30 dias
    # alto (renovar já), 90 dias médio (planejar). Ainda não válido também é médio: não serve hoje.
    param (
        [Parameter(Mandatory)][int]$DaysRemaining,
        [bool]$NotYetValid = $false
    )

    if ($DaysRemaining -lt 0) { return "Critico" }
    if ($DaysRemaining -le 30) { return "Alto" }
    if ($DaysRemaining -le 90 -or $NotYetValid) { return "Medio" }
    return "Ok"
}


function Test-WinForgeBroadExclusion {
    # Exclusão do Defender ampla demais: disco inteiro, raiz de pastas do sistema ou curinga. Exclusão
    # pontual (uma pasta de trabalho, um programa) é médio; ampla é alto, porque cega o antivírus numa
    # área inteira. Só classifica o texto; o caminho nunca entra na evidência.
    param ([AllowEmptyString()][string]$Value, [ValidateSet("Path", "Process", "Extension")][string]$Kind = "Path")

    $text = ([string]$Value).Trim().Trim('"')
    if ([string]::IsNullOrWhiteSpace($text)) { return $false }
    if ($text -eq "*" -or $text -eq "*.*") { return $true }
    if ($Kind -eq "Extension") { return ($text -match '^\*?\.?(exe|dll|ps1|bat|cmd|vbs|js|msi)$') }
    if ($Kind -eq "Process") { return ($text -match '^\*') }
    $normalized = $text.Replace("/", "\").TrimEnd("\")
    if ($normalized -match '^[A-Za-z]:$') { return $true }
    if ($normalized -match '^[A-Za-z]:\\(Users|Windows|Program Files( \(x86\))?|ProgramData)$') { return $true }
    if ($normalized -match '^%(USERPROFILE|SystemDrive|SystemRoot|ProgramFiles|ProgramData)%$') { return $true }
    if ($normalized -match '^[A-Za-z]:\\Users\\[^\\]+$') { return $true }
    return $false
}


function Get-WinForgeRiskyPortLabel {
    # Portas escutando que merecem destaque na auditoria, com o nome do serviço em português simples.
    param ([Parameter(Mandatory)][int]$Port)

    switch ($Port) {
        21   { return (Get-WinForgeText 'FTP (sem criptografia)') }
        23   { return (Get-WinForgeText 'Telnet (sem criptografia)') }
        135  { return (Get-WinForgeText 'RPC do Windows') }
        445  { return (Get-WinForgeText 'Compartilhamento de arquivos (SMB)') }
        3389 { return (Get-WinForgeText 'Área de Trabalho Remota (RDP)') }
        5985 { return (Get-WinForgeText 'Gerenciamento remoto (WinRM)') }
        5986 { return (Get-WinForgeText 'Gerenciamento remoto seguro (WinRM)') }
        default { return "" }
    }
}


function ConvertFrom-WinForgeDsregStatus {
    # O dsregcmd /status resumido aos três vínculos. Nenhum identificador (tenant, dispositivo, usuário)
    # é aproveitado: só sim/não de Entra ID (AzureAdJoined), domínio e conta de trabalho/escola.
    param ([AllowEmptyString()][string]$Text)

    $result = @{ AzureAdJoined = $null; DomainJoined = $null; WorkplaceJoined = $null }
    foreach ($line in ([string]$Text -split "`r?`n")) {
        if ($line -match '^\s*(AzureAdJoined|DomainJoined|WorkplaceJoined)\s*:\s*(YES|NO)\s*$') {
            $result[$Matches[1]] = ($Matches[2] -eq "YES")
        }
    }
    return $result
}


function Get-WinForgeCertificateData {
    # Certificados pessoais do usuário e da máquina, somente leitura: assunto e emissor resumidos,
    # vencimento, dias restantes e se há chave privada. A chave nunca é exportada nem lida, e nenhuma
    # senha é pedida. Fora do Windows devolve $null (não lido).
    if ([string]$env:OS -ne "Windows_NT") { return $null }

    $certificates = @()
    $readAny = $false
    foreach ($store in @(
        @{ Path = "Cert:\CurrentUser\My"; Name = "Usuario" },
        @{ Path = "Cert:\LocalMachine\My"; Name = "Maquina" }
    )) {
        try {
            foreach ($cert in @(Get-ChildItem -LiteralPath $store.Path -ErrorAction Stop)) {
                $readAny = $true
                $subject = ""
                $issuer = ""
                try { $subject = [string]$cert.GetNameInfo("SimpleName", $false) } catch { $subject = [string]$cert.Subject }
                try { $issuer = [string]$cert.GetNameInfo("SimpleName", $true) } catch { $issuer = [string]$cert.Issuer }
                $certificates += @{
                    Store         = $store.Name
                    Subject       = $subject
                    Issuer        = $issuer
                    NotAfter      = $cert.NotAfter.ToString("yyyy-MM-dd", [System.Globalization.CultureInfo]::InvariantCulture)
                    DaysRemaining = [int][Math]::Floor(($cert.NotAfter - (Get-Date)).TotalDays)
                    NotYetValid   = [bool]($cert.NotBefore -gt (Get-Date))
                    HasPrivateKey = [bool]$cert.HasPrivateKey
                }
            }
            $readAny = $true
        }
        catch { Write-Verbose "Auditoria pro, certificados $($store.Name): $($_.Exception.Message)" }
    }
    if (-not $readAny) { return $null }
    return @($certificates | Sort-Object { [int]$_.DaysRemaining })
}



function Get-WinForgeAuditFindings {
    <#
    A avaliação pura: dados coletados -> achados por faixa de risco. -Scope Resumida (perfil Casa) fica com
    sistema, disco, proteção, atualizações e Office; Completa (Técnico e Servidor) soma serviços, eventos,
    contas, compartilhamentos e itens antigos. Nenhum achado executa correção.
    #>
    param (
        [AllowNull()]$Data,
        [ValidateSet("Completa", "Resumida")][string]$Scope = "Completa"
    )

    $findings = @()
    $complete = ($Scope -eq "Completa")
    $isServer = [bool](Get-WinForgeAuditDataValue -Data $Data -Name "IsServer")

    # --- Sistema -----------------------------------------------------------
    $osCaption = Get-WinForgeAuditDataValue -Data $Data -Name "OsCaption"
    if ([string]::IsNullOrWhiteSpace([string]$osCaption)) {
        $findings += New-WinForgeAuditUnreadFinding -Id "sistema.versao" -Area (Get-WinForgeText 'Sistema') -Title (Get-WinForgeText 'Versão do Windows')
    }
    else {
        $build = Get-WinForgeAuditDataValue -Data $Data -Name "OsBuild"
        $findings += New-WinForgeAuditFinding -Id "sistema.versao" -Area (Get-WinForgeText 'Sistema') -Title (Get-WinForgeText 'Versão do Windows') -Risk "Ok" `
            -Evidence (Get-WinForgeText '{0} (compilação {1})' "$osCaption" "$build")
    }

    $uptimeDays = Get-WinForgeAuditDataValue -Data $Data -Name "UptimeDays"
    if ($null -ne $uptimeDays) {
        $days = [int]$uptimeDays
        if ($days -ge 90) {
            $findings += New-WinForgeAuditFinding -Id "sistema.tempo-ligado" -Area (Get-WinForgeText 'Sistema') -Title (Get-WinForgeText 'Tempo ligado sem reiniciar') -Risk "Alto" `
                -Evidence (Get-WinForgeText 'Ligado há {0} dias sem reiniciar.' "$days") `
                -Recommendation (Get-WinForgeText 'Agende um reinício: atualizações e correções só entram de verdade depois dele.')
        }
        elseif ($days -ge 30) {
            $findings += New-WinForgeAuditFinding -Id "sistema.tempo-ligado" -Area (Get-WinForgeText 'Sistema') -Title (Get-WinForgeText 'Tempo ligado sem reiniciar') -Risk "Medio" `
                -Evidence (Get-WinForgeText 'Ligado há {0} dias sem reiniciar.' "$days") `
                -Recommendation (Get-WinForgeText 'Reinicie quando puder, para as atualizações terminarem de entrar.')
        }
        else {
            $findings += New-WinForgeAuditFinding -Id "sistema.tempo-ligado" -Area (Get-WinForgeText 'Sistema') -Title (Get-WinForgeText 'Tempo ligado sem reiniciar') -Risk "Ok" `
                -Evidence (Get-WinForgeText 'Ligado há {0} dias.' "$days")
        }
    }

    $pendingReboot = Get-WinForgeAuditDataValue -Data $Data -Name "PendingReboot"
    if ($null -ne $pendingReboot) {
        if ([bool]$pendingReboot) {
            $findings += New-WinForgeAuditFinding -Id "sistema.reinicio-pendente" -Area (Get-WinForgeText 'Sistema') -Title (Get-WinForgeText 'Reinício pendente') -Risk "Medio" `
                -Evidence (Get-WinForgeText 'Há uma alteração esperando reinício para terminar.') `
                -Recommendation (Get-WinForgeText 'Reinicie na próxima janela possível; até lá, parte da atualização não vale.')
        }
        else {
            $findings += New-WinForgeAuditFinding -Id "sistema.reinicio-pendente" -Area (Get-WinForgeText 'Sistema') -Title (Get-WinForgeText 'Reinício pendente') -Risk "Ok" `
                -Evidence (Get-WinForgeText 'Nada esperando reinício.')
        }
    }

    # --- Discos ------------------------------------------------------------
    $disks = Get-WinForgeAuditDataValue -Data $Data -Name "Disks"
    if ($null -eq $disks) {
        $findings += New-WinForgeAuditUnreadFinding -Id "disco.espaco" -Area (Get-WinForgeText 'Discos') -Title (Get-WinForgeText 'Espaço livre nos discos')
    }
    else {
        foreach ($disk in @($disks)) {
            $letter = [string](Get-WinForgeAuditDataValue -Data $disk -Name "Letter")
            $freePercent = Get-WinForgeAuditDataValue -Data $disk -Name "FreePercent"
            if ($null -eq $freePercent) { continue }
            $free = [double]$freePercent
            $risk = "Ok"
            $recommendation = ""
            if ($free -lt 5) { $risk = "Critico"; $recommendation = (Get-WinForgeText 'Libere espaço já: disco quase cheio trava atualização, backup e o próprio Windows.') }
            elseif ($free -lt 10) { $risk = "Alto"; $recommendation = (Get-WinForgeText 'Libere espaço nesta semana e veja o que está crescendo sem parar.') }
            elseif ($free -lt 15) { $risk = "Medio"; $recommendation = (Get-WinForgeText 'Planeje liberar espaço antes que vire urgência.') }
            $findings += New-WinForgeAuditFinding -Id "disco.espaco.$letter" -Area (Get-WinForgeText 'Discos') -Title (Get-WinForgeText 'Espaço livre na unidade {0}' "$letter") -Risk $risk `
                -Evidence (Get-WinForgeText '{0}% livre.' ("{0:N0}" -f $free)) -Recommendation $recommendation
        }
    }

    $diskHealth = Get-WinForgeAuditDataValue -Data $Data -Name "DiskHealth"
    if ($null -ne $diskHealth) {
        $failing = @($diskHealth | Where-Object { [bool](Get-WinForgeAuditDataValue -Data $_ -Name "Failing") })
        if ($failing.Count -gt 0) {
            $findings += New-WinForgeAuditFinding -Id "disco.saude" -Area (Get-WinForgeText 'Discos') -Title (Get-WinForgeText 'Saúde dos discos (SMART)') -Risk "Critico" `
                -Evidence (Get-WinForgeText '{0} com sinal de falha próxima.' "$(Format-WinForgeCount -Count $failing.Count -One (Get-WinForgeText 'disco') -Many (Get-WinForgeText 'discos'))") `
                -Recommendation (Get-WinForgeText 'Faça backup do que importa agora e troque o disco: sinal de falha não espera.')
        }
        else {
            $findings += New-WinForgeAuditFinding -Id "disco.saude" -Area (Get-WinForgeText 'Discos') -Title (Get-WinForgeText 'Saúde dos discos (SMART)') -Risk "Ok" `
                -Evidence (Get-WinForgeText 'Nenhum disco com sinal de falha.')
        }
    }

    # --- Serviços e eventos (só na completa) --------------------------------
    if ($complete) {
        $stopped = Get-WinForgeAuditDataValue -Data $Data -Name "CriticalServicesStopped"
        if ($null -eq $stopped) {
            $findings += New-WinForgeAuditUnreadFinding -Id "servicos.criticos" -Area (Get-WinForgeText 'Serviços') -Title (Get-WinForgeText 'Serviços importantes parados')
        }
        elseif (@($stopped).Count -gt 0) {
            $findings += New-WinForgeAuditFinding -Id "servicos.criticos" -Area (Get-WinForgeText 'Serviços') -Title (Get-WinForgeText 'Serviços importantes parados') -Risk "Alto" `
                -Evidence (Get-WinForgeText 'Parados, devendo estar ligados: {0}.' ((@($stopped) | ForEach-Object { [string]$_ }) -join ", ")) `
                -Recommendation (Get-WinForgeText 'Veja por que pararam antes de religar: serviço importante parado costuma ser sintoma, não causa.')
        }
        else {
            $findings += New-WinForgeAuditFinding -Id "servicos.criticos" -Area (Get-WinForgeText 'Serviços') -Title (Get-WinForgeText 'Serviços importantes parados') -Risk "Ok" `
                -Evidence (Get-WinForgeText 'Todos os serviços importantes estão ligados.')
        }

        $eventErrors = Get-WinForgeAuditDataValue -Data $Data -Name "EventErrors7Days"
        if ($null -eq $eventErrors) {
            $findings += New-WinForgeAuditUnreadFinding -Id "eventos.erros" -Area (Get-WinForgeText 'Eventos') -Title (Get-WinForgeText 'Erros recentes no registro do Windows')
        }
        else {
            $count = [int]$eventErrors
            $risk = "Ok"; $recommendation = ""
            if ($count -gt 50) { $risk = "Alto"; $recommendation = (Get-WinForgeText 'Abra o Visualizador de Eventos e agrupe por origem: volume assim costuma ter uma causa só.') }
            elseif ($count -gt 10) { $risk = "Medio"; $recommendation = (Get-WinForgeText 'Confira as origens que mais repetem no Visualizador de Eventos.') }
            $findings += New-WinForgeAuditFinding -Id "eventos.erros" -Area (Get-WinForgeText 'Eventos') -Title (Get-WinForgeText 'Erros recentes no registro do Windows') -Risk $risk `
                -Evidence (Get-WinForgeText '{0} nos últimos 7 dias.' "$(Format-WinForgeCount -Count $count -One (Get-WinForgeText 'erro grave') -Many (Get-WinForgeText 'erros graves'))") -Recommendation $recommendation
        }
    }

    # --- Inicialização (só na completa) --------------------------------------
    if ($complete) {
        $bootAverage = Get-WinForgeAuditDataValue -Data $Data -Name "BootAverageSeconds"
        if ($null -ne $bootAverage) {
            $seconds = [int]$bootAverage
            $risk = "Ok"; $recommendation = ""
            if ($seconds -gt 240) { $risk = "Alto"; $recommendation = (Get-WinForgeText 'Veja quem atrasa em Diagnóstico > Inicialização lenta e desligue o que não precisa abrir junto com o Windows.') }
            elseif ($seconds -gt 120) { $risk = "Medio"; $recommendation = (Get-WinForgeText 'Veja quem atrasa em Diagnóstico > Inicialização lenta: programa de inicialização costuma ser o motivo.') }
            $findings += New-WinForgeAuditFinding -Id "sistema.inicializacao" -Area (Get-WinForgeText 'Sistema') -Title (Get-WinForgeText 'Tempo de inicialização') -Risk $risk `
                -Evidence (Get-WinForgeText 'Inicialização média de {0} s nas últimas vezes registradas.' "$seconds") -Recommendation $recommendation
        }
    }

    # --- Autoruns (só na completa) -------------------------------------------
    if ($complete) {
        $autorunHigh = Get-WinForgeAuditDataValue -Data $Data -Name "AutorunHighRiskCount"
        $autorunMissing = Get-WinForgeAuditDataValue -Data $Data -Name "AutorunMissingCount"
        if ($null -ne $autorunHigh -or $null -ne $autorunMissing) {
            $highCount = if ($null -ne $autorunHigh) { [int]$autorunHigh } else { 0 }
            $missingCount = if ($null -ne $autorunMissing) { [int]$autorunMissing } else { 0 }
            if ($highCount -gt 0) {
                $findings += New-WinForgeAuditFinding -Id "sistema.autoruns" -Area (Get-WinForgeText 'Sistema') -Title (Get-WinForgeText 'Programas que abrem sozinhos') -Risk "Alto" `
                    -Evidence (Get-WinForgeText '{0} item(ns) de risco alto e {1} apontando para arquivo que sumiu.' "$highCount" "$missingCount") `
                    -Recommendation (Get-WinForgeText 'Confira em Diagnóstico > O que abre sozinho (autoruns): sem assinatura em pasta gravável ou comando codificado merece verificação completa do Defender.')
            }
            elseif ($missingCount -gt 0) {
                $findings += New-WinForgeAuditFinding -Id "sistema.autoruns" -Area (Get-WinForgeText 'Sistema') -Title (Get-WinForgeText 'Programas que abrem sozinhos') -Risk "Medio" `
                    -Evidence (Get-WinForgeText '{0} item(ns) apontando para arquivo que não existe mais.' "$missingCount") `
                    -Recommendation (Get-WinForgeText 'Confira em Diagnóstico > O que abre sozinho (autoruns) e limpe a entrada órfã pelo caminho indicado.')
            }
            else {
                $findings += New-WinForgeAuditFinding -Id "sistema.autoruns" -Area (Get-WinForgeText 'Sistema') -Title (Get-WinForgeText 'Programas que abrem sozinhos') -Risk "Ok" `
                    -Evidence (Get-WinForgeText 'Nenhum autorun de risco alto nem arquivo sumido.')
            }
        }
    }

    # --- Proteção -----------------------------------------------------------
    $antivirus = Get-WinForgeAuditDataValue -Data $Data -Name "AntivirusEnabled"
    $realTime = Get-WinForgeAuditDataValue -Data $Data -Name "RealTimeProtectionEnabled"
    if ($null -eq $antivirus) {
        $findings += New-WinForgeAuditUnreadFinding -Id "protecao.antivirus" -Area (Get-WinForgeText 'Proteção') -Title (Get-WinForgeText 'Antivírus ligado')
    }
    elseif (-not [bool]$antivirus -or ($null -ne $realTime -and -not [bool]$realTime)) {
        $findings += New-WinForgeAuditFinding -Id "protecao.antivirus" -Area (Get-WinForgeText 'Proteção') -Title (Get-WinForgeText 'Antivírus ligado') -Risk "Critico" `
            -Evidence (Get-WinForgeText 'A proteção em tempo real está desligada.') `
            -Recommendation (Get-WinForgeText 'Religue a proteção já e rode uma verificação completa: sem ela, nada barra arquivo malicioso.')
    }
    else {
        $findings += New-WinForgeAuditFinding -Id "protecao.antivirus" -Area (Get-WinForgeText 'Proteção') -Title (Get-WinForgeText 'Antivírus ligado') -Risk "Ok" `
            -Evidence (Get-WinForgeText 'Proteção em tempo real ligada.')
    }

    $signatureAge = Get-WinForgeAuditDataValue -Data $Data -Name "SignatureAgeDays"
    if ($null -ne $signatureAge) {
        $age = [int]$signatureAge
        $risk = "Ok"; $recommendation = ""
        if ($age -gt 7) { $risk = "Alto"; $recommendation = (Get-WinForgeText 'Atualize as assinaturas do antivírus: lista velha não conhece ameaça nova.') }
        elseif ($age -gt 3) { $risk = "Medio"; $recommendation = (Get-WinForgeText 'Atualize as assinaturas do antivírus quando puder.') }
        $findings += New-WinForgeAuditFinding -Id "protecao.assinaturas" -Area (Get-WinForgeText 'Proteção') -Title (Get-WinForgeText 'Idade das assinaturas do antivírus') -Risk $risk `
            -Evidence (Get-WinForgeText 'Assinaturas de {0} atrás.' "$(Format-WinForgeCount -Count $age -One (Get-WinForgeText 'dia') -Many (Get-WinForgeText 'dias'))") -Recommendation $recommendation
    }

    $threats = Get-WinForgeAuditDataValue -Data $Data -Name "ActiveThreats"
    if ($null -ne $threats -and [int]$threats -gt 0) {
        $findings += New-WinForgeAuditFinding -Id "protecao.ameacas" -Area (Get-WinForgeText 'Proteção') -Title (Get-WinForgeText 'Ameaças ativas') -Risk "Critico" `
            -Evidence (Get-WinForgeText '{0} no antivírus.' "$(Format-WinForgeCount -Count ([int]$threats) -One (Get-WinForgeText 'ameaça ativa') -Many (Get-WinForgeText 'ameaças ativas'))") `
            -Recommendation (Get-WinForgeText 'Trate as ameaças na Segurança do Windows antes de qualquer outra coisa.')
    }

    $firewallOff = Get-WinForgeAuditDataValue -Data $Data -Name "FirewallProfilesOff"
    if ($null -ne $firewallOff) {
        if (@($firewallOff).Count -gt 0) {
            $findings += New-WinForgeAuditFinding -Id "protecao.firewall" -Area (Get-WinForgeText 'Proteção') -Title (Get-WinForgeText 'Firewall ligado') -Risk "Alto" `
                -Evidence (Get-WinForgeText 'Firewall desligado {0}: {1}.' "$(if (@($firewallOff).Count -eq 1) { Get-WinForgeText 'no perfil' } else { Get-WinForgeText 'nos perfis' })" ((@($firewallOff) | ForEach-Object { [string]$_ }) -join ", ")) `
                -Recommendation (Get-WinForgeText 'Religue o firewall em todos os perfis, salvo regra pensada e documentada.')
        }
        else {
            $findings += New-WinForgeAuditFinding -Id "protecao.firewall" -Area (Get-WinForgeText 'Proteção') -Title (Get-WinForgeText 'Firewall ligado') -Risk "Ok" `
                -Evidence (Get-WinForgeText 'Firewall ligado em todos os perfis.')
        }
    }

    # --- Windows Update ------------------------------------------------------
    $updateDisabled = Get-WinForgeAuditDataValue -Data $Data -Name "WindowsUpdateDisabled"
    if ($null -ne $updateDisabled -and [bool]$updateDisabled) {
        $findings += New-WinForgeAuditFinding -Id "atualizacao.desligada" -Area (Get-WinForgeText 'Atualizações') -Title (Get-WinForgeText 'Atualização automática do Windows') -Risk "Alto" `
            -Evidence (Get-WinForgeText 'A atualização automática está desligada ou o serviço está desativado.') `
            -Recommendation (Get-WinForgeText 'Religue a atualização automática: correção de segurança que não entra é porta aberta.')
    }

    $lastUpdateAge = Get-WinForgeAuditDataValue -Data $Data -Name "LastUpdateAgeDays"
    if ($null -eq $lastUpdateAge) {
        $findings += New-WinForgeAuditUnreadFinding -Id "atualizacao.ultima" -Area (Get-WinForgeText 'Atualizações') -Title (Get-WinForgeText 'Última atualização instalada')
    }
    else {
        $age = [int]$lastUpdateAge
        $risk = "Ok"; $recommendation = ""
        if ($age -gt 60) { $risk = "Alto"; $recommendation = (Get-WinForgeText 'Instale as atualizações pendentes: dois meses sem correção é risco conhecido e explorado.') }
        elseif ($age -gt 35) { $risk = "Medio"; $recommendation = (Get-WinForgeText 'Procure atualizações: já passou do ciclo mensal.') }
        $findings += New-WinForgeAuditFinding -Id "atualizacao.ultima" -Area (Get-WinForgeText 'Atualizações') -Title (Get-WinForgeText 'Última atualização instalada') -Risk $risk `
            -Evidence (Get-WinForgeText 'Última atualização há {0}.' "$(Format-WinForgeCount -Count $age -One (Get-WinForgeText 'dia') -Many (Get-WinForgeText 'dias'))") -Recommendation $recommendation
    }

    # --- Contas, compartilhamentos e itens antigos (só na completa) ----------
    if ($complete) {
        $admins = Get-WinForgeAuditDataValue -Data $Data -Name "LocalAdminCount"
        if ($null -eq $admins) {
            $findings += New-WinForgeAuditUnreadFinding -Id "contas.admins" -Area (Get-WinForgeText 'Contas') -Title (Get-WinForgeText 'Contas administradoras locais')
        }
        else {
            $count = [int]$admins
            $risk = "Ok"; $recommendation = ""
            if ($count -gt 4) { $risk = "Alto"; $recommendation = (Get-WinForgeText 'Reduza as contas administradoras ao mínimo: cada uma é uma chave-mestra da máquina.') }
            elseif ($count -gt 2) { $risk = "Medio"; $recommendation = (Get-WinForgeText 'Confira se todas essas contas administradoras ainda são necessárias.') }
            $findings += New-WinForgeAuditFinding -Id "contas.admins" -Area (Get-WinForgeText 'Contas') -Title (Get-WinForgeText 'Contas administradoras locais') -Risk $risk `
                -Evidence (Get-WinForgeText '{0} no grupo Administradores.' "$(Format-WinForgeCount -Count $count -One (Get-WinForgeText 'conta') -Many (Get-WinForgeText 'contas'))") -Recommendation $recommendation
        }

        $guest = Get-WinForgeAuditDataValue -Data $Data -Name "GuestEnabled"
        if ($null -ne $guest -and [bool]$guest) {
            $findings += New-WinForgeAuditFinding -Id "contas.convidado" -Area (Get-WinForgeText 'Contas') -Title (Get-WinForgeText 'Conta Convidado') -Risk "Alto" `
                -Evidence (Get-WinForgeText 'A conta Convidado está habilitada.') `
                -Recommendation (Get-WinForgeText 'Desabilite a conta Convidado: ela não tem dono e ninguém confere o uso dela.')
        }

        $builtinAdmin = Get-WinForgeAuditDataValue -Data $Data -Name "BuiltinAdminEnabled"
        if ($null -ne $builtinAdmin -and [bool]$builtinAdmin) {
            $findings += New-WinForgeAuditFinding -Id "contas.admin-interno" -Area (Get-WinForgeText 'Contas') -Title (Get-WinForgeText 'Administrador interno do Windows') -Risk "Medio" `
                -Evidence (Get-WinForgeText 'A conta interna Administrador está habilitada.') `
                -Recommendation (Get-WinForgeText 'Prefira uma conta administradora nomeada e desabilite a interna, ou proteja-a com senha forte guardada.')
        }

        $shares = Get-WinForgeAuditDataValue -Data $Data -Name "ShareCount"
        $everyoneFull = Get-WinForgeAuditDataValue -Data $Data -Name "ShareEveryoneFull"
        if ($null -eq $shares) {
            $findings += New-WinForgeAuditUnreadFinding -Id "rede.compartilhamentos" -Area (Get-WinForgeText 'Rede') -Title (Get-WinForgeText 'Pastas compartilhadas')
        }
        elseif ($null -ne $everyoneFull -and [bool]$everyoneFull) {
            $findings += New-WinForgeAuditFinding -Id "rede.compartilhamentos" -Area (Get-WinForgeText 'Rede') -Title (Get-WinForgeText 'Pastas compartilhadas') -Risk "Critico" `
                -Evidence (Get-WinForgeText '{0}, com escrita liberada para todos.' "$(Format-WinForgeCount -Count ([int]$shares) -One (Get-WinForgeText 'pasta compartilhada') -Many (Get-WinForgeText 'pastas compartilhadas'))") `
                -Recommendation (Get-WinForgeText 'Tire a escrita de "Todos" já: quem alcança a rede escreve, apaga e planta arquivo.')
        }
        elseif ([int]$shares -gt 0) {
            $findings += New-WinForgeAuditFinding -Id "rede.compartilhamentos" -Area (Get-WinForgeText 'Rede') -Title (Get-WinForgeText 'Pastas compartilhadas') -Risk "Baixo" `
                -Evidence (Get-WinForgeText '{0} na rede.' "$(Format-WinForgeCount -Count ([int]$shares) -One (Get-WinForgeText 'pasta compartilhada') -Many (Get-WinForgeText 'pastas compartilhadas'))") `
                -Recommendation (Get-WinForgeText 'Confira de tempos em tempos se cada compartilhamento ainda precisa existir.')
        }
        else {
            $findings += New-WinForgeAuditFinding -Id "rede.compartilhamentos" -Area (Get-WinForgeText 'Rede') -Title (Get-WinForgeText 'Pastas compartilhadas') -Risk "Ok" `
                -Evidence (Get-WinForgeText 'Nenhuma pasta compartilhada além das internas do Windows.')
        }

        $smb1 = Get-WinForgeAuditDataValue -Data $Data -Name "Smb1Enabled"
        if ($null -ne $smb1) {
            if ([bool]$smb1) {
                $findings += New-WinForgeAuditFinding -Id "legado.smb1" -Area (Get-WinForgeText 'Itens antigos') -Title (Get-WinForgeText 'SMB 1.0 (compartilhamento antigo)') -Risk $(if ($isServer) { "Critico" } else { "Alto" }) `
                    -Evidence (Get-WinForgeText 'O SMB 1.0 está ligado.') `
                    -Recommendation (Get-WinForgeText 'Desligue o SMB 1.0: é o protocolo do WannaCry e nada atual precisa dele.')
            }
            else {
                $findings += New-WinForgeAuditFinding -Id "legado.smb1" -Area (Get-WinForgeText 'Itens antigos') -Title (Get-WinForgeText 'SMB 1.0 (compartilhamento antigo)') -Risk "Ok" `
                    -Evidence (Get-WinForgeText 'SMB 1.0 desligado.')
            }
        }

        foreach ($legacy in @(
            @{ Key = "PowerShellV2Enabled"; Id = "legado.powershell2"; Title = (Get-WinForgeText 'PowerShell 2.0 (antigo)'); Risk = "Medio";
               Evidence = (Get-WinForgeText 'O PowerShell 2.0 está ligado.');
               Recommendation = (Get-WinForgeText 'Desligue o PowerShell 2.0: ele escapa de registros que as versões atuais deixam.') },
            @{ Key = "TelnetEnabled"; Id = "legado.telnet"; Title = (Get-WinForgeText 'Telnet (sem criptografia)'); Risk = "Alto";
               Evidence = (Get-WinForgeText 'O Telnet está ligado.');
               Recommendation = (Get-WinForgeText 'Desligue o Telnet: ele manda senha em texto puro pela rede.') }
        )) {
            $value = Get-WinForgeAuditDataValue -Data $Data -Name $legacy.Key
            if ($null -ne $value -and [bool]$value) {
                $findings += New-WinForgeAuditFinding -Id $legacy.Id -Area (Get-WinForgeText 'Itens antigos') -Title $legacy.Title -Risk $legacy.Risk `
                    -Evidence $legacy.Evidence -Recommendation $legacy.Recommendation
            }
        }

        $rdp = Get-WinForgeAuditDataValue -Data $Data -Name "RdpEnabled"
        $nla = Get-WinForgeAuditDataValue -Data $Data -Name "RdpNlaEnabled"
        if ($null -ne $rdp -and [bool]$rdp) {
            if ($null -ne $nla -and -not [bool]$nla) {
                $findings += New-WinForgeAuditFinding -Id "rede.remota" -Area (Get-WinForgeText 'Rede') -Title (Get-WinForgeText 'Área de Trabalho Remota') -Risk "Alto" `
                    -Evidence (Get-WinForgeText 'Acesso remoto ligado, sem exigir autenticação antes de abrir a tela de entrada.') `
                    -Recommendation (Get-WinForgeText 'Exija a autenticação no nível da rede (NLA) ou desligue o acesso remoto se ninguém usa.')
            }
            else {
                $findings += New-WinForgeAuditFinding -Id "rede.remota" -Area (Get-WinForgeText 'Rede') -Title (Get-WinForgeText 'Área de Trabalho Remota') -Risk "Medio" `
                    -Evidence (Get-WinForgeText 'Acesso remoto ligado.') `
                    -Recommendation (Get-WinForgeText 'Confira quem pode entrar remotamente e se as senhas dessas contas são fortes.')
            }
        }
    }

    # --- Auditoria pro (lote 15): certificados e BitLocker em todo escopo; o resto só na completa ---
    $certificates = Get-WinForgeAuditDataValue -Data $Data -Name "Certificates"
    if ($null -eq $certificates) {
        $findings += New-WinForgeAuditUnreadFinding -Id "certificados.vencimento" -Area (Get-WinForgeText 'Certificados') -Title (Get-WinForgeText 'Certificados digitais e vencimento')
    }
    elseif (@($certificates).Count -eq 0) {
        $findings += New-WinForgeAuditFinding -Id "certificados.vencimento" -Area (Get-WinForgeText 'Certificados') -Title (Get-WinForgeText 'Certificados digitais e vencimento') -Risk "Ok" `
            -Evidence (Get-WinForgeText 'Nenhum certificado pessoal instalado para o usuário ou a máquina.')
    }
    else {
        $expired = @($certificates | Where-Object { [int](Get-WinForgeAuditDataValue -Data $_ -Name "DaysRemaining") -lt 0 }).Count
        $soon = @($certificates | Where-Object { $d = [int](Get-WinForgeAuditDataValue -Data $_ -Name "DaysRemaining"); $d -ge 0 -and $d -le 30 }).Count
        $planning = @($certificates | Where-Object { $d = [int](Get-WinForgeAuditDataValue -Data $_ -Name "DaysRemaining"); $d -gt 30 -and $d -le 90 }).Count
        $risk = "Ok"; $recommendation = ""
        if ($expired -gt 0) { $risk = "Critico"; $recommendation = (Get-WinForgeText 'Renove o certificado vencido já: assinatura, acesso a sistemas e nota fiscal param com ele.') }
        elseif ($soon -gt 0) { $risk = "Alto"; $recommendation = (Get-WinForgeText 'Renove nesta semana o certificado que vence em até 30 dias, antes que ele pare o trabalho.') }
        elseif ($planning -gt 0) { $risk = "Medio"; $recommendation = (Get-WinForgeText 'Planeje a renovação do certificado que vence em até 90 dias.') }
        $findings += New-WinForgeAuditFinding -Id "certificados.vencimento" -Area (Get-WinForgeText 'Certificados') -Title (Get-WinForgeText 'Certificados digitais e vencimento') -Risk $risk `
            -Evidence (Get-WinForgeText '{0}: {1}, {2} vencendo em até 30 dias, {3} em até 90 dias.' "$(Format-WinForgeCount -Count @($certificates).Count -One (Get-WinForgeText 'certificado') -Many (Get-WinForgeText 'certificados'))" "$(Format-WinForgeCount -Count $expired -One (Get-WinForgeText 'vencido') -Many (Get-WinForgeText 'vencidos'))" "$soon" "$planning") -Recommendation $recommendation
    }

    $bitLocker = Get-WinForgeAuditDataValue -Data $Data -Name "BitLocker"
    if ($null -eq $bitLocker) {
        $findings += New-WinForgeAuditUnreadFinding -Id "protecao.bitlocker" -Area (Get-WinForgeText 'Proteção') -Title (Get-WinForgeText 'Criptografia do disco (BitLocker)')
    }
    else {
        $protectionOn = Get-WinForgeAuditDataValue -Data $bitLocker -Name "ProtectionOn"
        $hasRecovery = Get-WinForgeAuditDataValue -Data $bitLocker -Name "HasRecoveryProtector"
        $hasTpm = Get-WinForgeAuditDataValue -Data $bitLocker -Name "HasTpmProtector"
        if ($null -ne $protectionOn -and -not [bool]$protectionOn) {
            $findings += New-WinForgeAuditFinding -Id "protecao.bitlocker" -Area (Get-WinForgeText 'Proteção') -Title (Get-WinForgeText 'Criptografia do disco (BitLocker)') -Risk $(if ($isServer) { "Medio" } else { "Alto" }) `
                -Evidence (Get-WinForgeText 'O disco do sistema não está com a criptografia BitLocker ligada.') `
                -Recommendation (Get-WinForgeText 'Ligue o BitLocker no disco do sistema: notebook roubado ou disco retirado expõe todos os arquivos.')
        }
        elseif ($null -ne $hasRecovery -and -not [bool]$hasRecovery) {
            $findings += New-WinForgeAuditFinding -Id "protecao.bitlocker" -Area (Get-WinForgeText 'Proteção') -Title (Get-WinForgeText 'Criptografia do disco (BitLocker)') -Risk "Alto" `
                -Evidence (Get-WinForgeText 'BitLocker ligado, mas sem senha de recuperação guardada como protetor.') `
                -Recommendation (Get-WinForgeText 'Crie e guarde a senha de recuperação do BitLocker fora do PC: sem ela, uma troca de placa pode trancar o disco para sempre.')
        }
        else {
            $findings += New-WinForgeAuditFinding -Id "protecao.bitlocker" -Area (Get-WinForgeText 'Proteção') -Title (Get-WinForgeText 'Criptografia do disco (BitLocker)') -Risk "Ok" `
                -Evidence (Get-WinForgeText 'BitLocker ligado no disco do sistema, com senha de recuperação{0}.' "$(if ($null -ne $hasTpm -and [bool]$hasTpm) { (Get-WinForgeText ' e TPM') } else { '' })")
        }
    }

    if ($complete) {
        $exclusions = Get-WinForgeAuditDataValue -Data $Data -Name "DefenderExclusions"
        if ($null -eq $exclusions) {
            $findings += New-WinForgeAuditUnreadFinding -Id "protecao.exclusoes" -Area (Get-WinForgeText 'Proteção') -Title (Get-WinForgeText 'Exclusões do antivírus (Defender)')
        }
        else {
            $paths = @(Get-WinForgeAuditDataValue -Data $exclusions -Name "Paths")
            $processes = @(Get-WinForgeAuditDataValue -Data $exclusions -Name "Processes")
            $extensions = @(Get-WinForgeAuditDataValue -Data $exclusions -Name "Extensions")
            $total = $paths.Count + $processes.Count + $extensions.Count
            $broad = @($paths | Where-Object { Test-WinForgeBroadExclusion -Value ([string]$_) -Kind Path }).Count +
                     @($processes | Where-Object { Test-WinForgeBroadExclusion -Value ([string]$_) -Kind Process }).Count +
                     @($extensions | Where-Object { Test-WinForgeBroadExclusion -Value ([string]$_) -Kind Extension }).Count
            if ($total -eq 0) {
                $findings += New-WinForgeAuditFinding -Id "protecao.exclusoes" -Area (Get-WinForgeText 'Proteção') -Title (Get-WinForgeText 'Exclusões do antivírus (Defender)') -Risk "Ok" `
                    -Evidence (Get-WinForgeText 'Nenhuma exclusão no Defender: ele enxerga o disco inteiro.')
            }
            elseif ($broad -gt 0) {
                $findings += New-WinForgeAuditFinding -Id "protecao.exclusoes" -Area (Get-WinForgeText 'Proteção') -Title (Get-WinForgeText 'Exclusões do antivírus (Defender)') -Risk "Alto" `
                    -Evidence (Get-WinForgeText '{0} no Defender ({1}, {2}, {3}), {4}.' "$(Format-WinForgeCount -Count $total -One (Get-WinForgeText 'exclusão') -Many (Get-WinForgeText 'exclusões'))" "$(Format-WinForgeCount -Count $paths.Count -One (Get-WinForgeText 'pasta') -Many (Get-WinForgeText 'pastas'))" "$(Format-WinForgeCount -Count $processes.Count -One (Get-WinForgeText 'processo') -Many (Get-WinForgeText 'processos'))" "$(Format-WinForgeCount -Count $extensions.Count -One (Get-WinForgeText 'extensão') -Many (Get-WinForgeText 'extensões'))" "$(Format-WinForgeCount -Count $broad -One (Get-WinForgeText 'ampla demais') -Many (Get-WinForgeText 'amplas demais'))") `
                    -Recommendation (Get-WinForgeText 'Estreite a exclusão ampla para a pasta ou o programa exato: disco ou pasta do sistema fora do antivírus é esconderijo pronto.')
            }
            else {
                $findings += New-WinForgeAuditFinding -Id "protecao.exclusoes" -Area (Get-WinForgeText 'Proteção') -Title (Get-WinForgeText 'Exclusões do antivírus (Defender)') -Risk "Medio" `
                    -Evidence (Get-WinForgeText '{0} no Defender ({1}, {2}, {3}).' "$(Format-WinForgeCount -Count $total -One (Get-WinForgeText 'exclusão') -Many (Get-WinForgeText 'exclusões'))" "$(Format-WinForgeCount -Count $paths.Count -One (Get-WinForgeText 'pasta') -Many (Get-WinForgeText 'pastas'))" "$(Format-WinForgeCount -Count $processes.Count -One (Get-WinForgeText 'processo') -Many (Get-WinForgeText 'processos'))" "$(Format-WinForgeCount -Count $extensions.Count -One (Get-WinForgeText 'extensão') -Many (Get-WinForgeText 'extensões'))") `
                    -Recommendation (Get-WinForgeText 'Confira se cada exclusão ainda é necessária e quem a criou: exclusão esquecida vira porta permanente.')
            }
        }

        $listening = Get-WinForgeAuditDataValue -Data $Data -Name "ListeningPorts"
        if ($null -eq $listening) {
            $findings += New-WinForgeAuditUnreadFinding -Id "rede.portas" -Area (Get-WinForgeText 'Rede') -Title (Get-WinForgeText 'Portas abertas escutando')
        }
        else {
            $risky = @($listening | Where-Object { (Get-WinForgeRiskyPortLabel -Port ([int](Get-WinForgeAuditDataValue -Data $_ -Name "Port"))) -ne "" })
            $riskyText = (@($risky | ForEach-Object {
                $port = [int](Get-WinForgeAuditDataValue -Data $_ -Name "Port")
                $process = [string](Get-WinForgeAuditDataValue -Data $_ -Name "Process")
                if ([string]::IsNullOrWhiteSpace($process)) { "$port ($(Get-WinForgeRiskyPortLabel -Port $port))" }
                else { "$port ($(Get-WinForgeRiskyPortLabel -Port $port), $process)" }
            } | Select-Object -Unique) -join ", ")
            if ($risky.Count -gt 0) {
                $findings += New-WinForgeAuditFinding -Id "rede.portas" -Area (Get-WinForgeText 'Rede') -Title (Get-WinForgeText 'Portas abertas escutando') -Risk "Medio" `
                    -Evidence (Get-WinForgeText '{0} escutando; de risco: {1}.' "$(Format-WinForgeCount -Count @($listening).Count -One (Get-WinForgeText 'porta') -Many (Get-WinForgeText 'portas'))" "$riskyText") `
                    -Recommendation (Get-WinForgeText 'Confira se cada serviço de risco precisa estar aberto e quem pode alcançá-lo no firewall.')
            }
            else {
                $findings += New-WinForgeAuditFinding -Id "rede.portas" -Area (Get-WinForgeText 'Rede') -Title (Get-WinForgeText 'Portas abertas escutando') -Risk "Ok" `
                    -Evidence (Get-WinForgeText '{0} escutando, nenhuma das de risco conhecidas.' "$(Format-WinForgeCount -Count @($listening).Count -One (Get-WinForgeText 'porta') -Many (Get-WinForgeText 'portas'))")
            }
        }

        $inbound = Get-WinForgeAuditDataValue -Data $Data -Name "FirewallInboundAllow"
        if ($null -eq $inbound) {
            $findings += New-WinForgeAuditUnreadFinding -Id "rede.firewall-entrada" -Area (Get-WinForgeText 'Rede') -Title (Get-WinForgeText 'Regras de entrada do firewall')
        }
        else {
            $thirdParty = [int](Get-WinForgeAuditDataValue -Data $inbound -Name "ThirdParty")
            $anyAny = Get-WinForgeAuditDataValue -Data $inbound -Name "AnyAny"
            if ($null -ne $anyAny -and [int]$anyAny -gt 0) {
                $findings += New-WinForgeAuditFinding -Id "rede.firewall-entrada" -Area (Get-WinForgeText 'Rede') -Title (Get-WinForgeText 'Regras de entrada do firewall') -Risk "Alto" `
                    -Evidence (Get-WinForgeText '{0} de terceiros, {1} para qualquer origem e porta.' "$(Format-WinForgeCount -Count $thirdParty -One (Get-WinForgeText 'regra de entrada liberada') -Many (Get-WinForgeText 'regras de entrada liberadas'))" "$(Format-WinForgeCount -Count ([int]$anyAny) -One (Get-WinForgeText 'aberta') -Many (Get-WinForgeText 'abertas'))") `
                    -Recommendation (Get-WinForgeText 'Feche a regra aberta para qualquer origem e porta ou restrinja à rede e à porta do programa.')
            }
            elseif ($thirdParty -gt 0) {
                $findings += New-WinForgeAuditFinding -Id "rede.firewall-entrada" -Area (Get-WinForgeText 'Rede') -Title (Get-WinForgeText 'Regras de entrada do firewall') -Risk "Baixo" `
                    -Evidence (Get-WinForgeText '{0} de terceiros, nenhuma aberta para qualquer origem e porta.' "$(Format-WinForgeCount -Count $thirdParty -One (Get-WinForgeText 'regra de entrada liberada') -Many (Get-WinForgeText 'regras de entrada liberadas'))") `
                    -Recommendation (Get-WinForgeText 'Revise de tempos em tempos as regras de entrada de programas que já saíram da máquina.')
            }
            else {
                $findings += New-WinForgeAuditFinding -Id "rede.firewall-entrada" -Area (Get-WinForgeText 'Rede') -Title (Get-WinForgeText 'Regras de entrada do firewall') -Risk "Ok" `
                    -Evidence (Get-WinForgeText 'Nenhuma regra de entrada liberada de terceiros.')
            }
        }

        $join = Get-WinForgeAuditDataValue -Data $Data -Name "IdentityJoin"
        if ($null -eq $join -or ($null -eq (Get-WinForgeAuditDataValue -Data $join -Name "AzureAdJoined") -and $null -eq (Get-WinForgeAuditDataValue -Data $join -Name "DomainJoined"))) {
            $findings += New-WinForgeAuditUnreadFinding -Id "identidade.vinculo" -Area (Get-WinForgeText 'Identidade') -Title (Get-WinForgeText 'Vínculo com Entra ID ou domínio')
        }
        else {
            $entra = [bool](Get-WinForgeAuditDataValue -Data $join -Name "AzureAdJoined")
            $domain = [bool](Get-WinForgeAuditDataValue -Data $join -Name "DomainJoined")
            $workplace = [bool](Get-WinForgeAuditDataValue -Data $join -Name "WorkplaceJoined")
            $parts = @()
            if ($entra) { $parts += (Get-WinForgeText 'Entra ID') }
            if ($domain) { $parts += (Get-WinForgeText 'domínio') }
            if ($workplace) { $parts += (Get-WinForgeText 'conta de trabalho/escola') }
            if ($parts.Count -gt 0) {
                $findings += New-WinForgeAuditFinding -Id "identidade.vinculo" -Area (Get-WinForgeText 'Identidade') -Title (Get-WinForgeText 'Vínculo com Entra ID ou domínio') -Risk "Ok" `
                    -Evidence (Get-WinForgeText 'Máquina vinculada a: {0}.' ($parts -join ", "))
            }
            else {
                $findings += New-WinForgeAuditFinding -Id "identidade.vinculo" -Area (Get-WinForgeText 'Identidade') -Title (Get-WinForgeText 'Vínculo com Entra ID ou domínio') -Risk $(if ($isServer) { "Medio" } else { "Baixo" }) `
                    -Evidence (Get-WinForgeText 'Máquina sem vínculo com Entra ID, domínio ou conta de trabalho/escola.') `
                    -Recommendation (Get-WinForgeText 'Se a máquina é da empresa, vincule ao Entra ID ou ao domínio para política, inventário e recuperação de chave funcionarem.')
            }
        }
    }


    # --- Office ---------------------------------------------------------------
    $officeVersion = Get-WinForgeAuditDataValue -Data $Data -Name "OfficeVersion"
    if ($null -eq $officeVersion) {
        $findings += New-WinForgeAuditFinding -Id "office.instalado" -Area (Get-WinForgeText 'Office') -Title (Get-WinForgeText 'Microsoft Office') -Risk "Baixo" `
            -Evidence (Get-WinForgeText 'Não foi possível ler a instalação do Office (pode não estar instalado).')
    }
    elseif ([string]::IsNullOrWhiteSpace([string]$officeVersion)) {
        $findings += New-WinForgeAuditFinding -Id "office.instalado" -Area (Get-WinForgeText 'Office') -Title (Get-WinForgeText 'Microsoft Office') -Risk "Ok" `
            -Evidence (Get-WinForgeText 'Office não instalado nesta máquina.')
    }
    else {
        $channel = [string](Get-WinForgeAuditDataValue -Data $Data -Name "OfficeChannel")
        $evidence = $(if ([string]::IsNullOrWhiteSpace($channel)) {
            (Get-WinForgeText 'Versão {0}.' "$officeVersion")
        } else {
            (Get-WinForgeText 'Versão {0}, canal {1}.' "$officeVersion" "$channel")
        })
        $findings += New-WinForgeAuditFinding -Id "office.instalado" -Area (Get-WinForgeText 'Office') -Title (Get-WinForgeText 'Microsoft Office') -Risk "Ok" -Evidence $evidence

        $officeLicensed = Get-WinForgeAuditDataValue -Data $Data -Name "OfficeLicensed"
        if ($null -ne $officeLicensed) {
            if ([bool]$officeLicensed) {
                $findings += New-WinForgeAuditFinding -Id "office.ativacao" -Area (Get-WinForgeText 'Office') -Title (Get-WinForgeText 'Ativação do Office') -Risk "Ok" `
                    -Evidence (Get-WinForgeText 'Office ativado.')
            }
            else {
                $findings += New-WinForgeAuditFinding -Id "office.ativacao" -Area (Get-WinForgeText 'Office') -Title (Get-WinForgeText 'Ativação do Office') -Risk "Medio" `
                    -Evidence (Get-WinForgeText 'Não foi possível confirmar a ativação do Office (a assinatura do Microsoft 365 nem sempre aparece nesta leitura).') `
                    -Recommendation (Get-WinForgeText 'Confira em Arquivo, Conta, num aplicativo do Office: sem ativação ele entra em modo reduzido.')
            }
        }

        $officeUpdates = Get-WinForgeAuditDataValue -Data $Data -Name "OfficeUpdatesEnabled"
        if ($null -ne $officeUpdates -and -not [bool]$officeUpdates) {
            $findings += New-WinForgeAuditFinding -Id "office.atualizacoes" -Area (Get-WinForgeText 'Office') -Title (Get-WinForgeText 'Atualizações do Office') -Risk "Medio" `
                -Evidence (Get-WinForgeText 'As atualizações automáticas do Office estão desligadas.') `
                -Recommendation (Get-WinForgeText 'Religue as atualizações do Office: documento malicioso explora falha já corrigida.')
        }
    }

    # Do mais grave ao OK; dentro da faixa, a ordem das áreas acima.
    $order = Get-WinForgeAuditRiskOrder
    return @($findings | Sort-Object { $order.IndexOf($_.Risk) })
}


function Get-WinForgeAuditScopeForProfile {
    # Casa: resumida. Técnico e Servidor: completa (o Servidor, somente leitura como tudo nele).
    param ([AllowEmptyString()][string]$Profile = "")

    if ([string]::IsNullOrWhiteSpace($Profile)) { $Profile = Get-WinForgeProfile }
    if ($Profile -eq "Casa") { return "Resumida" }
    return "Completa"
}


function Write-WinForgeAuditLog {
    # O registro da auditoria no perfil Técnico (logs\auditoria.log): só perfil, escopo e contagens por faixa —
    # nenhum dado da máquina. Falha em silêncio, como os outros registros.
    param (
        [Parameter(Mandatory)][string]$Scope,
        [AllowEmptyCollection()][object[]]$Findings = @()
    )

    try {
        $directory = Join-Path (Get-WinForgeDataPath) "logs"
        if (-not (Test-Path -LiteralPath $directory)) { [void](New-Item -Path $directory -ItemType Directory -Force) }
        $summary = Get-WinForgeAuditSummary -Findings $Findings
        $line = "$((Get-Date).ToString('yyyy-MM-dd HH:mm:ss', [System.Globalization.CultureInfo]::InvariantCulture)) AUDITORIA perfil=$(Get-WinForgeProfile) escopo=$Scope critico=$($summary.Counts['Critico']) alto=$($summary.Counts['Alto']) medio=$($summary.Counts['Medio']) baixo=$($summary.Counts['Baixo']) ok=$($summary.Counts['Ok'])"
        Add-Content -LiteralPath (Join-Path $directory "auditoria.log") -Value $line -Encoding UTF8
    }
    catch {
        Write-Verbose "Auditoria: log não gravado: $($_.Exception.Message)"
    }
}


function ConvertTo-WinForgeAuditReportItems {
    # Os achados como linhas do relatório (Label/Value/Level), já ordenados por faixa, com o resumo primeiro.
    # O mascaramento do lote 9 roda depois, sobre a seção inteira, como nas outras.
    param ([AllowEmptyCollection()][object[]]$Findings = @())

    $items = @()
    $items += @{ Label = (Get-WinForgeText 'Resumo por faixa de risco'); Value = (Format-WinForgeAuditSummary -Findings $Findings) }

    foreach ($finding in @($Findings)) {
        $level = switch ($finding.Risk) { "Critico" { "Bad" } "Alto" { "Bad" } "Medio" { "Warn" } "Ok" { "Ok" } default { "" } }
        $value = (Get-WinForgeText '{0} — {1}: {2}' "$($finding.Area)" "$($finding.Title)" "$($finding.Evidence)")
        if (-not [string]::IsNullOrWhiteSpace([string]$finding.Recommendation)) {
            $value += " " + (Get-WinForgeText 'Recomendação: {0}' "$($finding.Recommendation)")
        }
        $item = @{ Label = (Get-WinForgeAuditRiskLabel -Risk $finding.Risk); Value = $value }
        if ($level) { $item.Level = $level }
        $items += $item
    }

    return $items
}


function Get-WinForgeAuditReportItems {
    # A seção de auditoria do relatório, com cache por processo: gerar HTML e texto não coleta duas vezes.
    param ([switch]$Refresh)

    if (-not $Refresh -and $null -ne $script:WinForgeAuditCache) {
        return (ConvertTo-WinForgeAuditReportItems -Findings $script:WinForgeAuditCache)
    }

    $findings = @(Invoke-WinForgeAudit -Quiet)
    $script:WinForgeAuditCache = $findings
    return (ConvertTo-WinForgeAuditReportItems -Findings $findings)
}


function Get-WinForgeAuditData {
    <#
    A coleta, somente leitura, bloco a bloco: o que falhar fica ausente e a avaliação diz "não foi possível
    ler". Fora do Windows devolve vazio. Nenhum comando daqui altera a máquina: consultas CIM/registro,
    Get-Service, Get-WinEvent e as leituras do Defender/firewall/compartilhamentos.
    #>
    $data = @{}
    if ([string]$env:OS -ne "Windows_NT") { return $data }

    try {
        $os = Get-CimInstance -ClassName Win32_OperatingSystem -ErrorAction Stop | Select-Object -First 1
        $data.OsCaption = [string]$os.Caption
        $data.OsBuild = [string]$os.BuildNumber
        $data.IsServer = ([int]$os.ProductType -ne 1)
        if ($null -ne $os.LastBootUpTime) { $data.UptimeDays = [int]((Get-Date) - $os.LastBootUpTime).TotalDays }
    }
    catch { Write-Verbose "Auditoria, sistema: $($_.Exception.Message)" }

    try {
        if (Get-Command Test-WinForgePendingReboot -ErrorAction SilentlyContinue) {
            $data.PendingReboot = [bool](Test-WinForgePendingReboot)
        }
    }
    catch { Write-Verbose "Auditoria, reinício pendente: $($_.Exception.Message)" }

    try {
        $data.Disks = @(Get-CimInstance -ClassName Win32_LogicalDisk -Filter "DriveType=3" -ErrorAction Stop |
            Where-Object { $_.Size -gt 0 } |
            ForEach-Object { @{ Letter = [string]$_.DeviceID; FreePercent = [Math]::Round(100.0 * $_.FreeSpace / $_.Size, 1) } })
    }
    catch { Write-Verbose "Auditoria, discos: $($_.Exception.Message)" }

    try {
        $health = @()
        foreach ($disk in @(Get-CimInstance -Namespace "root\Microsoft\Windows\Storage" -ClassName MSFT_PhysicalDisk -ErrorAction Stop)) {
            $health += @{ Failing = ([int]$disk.HealthStatus -ne 0) }
        }
        try {
            foreach ($smart in @(Get-CimInstance -Namespace "root\wmi" -ClassName MSStorageDriver_FailurePredictStatus -ErrorAction Stop)) {
                if ([bool]$smart.PredictFailure) { $health += @{ Failing = $true } }
            }
        }
        catch { Write-Verbose "Auditoria, SMART: $($_.Exception.Message)" }
        if ($health.Count -gt 0) { $data.DiskHealth = $health }
    }
    catch { Write-Verbose "Auditoria, saúde dos discos: $($_.Exception.Message)" }

    try {
        $critical = @("WinDefend", "wuauserv", "BITS", "EventLog", "Schedule", "PlugPlay", "Dhcp", "Dnscache", "LanmanServer", "LanmanWorkstation")
        $stopped = @()
        foreach ($name in $critical) {
            $service = Get-Service -Name $name -ErrorAction SilentlyContinue
            if ($null -ne $service -and $service.StartType -eq "Automatic" -and $service.Status -ne "Running") {
                $stopped += $name
            }
        }
        $data.CriticalServicesStopped = $stopped
    }
    catch { Write-Verbose "Auditoria, serviços: $($_.Exception.Message)" }

    try {
        $since = (Get-Date).AddDays(-7)
        $events = @(Get-WinEvent -FilterHashtable @{ LogName = @("System", "Application"); Level = @(1, 2); StartTime = $since } -MaxEvents 501 -ErrorAction Stop)
        $data.EventErrors7Days = $events.Count
    }
    catch {
        # Sem evento nenhum o Get-WinEvent lança "nenhum evento encontrado": isso é zero, não falha de leitura.
        if ($_.Exception.Message -match "No events were found|Nenhum evento") { $data.EventErrors7Days = 0 }
        else { Write-Verbose "Auditoria, eventos: $($_.Exception.Message)" }
    }

    try {
        if (Get-Command Get-WinForgeBootData -ErrorAction SilentlyContinue) {
            $bootData = Get-WinForgeBootData
            if ($null -ne $bootData) {
                $bootAssessment = Get-WinForgeBootAssessment -Boots $bootData.Boots -DiskType $bootData.DiskType
                if ($null -ne $bootAssessment.AverageSeconds) { $data.BootAverageSeconds = $bootAssessment.AverageSeconds }
            }
        }
    }
    catch { Write-Verbose "Auditoria, inicialização: $($_.Exception.Message)" }

    try {
        if (Get-Command Get-WinForgeAutorunsData -ErrorAction SilentlyContinue) {
            $autoruns = Get-WinForgeAutorunsData
            $data.AutorunHighRiskCount = @($autoruns.Entries | Where-Object { $_.Risk -eq "Alto" }).Count
            $data.AutorunMissingCount = @($autoruns.Entries | Where-Object { $_.Exists -eq $false }).Count
        }
    }
    catch { Write-Verbose "Auditoria, autoruns: $($_.Exception.Message)" }

    try {
        if (Get-Command Get-MpComputerStatus -ErrorAction SilentlyContinue) {
            $mp = Get-MpComputerStatus -ErrorAction Stop
            $data.AntivirusEnabled = [bool]$mp.AntivirusEnabled
            $data.RealTimeProtectionEnabled = [bool]$mp.RealTimeProtectionEnabled
            if ($null -ne $mp.AntivirusSignatureAge) { $data.SignatureAgeDays = [int]$mp.AntivirusSignatureAge }
        }
    }
    catch { Write-Verbose "Auditoria, Defender: $($_.Exception.Message)" }

    try {
        if (Get-Command Get-MpThreat -ErrorAction SilentlyContinue) {
            $data.ActiveThreats = @(Get-MpThreat -ErrorAction Stop | Where-Object { [bool]$_.IsActive }).Count
        }
    }
    catch { Write-Verbose "Auditoria, ameaças: $($_.Exception.Message)" }

    try {
        if (Get-Command Get-NetFirewallProfile -ErrorAction SilentlyContinue) {
            $data.FirewallProfilesOff = @(Get-NetFirewallProfile -ErrorAction Stop |
                Where-Object { -not [bool]$_.Enabled } | ForEach-Object { [string]$_.Name })
        }
    }
    catch { Write-Verbose "Auditoria, firewall: $($_.Exception.Message)" }

    try {
        $wuService = Get-Service -Name "wuauserv" -ErrorAction SilentlyContinue
        $noAutoUpdate = $null
        try {
            $noAutoUpdate = (Get-ItemProperty -LiteralPath "HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate\AU" -Name "NoAutoUpdate" -ErrorAction Stop).NoAutoUpdate
        }
        catch { $noAutoUpdate = $null }
        $data.WindowsUpdateDisabled = [bool](($null -ne $wuService -and $wuService.StartType -eq "Disabled") -or [int]$noAutoUpdate -eq 1)
    }
    catch { Write-Verbose "Auditoria, Windows Update: $($_.Exception.Message)" }

    try {
        $installed = @(Get-CimInstance -ClassName Win32_QuickFixEngineering -ErrorAction Stop |
            Where-Object { $null -ne $_.InstalledOn } | Sort-Object InstalledOn -Descending | Select-Object -First 1)
        if ($installed.Count -gt 0) { $data.LastUpdateAgeDays = [int]((Get-Date) - $installed[0].InstalledOn).TotalDays }
    }
    catch { Write-Verbose "Auditoria, última atualização: $($_.Exception.Message)" }

    try {
        if (Get-Command Get-LocalGroupMember -ErrorAction SilentlyContinue) {
            $data.LocalAdminCount = @(Get-LocalGroupMember -Group "Administrators" -ErrorAction Stop).Count
        }
        if (Get-Command Get-LocalUser -ErrorAction SilentlyContinue) {
            foreach ($user in @(Get-LocalUser -ErrorAction Stop)) {
                if ([string]$user.SID -like "*-501") { $data.GuestEnabled = [bool]$user.Enabled }
                if ([string]$user.SID -like "*-500") { $data.BuiltinAdminEnabled = [bool]$user.Enabled }
            }
        }
    }
    catch { Write-Verbose "Auditoria, contas: $($_.Exception.Message)" }

    try {
        if (Get-Command Get-SmbShare -ErrorAction SilentlyContinue) {
            $shares = @(Get-SmbShare -ErrorAction Stop | Where-Object { [string]$_.Name -notmatch '\$$' })
            $data.ShareCount = $shares.Count
            $everyoneFull = $false
            if (Get-Command Get-SmbShareAccess -ErrorAction SilentlyContinue) {
                foreach ($share in $shares) {
                    $access = @(Get-SmbShareAccess -Name $share.Name -ErrorAction SilentlyContinue |
                        Where-Object { [string]$_.AccountName -match '(?i)(everyone|todos)$' -and [string]$_.AccessRight -eq "Full" -and [string]$_.AccessControlType -eq "Allow" })
                    if ($access.Count -gt 0) { $everyoneFull = $true; break }
                }
            }
            $data.ShareEveryoneFull = $everyoneFull
        }
    }
    catch { Write-Verbose "Auditoria, compartilhamentos: $($_.Exception.Message)" }

    try {
        if (Get-Command Get-SmbServerConfiguration -ErrorAction SilentlyContinue) {
            $data.Smb1Enabled = [bool](Get-SmbServerConfiguration -ErrorAction Stop).EnableSMB1Protocol
        }
    }
    catch { Write-Verbose "Auditoria, SMB1: $($_.Exception.Message)" }

    try {
        if (Get-Command Get-WindowsOptionalFeature -ErrorAction SilentlyContinue) {
            $psv2 = Get-WindowsOptionalFeature -Online -FeatureName "MicrosoftWindowsPowerShellV2Root" -ErrorAction SilentlyContinue
            if ($null -ne $psv2) { $data.PowerShellV2Enabled = ([string]$psv2.State -eq "Enabled") }
            $telnetClient = Get-WindowsOptionalFeature -Online -FeatureName "TelnetClient" -ErrorAction SilentlyContinue
            $telnetServer = Get-WindowsOptionalFeature -Online -FeatureName "TelnetServer" -ErrorAction SilentlyContinue
            if ($null -ne $telnetClient -or $null -ne $telnetServer) {
                $data.TelnetEnabled = [bool](($null -ne $telnetClient -and [string]$telnetClient.State -eq "Enabled") -or
                    ($null -ne $telnetServer -and [string]$telnetServer.State -eq "Enabled"))
            }
        }
    }
    catch { Write-Verbose "Auditoria, itens antigos: $($_.Exception.Message)" }

    try {
        $deny = (Get-ItemProperty -LiteralPath "HKLM:\SYSTEM\CurrentControlSet\Control\Terminal Server" -Name "fDenyTSConnections" -ErrorAction Stop).fDenyTSConnections
        $data.RdpEnabled = ([int]$deny -eq 0)
        try {
            $nla = (Get-ItemProperty -LiteralPath "HKLM:\SYSTEM\CurrentControlSet\Control\Terminal Server\WinStations\RDP-Tcp" -Name "UserAuthentication" -ErrorAction Stop).UserAuthentication
            $data.RdpNlaEnabled = ([int]$nla -eq 1)
        }
        catch { Write-Verbose "Auditoria, NLA: $($_.Exception.Message)" }
    }
    catch { Write-Verbose "Auditoria, acesso remoto: $($_.Exception.Message)" }

    try {
        $clickToRun = "HKLM:\SOFTWARE\Microsoft\Office\ClickToRun\Configuration"
        if (Test-Path -LiteralPath $clickToRun) {
            $configuration = Get-ItemProperty -LiteralPath $clickToRun -ErrorAction Stop
            $data.OfficeVersion = [string]$configuration.VersionToReport
            $channelRaw = @([string]$configuration.AudienceId, [string]$configuration.UpdateChannel, [string]$configuration.CDNBaseUrl) |
                Where-Object { $_ } | Select-Object -First 1
            $data.OfficeChannel = $(if (Get-Command Get-WinForgeOfficeChannelName -ErrorAction SilentlyContinue) {
                Get-WinForgeOfficeChannelName -AudienceId ([string]$channelRaw)
            } else { [string]$channelRaw })
            try {
                $updates = (Get-ItemProperty -LiteralPath "HKLM:\SOFTWARE\Microsoft\Office\ClickToRun\Updates" -Name "UpdatesEnabled" -ErrorAction Stop).UpdatesEnabled
                $data.OfficeUpdatesEnabled = ([string]$updates -eq "True")
            }
            catch { Write-Verbose "Auditoria, atualizações do Office: $($_.Exception.Message)" }
        }
        else {
            # Sem Click-to-Run, procura o Office clássico (MSI) pelas versões registradas; nada achado = não instalado.
            $officeVersion = ""
            foreach ($version in @("16.0", "15.0", "14.0")) {
                if (Test-Path -LiteralPath "HKLM:\SOFTWARE\Microsoft\Office\$version\Common\InstallRoot") { $officeVersion = $version; break }
            }
            $data.OfficeVersion = $officeVersion
        }

        if (-not [string]::IsNullOrWhiteSpace([string]$data.OfficeVersion)) {
            # Só o estado da licença; nenhuma chave é lida nem selecionada.
            $products = @(Get-CimInstance -ClassName SoftwareLicensingProduct -Filter "Name LIKE 'Office%'" -ErrorAction Stop |
                Where-Object { $null -ne $_.LicenseStatus })
            $sppStatuses = @($products | ForEach-Object { [int]$_.LicenseStatus })

            # Assinatura Microsoft 365: só presença de arquivo/registro, sem abrir nem ler chave (lote 23).
            $subscriptionCount = 0
            $licenseFolder = Join-Path ([Environment]::GetFolderPath('LocalApplicationData')) 'Microsoft\Office\Licenses'
            if (Test-Path -LiteralPath $licenseFolder) {
                $subscriptionCount = @(Get-ChildItem -LiteralPath $licenseFolder -Recurse -File -ErrorAction SilentlyContinue).Count
            }
            $licensingRegistry = (Test-Path -LiteralPath 'HKCU:\Software\Microsoft\Office\16.0\Common\Licensing\Next')

            if (Get-Command Get-WinForgeOfficeLicenseState -ErrorAction SilentlyContinue) {
                $licenseState = Get-WinForgeOfficeLicenseState -SppStatuses $sppStatuses -SubscriptionLicenseCount $subscriptionCount -LicensingRegistryPresent $licensingRegistry
                if ($null -ne $licenseState.Licensed) { $data.OfficeLicensed = [bool]$licenseState.Licensed }
            }
            elseif ($sppStatuses.Count -gt 0) {
                $data.OfficeLicensed = [bool](@($sppStatuses | Where-Object { $_ -eq 1 }).Count -gt 0)
            }
        }
    }
    catch { Write-Verbose "Auditoria, Office: $($_.Exception.Message)" }

    # --- Auditoria pro (lote 15), somente leitura ---
    try {
        $certificates = Get-WinForgeCertificateData
        if ($null -ne $certificates) { $data.Certificates = @($certificates) }
    }
    catch { Write-Verbose "Auditoria pro, certificados: $($_.Exception.Message)" }

    try {
        if (Get-Command Get-MpPreference -ErrorAction SilentlyContinue) {
            $preference = Get-MpPreference -ErrorAction Stop
            $data.DefenderExclusions = @{
                Paths      = @($preference.ExclusionPath | Where-Object { -not [string]::IsNullOrWhiteSpace([string]$_) })
                Processes  = @($preference.ExclusionProcess | Where-Object { -not [string]::IsNullOrWhiteSpace([string]$_) })
                Extensions = @($preference.ExclusionExtension | Where-Object { -not [string]::IsNullOrWhiteSpace([string]$_) })
            }
        }
    }
    catch { Write-Verbose "Auditoria pro, exclusões do Defender: $($_.Exception.Message)" }

    try {
        $ports = @()
        $processNames = @{}
        $resolveProcess = {
            param ([int]$ProcessId)
            if ($ProcessId -le 0) { return "" }
            if (-not $processNames.ContainsKey($ProcessId)) {
                $name = ""
                try { $name = [string](Get-Process -Id $ProcessId -ErrorAction Stop).ProcessName } catch { $name = "" }
                $processNames[$ProcessId] = $name
            }
            return [string]$processNames[$ProcessId]
        }
        if (Get-Command Get-NetTCPConnection -ErrorAction SilentlyContinue) {
            foreach ($connection in @(Get-NetTCPConnection -State Listen -ErrorAction Stop)) {
                $ports += @{ Port = [int]$connection.LocalPort; Protocol = "TCP"; Process = (& $resolveProcess ([int]$connection.OwningProcess)) }
            }
        }
        if (Get-Command Get-NetUDPEndpoint -ErrorAction SilentlyContinue) {
            foreach ($endpoint in @(Get-NetUDPEndpoint -ErrorAction Stop)) {
                $ports += @{ Port = [int]$endpoint.LocalPort; Protocol = "UDP"; Process = (& $resolveProcess ([int]$endpoint.OwningProcess)) }
            }
        }
        if ($ports.Count -gt 0 -or (Get-Command Get-NetTCPConnection -ErrorAction SilentlyContinue)) {
            $data.ListeningPorts = @($ports | Sort-Object { $_.Port }, { $_.Protocol } -Unique)
        }
    }
    catch { Write-Verbose "Auditoria pro, portas: $($_.Exception.Message)" }

    try {
        if (Get-Command Get-NetFirewallRule -ErrorAction SilentlyContinue) {
            $rules = @(Get-NetFirewallRule -Enabled True -Direction Inbound -Action Allow -ErrorAction Stop |
                Where-Object { [string]$_.DisplayGroup -notmatch 'Microsoft|Windows' })
            # Lote 24: filtros de endereço/porta numa chamada só (-All) e cruzados pelo InstanceID, em vez de
            # duas chamadas por regra (200 regras = 400 chamadas, o gargalo dos 1min24 no BRGS).
            $anyAny = 0
            $addressById = @{}; $portById = @{}
            try { foreach ($f in @(Get-NetFirewallAddressFilter -All -ErrorAction Stop)) { $addressById[[string]$f.InstanceID] = $f } } catch { Write-Verbose "Auditoria pro, filtros de endereço: $($_.Exception.Message)" }
            try { foreach ($f in @(Get-NetFirewallPortFilter -All -ErrorAction Stop)) { $portById[[string]$f.InstanceID] = $f } } catch { Write-Verbose "Auditoria pro, filtros de porta: $($_.Exception.Message)" }
            foreach ($rule in $rules) {
                $address = $addressById[[string]$rule.Name]; $portFilter = $portById[[string]$rule.Name]
                if ($null -eq $address -or $null -eq $portFilter) { continue }
                if ((@($address.RemoteAddress) -contains "Any") -and [string]$portFilter.LocalPort -eq "Any") { $anyAny++ }
            }
            $data.FirewallInboundAllow = @{ ThirdParty = $rules.Count; AnyAny = $anyAny }
        }
    }
    catch { Write-Verbose "Auditoria pro, firewall de entrada: $($_.Exception.Message)" }

    try {
        $dsreg = Join-Path $env:SystemRoot "System32\dsregcmd.exe"
        if (Test-Path -LiteralPath $dsreg) {
            $output = & $dsreg /status 2>$null | Out-String
            $join = ConvertFrom-WinForgeDsregStatus -Text $output
            if ($null -ne $join.AzureAdJoined -or $null -ne $join.DomainJoined) { $data.IdentityJoin = $join }
        }
    }
    catch { Write-Verbose "Auditoria pro, vínculo de identidade: $($_.Exception.Message)" }

    try {
        # Só estado e tipos de protetor: a senha de recuperação nunca é selecionada nem mostrada.
        $volume = Get-CimInstance -Namespace "root\cimv2\Security\MicrosoftVolumeEncryption" -ClassName Win32_EncryptableVolume `
            -Filter "DriveLetter='$env:SystemDrive'" -ErrorAction Stop | Select-Object -First 1
        if ($null -ne $volume) {
            $protectorTypes = @()
            try {
                $protectors = Invoke-CimMethod -InputObject $volume -MethodName "GetKeyProtectors" -ErrorAction Stop
                foreach ($id in @($protectors.VolumeKeyProtectorID)) {
                    try {
                        $typeResult = Invoke-CimMethod -InputObject $volume -MethodName "GetKeyProtectorType" `
                            -Arguments @{ VolumeKeyProtectorID = [string]$id } -ErrorAction Stop
                        $protectorTypes += [int]$typeResult.KeyProtectorType
                    }
                    catch { Write-Verbose "Auditoria pro, tipo de protetor BitLocker: $($_.Exception.Message)" }
                }
            }
            catch { Write-Verbose "Auditoria pro, protetores BitLocker: $($_.Exception.Message)" }
            $data.BitLocker = @{
                ProtectionOn         = ([int]$volume.ProtectionStatus -eq 1)
                HasRecoveryProtector = ($protectorTypes -contains 3)
                HasTpmProtector      = (@($protectorTypes | Where-Object { $_ -in @(1, 4, 5, 6) }).Count -gt 0)
            }
        }
    }
    catch { Write-Verbose "Auditoria pro, BitLocker: $($_.Exception.Message)" }

    return $data
}


function Invoke-WinForgeAudit {
    # Coleta e avalia no escopo do perfil. -Data injeta dados fictícios (testes). Técnico registra contagens.
    param (
        [AllowNull()]$Data = $null,
        [switch]$Quiet
    )

    $scope = Get-WinForgeAuditScopeForProfile
    if ($null -eq $Data) { $Data = Get-WinForgeAuditData; $script:WinForgeAuditDataCache = $Data }
    $findings = @(Get-WinForgeAuditFindings -Data $Data -Scope $scope)

    if ((Get-WinForgeProfile) -eq "Tecnico") {
        Write-WinForgeAuditLog -Scope $scope -Findings $findings
    }

    return $findings
}


function Show-WinForgeAudit {
    # A tela da auditoria (janela e console leem a mesma saída): resumo por faixa e achados do mais grave ao OK.
    # Somente leitura nos três perfis; nada aqui corrige — a recomendação aponta o caminho.
    [void](Assert-WinForgeProfileAllows -Access "Read" -Name "Show-WinForgeAudit")

    Write-WinForgeSection -Title (Get-WinForgeText 'Auditoria por faixa de risco')
    Write-WinForgeStatus -Type Info -Message (Get-WinForgeText 'Auditoria somente leitura: nada é alterado nesta tela. A recomendação de cada achado diz o que fazer; corrigir passa pelos fluxos com plano e confirmação.')

    $findings = @(Invoke-WinForgeAudit)
    $script:WinForgeAuditCache = $findings

    Write-WinForgeKeyValue -Label (Get-WinForgeText 'Resumo por faixa de risco') -Value (Format-WinForgeAuditSummary -Findings $findings)

    foreach ($finding in $findings) {
        $level = switch ($finding.Risk) { "Critico" { "Bad" } "Alto" { "Bad" } "Medio" { "Warn" } "Ok" { "Ok" } default { "Normal" } }
        Write-WinForgeKeyValue -Label (Get-WinForgeText '{0} · {1}' (Get-WinForgeAuditRiskLabel -Risk $finding.Risk) "$($finding.Area)") `
            -Value (Get-WinForgeText '{0}: {1}' "$($finding.Title)" "$($finding.Evidence)") -Level $level
        if (-not [string]::IsNullOrWhiteSpace([string]$finding.Recommendation)) {
            Write-WinForgeStatus -Type Info -Message (Get-WinForgeText 'Recomendação: {0}' "$($finding.Recommendation)")
        }
    }

    # Sem retorno: a janela despejaria os objetos crus (Id/Area/Risk) nos detalhes tecnicos.
    # Quem precisa dos achados usa Invoke-WinForgeAudit ou o cache acima.
}


function Show-WinForgeCertificates {
    # A tela de certificados: usuário e máquina, do que vence primeiro ao mais longe. Somente leitura;
    # a chave privada nunca é exportada nem lida, e nenhuma senha é pedida.
    [void](Assert-WinForgeProfileAllows -Access "Read" -Name "Show-WinForgeCertificates")

    Write-WinForgeSection -Title (Get-WinForgeText 'Certificados digitais')
    Write-WinForgeStatus -Type Info -Message (Get-WinForgeText 'Somente leitura: assunto, emissor, vencimento e se há chave privada. A chave nunca é exportada e nenhuma senha é pedida.')

    $certificates = Get-WinForgeCertificateData
    if ($null -eq $certificates) {
        Write-WinForgeStatus -Type Warning -Message (Get-WinForgeText 'Não foi possível ler os certificados agora. Rode de novo, se puder como Administrador.')
        return
    }
    if (@($certificates).Count -eq 0) {
        Write-WinForgeStatus -Type Info -Message (Get-WinForgeText 'Nenhum certificado pessoal instalado para o usuário ou a máquina.')
        return
    }

    foreach ($cert in @($certificates)) {
        $days = [int]$cert.DaysRemaining
        $risk = Get-WinForgeCertificateRisk -DaysRemaining $days -NotYetValid ([bool]$cert.NotYetValid)
        $level = switch ($risk) { "Critico" { "Bad" } "Alto" { "Bad" } "Medio" { "Warn" } "Ok" { "Ok" } default { "Normal" } }
        $storeLabel = $(if ([string]$cert.Store -eq "Maquina") { (Get-WinForgeText 'máquina') } else { (Get-WinForgeText 'usuário') })
        $expiry = [string]$cert.NotAfter
        try { $expiry = ([datetime]::ParseExact($expiry, "yyyy-MM-dd", [System.Globalization.CultureInfo]::InvariantCulture)).ToString("dd/MM/yyyy", [System.Globalization.CultureInfo]::InvariantCulture) } catch { }
        $when = $(if ($days -lt 0) {
            (Get-WinForgeText 'vencido há {0}, em {1}' "$(Format-WinForgeCount -Count ([Math]::Abs($days)) -One (Get-WinForgeText 'dia') -Many (Get-WinForgeText 'dias'))" "$expiry")
        } else {
            (Get-WinForgeText 'vence em {0}, daqui a {1}' "$expiry" "$(Format-WinForgeCount -Count $days -One (Get-WinForgeText 'dia') -Many (Get-WinForgeText 'dias'))")
        })
        Write-WinForgeKeyValue -Label ([string]$cert.Subject) -Level $level `
            -Value (Get-WinForgeText '{0}; emissor {1}; loja do {2}; chave privada: {3}' "$when" "$([string]$cert.Issuer)" "$storeLabel" "$(if ([bool]$cert.HasPrivateKey) { (Get-WinForgeText 'sim') } else { (Get-WinForgeText 'não') })")
    }
}


function Show-WinForgeProAudit {
    # A tela da auditoria pro: os cinco blocos em detalhe (exclusões do Defender, portas, firewall de
    # entrada, vínculo de identidade e BitLocker), reaproveitando a coleta em cache da auditoria.
    [void](Assert-WinForgeProfileAllows -Access "Read" -Name "Show-WinForgeProAudit")

    Write-WinForgeSection -Title (Get-WinForgeText 'Auditoria pro')
    Write-WinForgeStatus -Type Info -Message (Get-WinForgeText 'Somente leitura: exclusões do antivírus, portas abertas, regras de entrada, vínculo com Entra ID ou domínio e criptografia do disco. Nenhuma chave ou senha é mostrada.')

    if ($null -eq $script:WinForgeAuditDataCache) {
        $script:WinForgeAuditDataCache = Get-WinForgeAuditData
        $script:WinForgeAuditCache = @(Get-WinForgeAuditFindings -Data $script:WinForgeAuditDataCache -Scope (Get-WinForgeAuditScopeForProfile))
    }
    $data = $script:WinForgeAuditDataCache
    $proIds = @("protecao.exclusoes", "rede.portas", "rede.firewall-entrada", "identidade.vinculo", "protecao.bitlocker", "certificados.vencimento")
    $findings = @(Get-WinForgeAuditFindings -Data $data -Scope "Completa" | Where-Object { $_.Id -in $proIds })

    Write-WinForgeKeyValue -Label (Get-WinForgeText 'Resumo por faixa de risco') -Value (Format-WinForgeAuditSummary -Findings $findings)
    foreach ($finding in $findings) {
        $level = switch ($finding.Risk) { "Critico" { "Bad" } "Alto" { "Bad" } "Medio" { "Warn" } "Ok" { "Ok" } default { "Normal" } }
        Write-WinForgeKeyValue -Label (Get-WinForgeText '{0} · {1}' (Get-WinForgeAuditRiskLabel -Risk $finding.Risk) "$($finding.Title)") `
            -Value ([string]$finding.Evidence) -Level $level
        if (-not [string]::IsNullOrWhiteSpace([string]$finding.Recommendation)) {
            Write-WinForgeStatus -Type Info -Message (Get-WinForgeText 'Recomendação: {0}' "$($finding.Recommendation)")
        }
    }

    $listening = Get-WinForgeAuditDataValue -Data $data -Name "ListeningPorts"
    if ($null -ne $listening) {
        $risky = @($listening | Where-Object { (Get-WinForgeRiskyPortLabel -Port ([int](Get-WinForgeAuditDataValue -Data $_ -Name "Port"))) -ne "" })
        foreach ($port in $risky) {
            $number = [int](Get-WinForgeAuditDataValue -Data $port -Name "Port")
            $process = [string](Get-WinForgeAuditDataValue -Data $port -Name "Process")
            Write-WinForgeKeyValue -Label (Get-WinForgeText 'Porta {0}/{1}' "$number" "$([string](Get-WinForgeAuditDataValue -Data $port -Name 'Protocol'))") `
                -Value (Get-WinForgeText '{0}{1}' "$(Get-WinForgeRiskyPortLabel -Port $number)" "$(if ([string]::IsNullOrWhiteSpace($process)) { '' } else { (Get-WinForgeText ', processo {0}' "$process") })")
        }
    }
}



Export-ModuleMember -Function *
