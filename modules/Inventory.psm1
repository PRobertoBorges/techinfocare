# SPDX-License-Identifier: GPL-3.0-only
# Copyright (C) 2026 Guilherme Henn

# Inventário exportável (TechInfoCare 4, lote 19): JSON estruturado + CSVs por tabela, prontos para
# importar no GLPI ou abrir em planilha. Coleta separada da escrita; mesma privacidade do lote 9
# (mascarado por padrão, escolha por categoria, Servidor sempre mascarado, segredo nunca entra).

function Get-WinForgeInventoryValue {
    param ([AllowNull()]$Data, [Parameter(Mandatory)][string]$Name, $Default = $null)
    if ($null -eq $Data) { return $Default }
    if ($Data -is [System.Collections.IDictionary]) {
        if ($Data.Contains($Name) -and $null -ne $Data[$Name]) { return $Data[$Name] }
        return $Default
    }
    $property = $Data.PSObject.Properties[$Name]
    if ($null -eq $property -or $null -eq $property.Value) { return $Default }
    return $property.Value
}

function ConvertTo-WinForgeInventoryCsv {
    # CSV com cabeçalho e escape RFC 4180: vírgula, aspas e quebra de linha dentro de aspas, aspas dobradas.
    param (
        [AllowEmptyCollection()][object[]]$Rows = @(),
        [Parameter(Mandatory)][string[]]$Columns
    )
    $escape = {
        param($value)
        $text = [string]$value
        if ($text -match '[",\r\n]') { return '"' + $text.Replace('"', '""') + '"' }
        return $text
    }
    $lines = @((@($Columns) | ForEach-Object { & $escape $_ }) -join ',')
    foreach ($row in @($Rows)) {
        $lines += ((@($Columns) | ForEach-Object { & $escape (Get-WinForgeInventoryValue -Data $row -Name $_ -Default '') }) -join ',')
    }
    return ($lines -join "`r`n") + "`r`n"
}

function Get-WinForgeCertificateSummary {
    # Só contagem por faixa de vencimento: nenhum certificado, assunto ou emissor vai no inventário.
    param ([AllowNull()][AllowEmptyCollection()][object[]]$Certificates = @())
    $summary = [ordered]@{ Total = 0; Vencidos = 0; Vence30Dias = 0; Vence90Dias = 0; EmDia = 0 }
    foreach ($cert in @($Certificates)) {
        if ($null -eq $cert) { continue }
        $summary.Total++
        $days = [int](Get-WinForgeInventoryValue -Data $cert -Name 'DaysRemaining' -Default 9999)
        if ($days -lt 0) { $summary.Vencidos++ }
        elseif ($days -le 30) { $summary.Vence30Dias++ }
        elseif ($days -le 90) { $summary.Vence90Dias++ }
        else { $summary.EmDia++ }
    }
    return [PSCustomObject]$summary
}

function Protect-WinForgeInventoryDocument {
    # Mascaramento estrutural por categoria, antes da segunda camada de texto (Protect-WinForgeReportText).
    param ([Parameter(Mandatory)]$Document, [Parameter(Mandatory)]$Privacy)
    $hidden = '<' + (Get-WinForgeText 'oculto') + '>'
    if (-not $Privacy.Choice['Identidade']) {
        $Document.Sistema.Computador = $hidden
        $Document.Sistema.Usuario = $hidden
    }
    if (-not $Privacy.Choice['Seriais']) {
        $Document.Hardware.Serial = $hidden
        foreach ($disk in @($Document.Discos)) { $disk.Serial = $hidden }
    }
    if (-not $Privacy.Choice['Rede']) {
        foreach ($adapter in @($Document.Rede)) {
            $adapter.IP = $hidden; $adapter.MAC = $hidden; $adapter.Gateway = $hidden; $adapter.DNS = $hidden
        }
    }
    return $Document
}

