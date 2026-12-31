# SPDX-License-Identifier: GPL-3.0-only
# Copyright (C) 2026 Guilherme Henn

# Inicialização lenta (TechInfoCare 4, lote 17): somente leitura. Lê o log
# Microsoft-Windows-Diagnostics-Performance/Operational, onde o Windows anota o tempo de cada
# inicialização (evento 100) e quem atrasou (101-110). Nada aqui desativa programa, liga log ou
# altera o sistema: a tela aponta o caminho existente (Desempenho > Gerenciar inicialização).
# Coleta separada da avaliação, como na auditoria: as funções puras recebem dados e devolvem o
# veredito, e os testes rodam com dados fictícios.

function ConvertTo-WinForgeBootBaseName {
    # Nome-base de um comando/caminho de inicialização, sem nunca lançar: comando real vem com
    # aspas, argumentos, %VAR%, sem unidade e até caractere de controle, e
    # [System.IO.Path]::GetFileName lança "Caracteres inválidos no caminho" nesses casos (foi o
    # que derrubou a tela no BRGS depois de listar as inicializações). Aqui a extração é manual:
    # tira controle, desembrulha aspas, expande variável, corta no fim do executável (descarta
    # argumentos) e pega o último pedaço do caminho. Devolve "" quando não sobra nome aproveitável.
    param ([AllowNull()][AllowEmptyString()][string]$Text)

    try {
        if ([string]::IsNullOrWhiteSpace($Text)) { return "" }
        $value = (($Text -replace '[\x00-\x08\x0B\x0C\x0E-\x1F\x7F]', '') -replace '[\t\r\n]', ' ').Trim()
        if ($value.StartsWith('"')) {
            $closing = $value.IndexOf('"', 1)
            if ($closing -gt 1) { $value = $value.Substring(1, $closing - 1).Trim() }
            else { $value = $value.Trim('"').Trim() }
        }
        try { $value = [System.Environment]::ExpandEnvironmentVariables($value) } catch { Write-Verbose "Inicialização, variável no caminho: $($_.Exception.Message)" }
        $executable = [regex]::Match($value, '(?i)\.(exe|dll|sys|bat|cmd|com|lnk|msc|cpl)\b')
        if ($executable.Success) {
            $value = $value.Substring(0, $executable.Index + $executable.Length)
        }
        elseif ($value -match '[\\/]') {
            # Caminho sem extensão conhecida: o primeiro pedaço é o comando, o resto é argumento.
            $value = ($value -split '\s+')[0]
        }
        $parts = @(($value -replace '\\', '/').Split('/') | Where-Object { $_ -ne '' })
        if ($parts.Count -gt 0) { $value = [string]$parts[$parts.Count - 1] }
        $value = ($value -replace '[<>:"|?*]', '').Trim().TrimEnd('.', ' ')
        return $value
    }
    catch {
        Write-Verbose "Inicialização, nome ignorado: $($_.Exception.Message)"
        return ""
    }
}


function ConvertTo-WinForgeBootNameKey {
    # Chave de comparação do cruzamento atraso x inicialização: nome-base em minúsculas e sem
    # extensão, porque o evento traz "Teams.exe" e a lista traz o comando inteiro ou o rótulo.
    param ([AllowNull()][AllowEmptyString()][string]$Text)

    $base = ConvertTo-WinForgeBootBaseName -Text $Text
    if (-not $base) { return "" }
    return (($base.ToLowerInvariant()) -replace '\.(exe|dll|sys|bat|cmd|com|lnk|msc|cpl)$', '')
}


function Write-WinForgeBootLog {
    # Registro do que a tela ignorou (logs\inicializacao.log): só contagem, nenhum caminho nem nome
    # da máquina. Falha em silêncio, como os outros registros.
    param ([Parameter(Mandatory)][string]$Message)

    try {
        $directory = Join-Path (Get-WinForgeDataPath) "logs"
        if (-not (Test-Path -LiteralPath $directory)) { [void](New-Item -Path $directory -ItemType Directory -Force) }
        $line = "$((Get-Date).ToString('yyyy-MM-dd HH:mm:ss', [System.Globalization.CultureInfo]::InvariantCulture)) $Message"
        Add-Content -LiteralPath (Join-Path $directory "inicializacao.log") -Value $line -Encoding UTF8
    }
    catch {
        Write-Verbose "Inicialização: log não gravado: $($_.Exception.Message)"
    }
}


function ConvertFrom-WinForgeBootEventXml {
    # Um evento do log de desempenho em objeto simples. O XML traz os campos em
    # EventData/Data[@Name]; os nomes mudam um pouco entre aplicativo, serviço e driver, por isso a
    # leitura aceita as variantes conhecidas. Tempo vem em milissegundos.
    param (
        [Parameter(Mandatory)][AllowEmptyString()][string]$Xml,
        [int]$Id = 0,
        $TimeCreated = $null
    )

    if ([string]::IsNullOrWhiteSpace($Xml)) { return $null }
    try { $doc = [xml]$Xml } catch { return $null }

    $fields = @{}
    foreach ($node in @($doc.SelectNodes("//*[local-name()='EventData']/*[local-name()='Data']"))) {
        $name = [string]$node.GetAttribute("Name")
        if ($name) { $fields[$name] = [string]$node.InnerText }
    }
    if ($Id -eq 0) {
        $idNode = $doc.SelectSingleNode("//*[local-name()='EventID']")
        if ($null -ne $idNode) { $Id = [int]$idNode.InnerText }
    }

    $toSeconds = {
        param($Value)
        $number = 0.0
        if ([double]::TryParse([string]$Value, [System.Globalization.NumberStyles]::Float, [System.Globalization.CultureInfo]::InvariantCulture, [ref]$number)) {
            return [Math]::Round($number / 1000, 1)
        }
        return $null
    }

    if ($Id -eq 100) {
        return [PSCustomObject]@{
            Kind            = "Boot"
            TimeCreated     = $TimeCreated
            BootSeconds     = & $toSeconds $fields["BootTime"]
            MainPathSeconds = & $toSeconds $fields["MainPathBootTime"]
            PostBootSeconds = & $toSeconds $fields["BootPostBootTime"]
        }
    }

    if ($Id -ge 101 -and $Id -le 110) {
        $name = ""
        foreach ($key in @("Name", "FriendlyName", "FileName", "ServiceName", "DriverName")) {
            if ($fields.ContainsKey($key) -and -not [string]::IsNullOrWhiteSpace([string]$fields[$key])) { $name = [string]$fields[$key]; break }
        }
        if (-not $name -and $fields.ContainsKey("Path")) { $name = ConvertTo-WinForgeBootBaseName -Text ([string]$fields["Path"]) }
        $name = ($name -replace '[\x00-\x1F\x7F]', ' ').Trim()
        $degradation = & $toSeconds $fields["DegradationTime"]
        if ($null -eq $degradation) { $degradation = & $toSeconds $fields["TotalTime"] }
        $kind = switch ($Id) {
            101 { "Aplicativo" }
            102 { "Driver" }
            103 { "Serviço" }
            default { "Outro" }
        }
        return [PSCustomObject]@{
            Kind               = "Atraso"
            EventId            = $Id
            Category           = $kind
            Name               = $name
            DegradationSeconds = $degradation
            TimeCreated        = $TimeCreated
        }
    }

    return $null
}