function New-WinForgeInventoryDocument {
    # Documento puro a partir dos dados coletados (ou fictícios): formato próprio, data, perfil e privacidade.
    param (
        [Parameter(Mandatory)]$Data,
        [Parameter(Mandatory)]$Privacy,
        [datetime]$When = (Get-Date)
    )
    $get = { param($name, $default = $null) Get-WinForgeInventoryValue -Data $Data -Name $name -Default $default }
    $document = [PSCustomObject][ordered]@{
        Formato     = 'TechInfoCare.Inventory'
        Versao      = 1
        GeradoEm    = $When.ToString('yyyy-MM-ddTHH:mm:ssK', [System.Globalization.CultureInfo]::InvariantCulture)
        Perfil      = [string]$Privacy.Profile
        Privacidade = [PSCustomObject][ordered]@{
            CategoriasIncluidas = @($Privacy.Include)
            MascaradoForcado    = [bool]$Privacy.Forced
        }
        Sistema     = (& $get 'Sistema' ([PSCustomObject]@{}))
        Hardware    = (& $get 'Hardware' ([PSCustomObject]@{}))
        Discos      = @(& $get 'Discos' @())
        Rede        = @(& $get 'Rede' @())
        Programas   = @(& $get 'Programas' @())
        Office      = (& $get 'Office' ([PSCustomObject]@{}))
        CertificadosResumo = (Get-WinForgeCertificateSummary -Certificates @(& $get 'Certificados' @()))
        AuditoriaResumo    = (& $get 'AuditoriaResumo' ([PSCustomObject]@{}))
    }
    # Campos que o mascaramento estrutural espera, mesmo se a coleta não os trouxe.
    foreach ($pair in @(@('Sistema','Computador'), @('Sistema','Usuario'), @('Hardware','Serial'))) {
        if ($null -eq $document.($pair[0]).PSObject.Properties[$pair[1]]) {
            $document.($pair[0]) | Add-Member -NotePropertyName $pair[1] -NotePropertyValue ''
        }
    }
    return (Protect-WinForgeInventoryDocument -Document $document -Privacy $Privacy)
}

function Get-WinForgeInventoryPrograms {
    # Programas instalados pelo registro de desinstalação (64/32 bits e usuário), somente leitura.
    $programs = @()
    $seen = @{}
    foreach ($root in @(
        'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall',
        'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall',
        'HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall'
    )) {
        try {
            foreach ($key in @(Get-ChildItem -LiteralPath $root -ErrorAction Stop)) {
                try {
                    $item = Get-ItemProperty -LiteralPath $key.PSPath -ErrorAction Stop
                    $name = [string]$item.DisplayName
                    if ([string]::IsNullOrWhiteSpace($name)) { continue }
                    if ([int]$item.SystemComponent -eq 1) { continue }
                    $id = "$name|$([string]$item.DisplayVersion)"
                    if ($seen.ContainsKey($id)) { continue }
                    $seen[$id] = $true
                    $programs += [PSCustomObject][ordered]@{
                        Nome = $name; Versao = [string]$item.DisplayVersion
                        Editor = [string]$item.Publisher; DataInstalacao = [string]$item.InstallDate
                    }
                }
                catch { Write-Verbose "Inventário, programa: $($_.Exception.Message)" }
            }
        }
        catch { Write-Verbose "Inventário, registro de programas: $($_.Exception.Message)" }
    }
    return @($programs | Sort-Object Nome)
}

function Get-WinForgeInventoryData {
    # Coleta somente leitura reaproveitando Audit/Office; fora do Windows devolve estrutura vazia.
    $data = @{
        Sistema = [PSCustomObject][ordered]@{ Computador=''; Usuario=''; Windows=''; Build=''; Arquitetura='' }
        Hardware = [PSCustomObject][ordered]@{ CPU=''; MemoriaGB=0; PlacaMae=''; GPU=''; Serial='' }
        Discos = @(); Rede = @(); Programas = @()
        Office = [PSCustomObject][ordered]@{ Instalado=$false; Versao=''; Canal=''; Ativacao='' }
        Certificados = @(); AuditoriaResumo = [PSCustomObject][ordered]@{}
    }
    if ([string]$env:OS -ne 'Windows_NT') { return $data }

    try {
        $os = Get-CimInstance -ClassName Win32_OperatingSystem -ErrorAction Stop
        $data.Sistema.Windows = [string]$os.Caption
        $data.Sistema.Build = [string]$os.BuildNumber
        $data.Sistema.Arquitetura = [string]$os.OSArchitecture
        $data.Hardware.MemoriaGB = [Math]::Round([double]$os.TotalVisibleMemorySize / 1MB, 1)
    } catch { Write-Verbose "Inventário, sistema: $($_.Exception.Message)" }
    try { $data.Sistema.Computador = [string](Get-WinForgeComputerName) } catch { Write-Verbose 'Inventário, PC não lido' }
    try { $data.Sistema.Usuario = [string](Get-WinForgeUserName) } catch { Write-Verbose 'Inventário, usuário não lido' }
    try { $data.Hardware.CPU = [string](Get-CimInstance Win32_Processor -ErrorAction Stop | Select-Object -First 1).Name } catch { Write-Verbose "Inventário, CPU: $($_.Exception.Message)" }
    try {
        $board = Get-CimInstance Win32_BaseBoard -ErrorAction Stop | Select-Object -First 1
        $data.Hardware.PlacaMae = ("$($board.Manufacturer) $($board.Product)").Trim()
        $data.Hardware.Serial = [string]$board.SerialNumber
    } catch { Write-Verbose "Inventário, placa: $($_.Exception.Message)" }
    try { $data.Hardware.GPU = [string](Get-CimInstance Win32_VideoController -ErrorAction Stop | Select-Object -First 1).Name } catch { Write-Verbose "Inventário, GPU: $($_.Exception.Message)" }
    try {
        $data.Discos = @(Get-CimInstance Win32_LogicalDisk -Filter 'DriveType=3' -ErrorAction Stop | ForEach-Object {
            [PSCustomObject][ordered]@{
                Unidade = [string]$_.DeviceID; Tipo = 'Fixo'
                TamanhoGB = [Math]::Round([double]$_.Size / 1GB, 1)
                LivreGB = [Math]::Round([double]$_.FreeSpace / 1GB, 1)
                Serial = [string]$_.VolumeSerialNumber
            }
        })
    } catch { Write-Verbose "Inventário, discos: $($_.Exception.Message)" }
    try {
        $data.Rede = @(Get-CimInstance Win32_NetworkAdapterConfiguration -Filter 'IPEnabled=True' -ErrorAction Stop | ForEach-Object {
            [PSCustomObject][ordered]@{
                Adaptador = [string]$_.Description
                IP = (@($_.IPAddress) -join ' ')
                MAC = [string]$_.MACAddress
                Gateway = (@($_.DefaultIPGateway) -join ' ')
                DNS = (@($_.DNSServerSearchOrder) -join ' ')
            }
        })
    } catch { Write-Verbose "Inventário, rede: $($_.Exception.Message)" }

    $data.Programas = @(Get-WinForgeInventoryPrograms)

    if (Get-Command Get-WinForgeOfficeData -ErrorAction SilentlyContinue) {
        try {
            $office = Get-WinForgeOfficeData
            $data.Office.Instalado = [bool](Get-WinForgeInventoryValue -Data $office -Name 'Installed' -Default $false)
            $data.Office.Versao = [string](Get-WinForgeInventoryValue -Data $office -Name 'Version' -Default '')
            $data.Office.Canal = [string](Get-WinForgeInventoryValue -Data $office -Name 'Channel' -Default '')
            $licensed = Get-WinForgeInventoryValue -Data $office -Name 'Licensed'
            $data.Office.Ativacao = $(if ($null -eq $licensed) { '' } elseif ([bool]$licensed) { 'ativado' } else { 'não confirmado' })
        } catch { Write-Verbose "Inventário, Office: $($_.Exception.Message)" }
    }
    if (Get-Command Get-WinForgeCertificateData -ErrorAction SilentlyContinue) {
        try { $data.Certificados = @(Get-WinForgeCertificateData) } catch { Write-Verbose "Inventário, certificados: $($_.Exception.Message)" }
    }
    if (Get-Command Invoke-WinForgeAudit -ErrorAction SilentlyContinue) {
        try {
            $summary = Get-WinForgeAuditSummary -Findings @(Invoke-WinForgeAudit -Quiet)
            $counts = [ordered]@{}
            foreach ($risk in $summary.Counts.Keys) { $counts[$risk] = [int]$summary.Counts[$risk] }
            $counts['Total'] = [int]$summary.Total
            $data.AuditoriaResumo = [PSCustomObject]$counts
        } catch { Write-Verbose "Inventário, auditoria: $($_.Exception.Message)" }
    }
    return $data
}