function Get-WinForgeBootAssessment {
    # Avaliação pura: inicializações (mais nova primeiro) + tipo do disco -> média, tendência e
    # veredito. Faixas honestas: SSD/NVMe rápido até 45 s e normal até 90 s; HDD rápido até 90 s e
    # normal até 180 s; tipo desconhecido fica no meio. Tendência compara as 3 mais novas com as
    # anteriores: diferença de 15% ou mais conta.
    param (
        [AllowEmptyCollection()][object[]]$Boots = @(),
        [AllowEmptyString()][string]$DiskType = ""
    )

    $valid = @($Boots | Where-Object { $null -ne $_ -and $null -ne $_.BootSeconds -and [double]$_.BootSeconds -gt 0 })
    if ($valid.Count -eq 0) {
        return [PSCustomObject]@{ Count = 0; AverageSeconds = $null; LastSeconds = $null; Trend = ""; Verdict = ""; DiskType = $DiskType }
    }

    $average = [Math]::Round((@($valid | ForEach-Object { [double]$_.BootSeconds }) | Measure-Object -Average).Average, 0)
    $trend = "estável"
    if ($valid.Count -ge 4) {
        $recent = @($valid | Select-Object -First 3 | ForEach-Object { [double]$_.BootSeconds })
        $older = @($valid | Select-Object -Skip 3 | ForEach-Object { [double]$_.BootSeconds })
        $recentAverage = ($recent | Measure-Object -Average).Average
        $olderAverage = ($older | Measure-Object -Average).Average
        if ($olderAverage -gt 0) {
            $change = ($recentAverage - $olderAverage) / $olderAverage
            if ($change -ge 0.15) { $trend = "piorando" }
            elseif ($change -le -0.15) { $trend = "melhorando" }
        }
    }

    $fastLimit = 60; $normalLimit = 120
    if ($DiskType -in @("SSD", "NVMe")) { $fastLimit = 45; $normalLimit = 90 }
    elseif ($DiskType -eq "HDD") { $fastLimit = 90; $normalLimit = 180 }

    $verdict = "lento"
    if ($average -le $fastLimit) { $verdict = "rápido" }
    elseif ($average -le $normalLimit) { $verdict = "normal" }

    return [PSCustomObject]@{
        Count          = $valid.Count
        AverageSeconds = $average
        LastSeconds    = [Math]::Round([double]$valid[0].BootSeconds, 0)
        Trend          = $trend
        Verdict        = $verdict
        DiskType       = $DiskType
    }
}


function Get-WinForgeBootDegraders {
    # Agrupa quem atrasou por nome: quantas vezes, atraso médio e maior atraso, do maior para o
    # menor. -StartupNames marca quem também está na inicialização (comparação sem caixa e sem
    # extensão, porque o evento traz "Teams.exe" e a lista traz "Microsoft Teams").
    param (
        [AllowEmptyCollection()][object[]]$Delays = @(),
        [AllowEmptyCollection()][string[]]$StartupNames = @()
    )

    $startupSet = @($StartupNames | ForEach-Object { ConvertTo-WinForgeBootNameKey -Text ([string]$_) } | Where-Object { $_ })

    $groups = @{}
    $ignored = 0
    foreach ($delay in @($Delays | Where-Object { $null -ne $_ -and $_.Name })) {
        $key = ConvertTo-WinForgeBootNameKey -Text ([string]$delay.Name)
        if (-not $key) { $ignored++; continue }
        if (-not $groups.ContainsKey($key)) {
            $groups[$key] = [PSCustomObject]@{
                Name = [string]$delay.Name; Category = [string]$delay.Category
                Count = 0; TotalSeconds = 0.0; MaxSeconds = 0.0; InStartup = ($key -in $startupSet)
            }
        }
        $group = $groups[$key]
        $group.Count++
        if ($null -ne $delay.DegradationSeconds) {
            $group.TotalSeconds += [double]$delay.DegradationSeconds
            if ([double]$delay.DegradationSeconds -gt $group.MaxSeconds) { $group.MaxSeconds = [double]$delay.DegradationSeconds }
        }
    }

    if ($ignored -gt 0) {
        Write-WinForgeBootLog -Message "IGNORADOS itens=$ignored motivo=nome-sem-aproveitamento"
    }

    return @($groups.Values | ForEach-Object {
        [PSCustomObject]@{
            Name = $_.Name; Category = $_.Category; Count = $_.Count
            AverageSeconds = $(if ($_.Count -gt 0) { [Math]::Round($_.TotalSeconds / $_.Count, 1) } else { 0 })
            MaxSeconds = [Math]::Round($_.MaxSeconds, 1); InStartup = [bool]$_.InStartup
        }
    } | Sort-Object -Property AverageSeconds -Descending)
}


function Get-WinForgeBootData {
    # Coleta somente leitura. Devolve $null quando o log não pôde ser lido (desativado, sem
    # permissão ou sem eventos): a tela explica, sem ligar nada sozinha.
    $events = $null
    try {
        $events = @(Get-WinEvent -FilterHashtable @{
            LogName = "Microsoft-Windows-Diagnostics-Performance/Operational"
            Id      = @(100, 101, 102, 103, 104, 105, 106, 107, 108, 109, 110)
        } -MaxEvents 300 -ErrorAction Stop)
    }
    catch {
        Write-Verbose "Inicialização, log de desempenho: $($_.Exception.Message)"
        return $null
    }

    $boots = @(); $delays = @()
    foreach ($event in $events) {
        $parsed = $null
        try { $parsed = ConvertFrom-WinForgeBootEventXml -Xml $event.ToXml() -Id ([int]$event.Id) -TimeCreated $event.TimeCreated } catch { $parsed = $null }
        if ($null -eq $parsed) { continue }
        if ($parsed.Kind -eq "Boot") { $boots += $parsed } else { $delays += $parsed }
    }
    if ($boots.Count -eq 0 -and $delays.Count -eq 0) { return $null }

    $diskType = ""
    try {
        $disk = @(Get-CimInstance -Namespace "root\Microsoft\Windows\Storage" -ClassName MSFT_PhysicalDisk -ErrorAction Stop) | Select-Object -First 1
        if ($null -ne $disk) {
            if ([int]$disk.BusType -eq 17) { $diskType = "NVMe" }
            elseif ([int]$disk.MediaType -eq 4) { $diskType = "SSD" }
            elseif ([int]$disk.MediaType -eq 3) { $diskType = "HDD" }
        }
    }
    catch { Write-Verbose "Inicialização, tipo do disco: $($_.Exception.Message)" }

    $startupNames = @()
    try {
        if (Get-Command Get-WinForgeStartupEntries -ErrorAction SilentlyContinue) {
            foreach ($entry in @(Get-WinForgeStartupEntries)) {
                foreach ($field in @("Label", "Name", "Description", "Path", "Command")) {
                    $value = [string](Get-WinForgeJsonValue -Object $entry -Name $field -Default "")
                    if ($value) { $startupNames += $value }
                }
            }
        }
    }
    catch { Write-Verbose "Inicialização, programas de inicialização: $($_.Exception.Message)" }

    return [PSCustomObject]@{
        Boots        = @($boots | Select-Object -First 10)
        Delays       = $delays
        DiskType     = $diskType
        StartupNames = $startupNames
    }
}