function Protect-WinForgeInventoryStrings {
    # Segunda camada do lote 9, recursiva: toda string do documento passa pelo mascaramento de texto
    # (segredo sempre; categorias conforme a escolha) antes de virar JSON ou CSV.
    param ([AllowNull()]$Value, [Parameter(Mandatory)]$Privacy)
    if ($null -eq $Value) { return $null }
    if ($Value -is [string]) { return (Protect-WinForgeReportText -Text $Value -Include $Privacy.Include) }
    if ($Value -is [System.Collections.IEnumerable]) {
        return @($Value | ForEach-Object { Protect-WinForgeInventoryStrings -Value $_ -Privacy $Privacy })
    }
    if ($Value -is [PSCustomObject]) {
        foreach ($property in @($Value.PSObject.Properties)) {
            $property.Value = Protect-WinForgeInventoryStrings -Value $property.Value -Privacy $Privacy
        }
        return $Value
    }
    return $Value
}

function Write-WinForgeInventoryFiles {
    # Escreve JSON + CSVs numa pasta com data. Segunda camada: Protect-WinForgeReportText em tudo que sai.
    param (
        [Parameter(Mandatory)]$Document,
        [Parameter(Mandatory)]$Privacy,
        [string]$Directory,
        [datetime]$When = (Get-Date)
    )
    if ([string]::IsNullOrWhiteSpace($Directory)) { $Directory = Join-Path (Get-WinForgeDataPath) 'reports' }
    $stamp = $When.ToString('yyyyMMdd-HHmmss', [System.Globalization.CultureInfo]::InvariantCulture)
    $base = "techinfocare-inventario-$stamp"
    $suffix = 1
    while (Test-Path -LiteralPath (Join-Path $Directory $base)) { $suffix++; $base = "techinfocare-inventario-$stamp-$suffix" }
    $folder = Join-Path $Directory $base
    [void](New-Item -Path $folder -ItemType Directory -Force -ErrorAction Stop)

    # Mascara valor a valor ANTES de serializar: mascarar o JSON pronto como texto quebraria o
    # arquivo quando o segredo encosta numa aspa. Cópia via JSON para não mexer no documento original.
    $Document = Protect-WinForgeInventoryStrings -Value ($Document | ConvertTo-Json -Depth 8 | ConvertFrom-Json) -Privacy $Privacy
    $json = $Document | ConvertTo-Json -Depth 8
    $jsonPath = Join-Path $folder 'inventario.json'
    Set-Content -LiteralPath $jsonPath -Value $json -Encoding UTF8 -ErrorAction Stop

    $tables = [ordered]@{
        'hardware.csv' = @{ Rows = @([PSCustomObject][ordered]@{
            Computador=$Document.Sistema.Computador; Usuario=$Document.Sistema.Usuario
            Windows=$Document.Sistema.Windows; Build=$Document.Sistema.Build; Arquitetura=$Document.Sistema.Arquitetura
            CPU=$Document.Hardware.CPU; MemoriaGB=$Document.Hardware.MemoriaGB
            PlacaMae=$Document.Hardware.PlacaMae; GPU=$Document.Hardware.GPU; Serial=$Document.Hardware.Serial })
            Columns = @('Computador','Usuario','Windows','Build','Arquitetura','CPU','MemoriaGB','PlacaMae','GPU','Serial') }
        'discos.csv' = @{ Rows = @($Document.Discos); Columns = @('Unidade','Tipo','TamanhoGB','LivreGB','Serial') }
        'rede.csv' = @{ Rows = @($Document.Rede); Columns = @('Adaptador','IP','MAC','Gateway','DNS') }
        'programas.csv' = @{ Rows = @($Document.Programas); Columns = @('Nome','Versao','Editor','DataInstalacao') }
        'office.csv' = @{ Rows = @($Document.Office); Columns = @('Instalado','Versao','Canal','Ativacao') }
        'certificados-resumo.csv' = @{ Rows = @($Document.CertificadosResumo); Columns = @('Total','Vencidos','Vence30Dias','Vence90Dias','EmDia') }
        'auditoria-resumo.csv' = @{ Rows = @($Document.AuditoriaResumo.PSObject.Properties | ForEach-Object {
            [PSCustomObject][ordered]@{ Faixa=$_.Name; Quantidade=$_.Value } }); Columns = @('Faixa','Quantidade') }
    }
    $files = @($jsonPath)
    foreach ($name in $tables.Keys) {
        $csv = ConvertTo-WinForgeInventoryCsv -Rows $tables[$name].Rows -Columns $tables[$name].Columns
        $path = Join-Path $folder $name
        Set-Content -LiteralPath $path -Value $csv -Encoding UTF8 -ErrorAction Stop
        $files += $path
    }
    return [PSCustomObject]@{ Folder = $folder; Json = $jsonPath; Files = $files; Privacy = $Privacy }
}