function Show-WinForgeBootPerformance {
    # A tela da inicialização lenta: média, tendência, veredito e quem atrasou. Somente leitura nos
    # três perfis; desativar programa é em Desempenho > Gerenciar inicialização, com a confirmação
    # de lá.
    [void](Assert-WinForgeProfileAllows -Access "Read" -Name "Show-WinForgeBootPerformance")

    Write-WinForgeSection -Title (Get-WinForgeText 'Inicialização lenta')
    Write-WinForgeStatus -Type Info -Message (Get-WinForgeText 'Somente leitura: o tempo que o Windows levou para ligar nas últimas vezes e quem atrasou, pelo registro do próprio Windows. Nada é desativado nesta tela.')

    $data = Get-WinForgeBootData
    if ($null -eq $data) {
        Write-WinForgeStatus -Type Warning -Message (Get-WinForgeText 'Não foi possível ler o registro de desempenho da inicialização. Em algumas máquinas esse registro vem desativado; o Windows o liga em Visualizador de Eventos > Registros de Aplicativos e Serviços > Microsoft > Windows > Diagnostics-Performance > Operational. O TechInfoCare não liga registro sozinho.')
        return
    }

    $assessment = Get-WinForgeBootAssessment -Boots $data.Boots -DiskType $data.DiskType
    if ($assessment.Count -gt 0) {
        $level = switch ($assessment.Verdict) { "rápido" { "Ok" } "normal" { "Normal" } default { "Warn" } }
        $verdictText = switch ($assessment.Verdict) { "rápido" { Get-WinForgeText 'rápido' } "normal" { Get-WinForgeText 'normal' } default { Get-WinForgeText 'lento' } }
        Write-WinForgeKeyValue -Label (Get-WinForgeText 'Tempo médio de inicialização') -Level $level `
            -Value (Get-WinForgeText '{0} s em {1} ({2})' "$(Format-WinForgeNumber -Value $assessment.AverageSeconds)" "$(Format-WinForgeCount -Count $assessment.Count -One (Get-WinForgeText 'inicialização') -Many (Get-WinForgeText 'inicializações'))" "$verdictText")
        Write-WinForgeKeyValue -Label (Get-WinForgeText 'Última inicialização') -Value (Get-WinForgeText '{0} s' "$(Format-WinForgeNumber -Value $assessment.LastSeconds)")
        $trendText = switch ($assessment.Trend) { "piorando" { Get-WinForgeText 'piorando' } "melhorando" { Get-WinForgeText 'melhorando' } default { Get-WinForgeText 'estável' } }
        Write-WinForgeKeyValue -Label (Get-WinForgeText 'Tendência') -Value $trendText
        if ($data.DiskType) {
            Write-WinForgeKeyValue -Label (Get-WinForgeText 'Disco do sistema') -Value $data.DiskType
        }
        foreach ($boot in @($data.Boots)) {
            $when = $(if ($null -ne $boot.TimeCreated) { ([datetime]$boot.TimeCreated).ToString("dd/MM/yyyy HH:mm") } else { "" })
            Write-WinForgeKeyValue -Label $when -Value (Get-WinForgeText '{0} s (caminho principal {1} s, depois do logon {2} s)' `
                "$(Format-WinForgeNumber -Value $boot.BootSeconds)" "$(Format-WinForgeNumber -Value ([double]$boot.MainPathSeconds))" "$(Format-WinForgeNumber -Value ([double]$boot.PostBootSeconds))")
        }
    }

    # O cruzamento com a inicialização nunca derruba a tela depois dos dados mostrados: se falhar,
    # o aviso entra e o que já foi lido continua valendo.
    $degraders = @()
    $degradersFailed = $false
    try {
        $degraders = @(Get-WinForgeBootDegraders -Delays $data.Delays -StartupNames $data.StartupNames | Select-Object -First 10)
    }
    catch {
        $degradersFailed = $true
        Write-WinForgeBootLog -Message "CRUZAMENTO-FALHOU motivo=$($_.Exception.GetType().Name)"
        Write-Verbose "Inicialização, cruzamento: $($_.Exception.Message)"
    }
    if ($degradersFailed) {
        Write-WinForgeStatus -Type Warning -Message (Get-WinForgeText 'Os tempos acima foram lidos, mas não foi possível cruzar quem atrasou com os programas de inicialização desta vez.')
    }
    if ($degraders.Count -gt 0) {
        Write-WinForgeSection -Title (Get-WinForgeText 'Quem atrasou a inicialização')
        foreach ($item in $degraders) {
            $mark = $(if ($item.InStartup) { (Get-WinForgeText ' · está na inicialização') } else { "" })
            $categoryText = switch ($item.Category) { "Aplicativo" { Get-WinForgeText 'Aplicativo' } "Driver" { Get-WinForgeText 'Driver' } "Serviço" { Get-WinForgeText 'Serviço' } default { Get-WinForgeText 'Outro' } }
            Write-WinForgeKeyValue -Label (Get-WinForgeText '{0} ({1})' "$($item.Name)" "$categoryText") `
                -Value (Get-WinForgeText 'atraso médio de {0} s em {1} vez(es){2}' "$(Format-WinForgeNumber -Value $item.AverageSeconds -Decimals 1)" "$($item.Count)" "$mark")
        }
        if (@($degraders | Where-Object { $_.InStartup }).Count -gt 0) {
            Write-WinForgeStatus -Type Info -Message (Get-WinForgeText 'Para desligar o que não precisa abrir junto com o Windows: Desempenho > Gerenciar inicialização. Lá cada item é confirmado antes de mudar.')
        }
    }
    elseif (-not $degradersFailed) {
        Write-WinForgeStatus -Type Info -Message (Get-WinForgeText 'Nenhum aplicativo, serviço ou driver foi apontado como atraso nas inicializações registradas.')
    }
}


Export-ModuleMember -Function *