function Export-WinForgeInventory {
    # Item da navegação. Com -Data/-Directory (testes e automação) só escreve; sem eles, pergunta a
    # privacidade como o relatório (tudo desmarcado = mascarado; cancelar não gera nada).
    param (
        [string]$Directory,
        [AllowEmptyCollection()][string[]]$IncludeCategories = @(),
        [AllowNull()]$Data = $null
    )
    [void](Assert-WinForgeProfileAllows -Access 'Read' -Name 'Export-WinForgeInventory')

    if ($null -ne $Data -or -not [string]::IsNullOrWhiteSpace($Directory)) {
        $privacy = Resolve-WinForgeReportPrivacy -Include $IncludeCategories
        if ($null -eq $Data) { $Data = Get-WinForgeInventoryData }
        $document = New-WinForgeInventoryDocument -Data $Data -Privacy $privacy
        $written = Write-WinForgeInventoryFiles -Document $document -Privacy $privacy -Directory $Directory
        Write-WinForgePrivacyLog -Artifact 'inventario' -Privacy $privacy
        return $written
    }

    $title = Get-WinForgeText 'Exportar inventário'
    Enter-WinForgeAction -Title $title
    $result = $null
    try {
        $privacy = Read-WinForgePrivacyChoice -What (Get-WinForgeText 'o inventário')
        if ($null -eq $privacy) {
            Write-WinForgeStatus -Type Info -Message (Get-WinForgeText 'Inventário cancelado: nenhum arquivo foi gerado.')
            Exit-WinForgeAction -Result (New-WinForgeResult -Kind Warning -Detail (Get-WinForgeText 'inventário cancelado na escolha de privacidade'))
            return
        }
        if ($privacy.Complete -and -not (Confirm-WinForgeAction -Message (Get-WinForgeText 'Você marcou tudo: o inventário vai trazer nome do usuário e do PC, caminhos, rede, seriais e e-mails. Gerar assim mesmo?') -DefaultKey 'N' -YesLabel (Get-WinForgeText 'Gerar completo') -NoLabel (Get-WinForgeText 'Cancelar'))) {
            Write-WinForgeStatus -Type Info -Message (Get-WinForgeText 'Inventário cancelado: nenhum arquivo foi gerado.')
            Exit-WinForgeAction -Result (New-WinForgeResult -Kind Warning -Detail (Get-WinForgeText 'inventário completo cancelado'))
            return
        }
        Write-Progress -Activity $title -Status (Get-WinForgeText 'coletando hardware, rede, programas e Office')
        try {
            $own = Enter-WinForgeReadRun
            try { $collected = Get-WinForgeInventoryData } finally { if ($own) { Exit-WinForgeReadRun } }
            $document = New-WinForgeInventoryDocument -Data $collected -Privacy $privacy
            $written = Write-WinForgeInventoryFiles -Document $document -Privacy $privacy
        }
        finally { Write-Progress -Activity $title -Completed }
        Write-WinForgePrivacyLog -Artifact 'inventario' -Privacy $privacy
        Write-Host ''
        Write-WinForgeStatus -Type Success -Passing -Message (Get-WinForgeText 'Inventário salvo: JSON e CSVs prontos para importar no GLPI ou abrir em planilha.')
        Write-WinForgeKeyValue -Label (Get-WinForgeText 'Pasta') -Value $written.Folder
        Write-WinForgeKeyValue -Label 'JSON' -Value $written.Json
        Write-Host ''
        Write-WinForgeStatus -Type Info -Message (Get-WinForgePrivacyNote -Privacy $privacy)
        $problem = Open-WinForgeSavedReport -Path $written.Folder
        $result = $(if ($problem) {
            New-WinForgeResult -Kind Warning -Detail (Get-WinForgeText 'inventário salvo, mas não foi possível {0}' "$problem")
        } else {
            New-WinForgeResult -Kind Ok -Detail (Get-WinForgeText 'inventário salvo em JSON e CSV')
        })
    }
    catch {
        Write-Host ''
        Write-WinForgeStatus -Type Error -Message (Get-WinForgeText 'O inventário não foi salvo: {0}.' "$(Get-WinForgeErrorReason -ErrorRecord $_)")
        $result = New-WinForgeResult -Kind Failed -Detail (Get-WinForgeText 'o inventário não foi salvo')
    }
    Exit-WinForgeAction -Result $result
}

Export-ModuleMember -Function *
