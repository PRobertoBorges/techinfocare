# SPDX-License-Identifier: GPL-3.0-only
# Copyright (C) 2026 Guilherme Henn

# Autoruns auditáveis (TechInfoCare 4, lote 21): somente leitura. Lista o que abre sozinho
# (Run/RunOnce, pastas de inicialização, tarefas não-Microsoft, serviços automáticos de
# terceiros e Winlogon fora do padrão), confere a assinatura Authenticode sem executar nada
# e destaca risco. Nada é desativado aqui: a tela aponta Gerenciar inicialização e o
# Agendador de Tarefas. Coleta separada da avaliação pura de risco (testável).

function Get-WinForgeAutorunExePath {
    # Extrai o executável de uma linha de comando: caminho entre aspas, ou até a primeira
    # extensão conhecida (.exe/.bat/.cmd/.ps1/.vbs/.js/.msi), ou a primeira palavra.
    param ([AllowEmptyString()][string]$Command)

    if ([string]::IsNullOrWhiteSpace($Command)) { return "" }
    $text = [Environment]::ExpandEnvironmentVariables($Command.Trim())
    if ($text -match '^"([^"]+)"') { return $Matches[1] }
    if ($text -match '^(.+?\.(exe|bat|cmd|ps1|vbs|js|msi))(\s|$)') { return $Matches[1].Trim() }
    return (($text -split '\s+')[0]).Trim('"')
}

function Test-WinForgeAutorunEncodedCommand {
    # PowerShell codificado/escondido no comando de inicialização: sinal clássico de abuso.
    param ([AllowEmptyString()][string]$Command)

    if ([string]::IsNullOrWhiteSpace($Command)) { return $false }
    return ($Command -match '(?i)-e(nc|ncodedcommand)?\s+[A-Za-z0-9+/=]{40,}' -or
        $Command -match '(?i)frombase64string|invoke-expression|\biex\b.*download|downloadstring|downloadfile')
}

function Test-WinForgeAutorunWritablePath {
    # Pasta gravável pelo usuário comum: Temp, AppData, Downloads, perfil, raiz de disco.
    param ([AllowEmptyString()][string]$Path)

    if ([string]::IsNullOrWhiteSpace($Path)) { return $false }
    return ($Path -match '(?i)\\(temp|appdata|downloads|users\\public)\\' -or
        $Path -match '(?i)^[a-z]:\\[^\\]+\.(exe|bat|cmd|ps1|vbs|js)$')
}

function Get-WinForgeAutorunRisk {
    <# Avaliação pura de um autorun. Entry: Name, Source, Command, ExePath, Exists ($true/$false/
       $null = não deu para saber), Signature ('Valid'/'Invalid'/'NotSigned'/'Unknown').
       Devolve Risk (Alto/Medio/Baixo/Ok) e Reasons (textos curtos). #>
    param ([Parameter(Mandatory)]$Entry)

    $reasons = @()
    $command = [string](Get-WinForgeJsonValue -Object $Entry -Name "Command" -Default "")
    $exePath = [string](Get-WinForgeJsonValue -Object $Entry -Name "ExePath" -Default "")
    if (-not $exePath) { $exePath = Get-WinForgeAutorunExePath -Command $command }
    $exists = Get-WinForgeJsonValue -Object $Entry -Name "Exists" -Default $null
    $signature = [string](Get-WinForgeJsonValue -Object $Entry -Name "Signature" -Default "Unknown")
    $writable = Test-WinForgeAutorunWritablePath -Path $exePath
    $inProgramFiles = ($exePath -match '(?i)\\program files( \(x86\))?\\' -or $exePath -match '(?i)\\windows\\')

    if (Test-WinForgeAutorunEncodedCommand -Command $command) {
        $reasons += (Get-WinForgeText 'comando codificado ou que baixa código')
        return [PSCustomObject]@{ Risk = "Alto"; Reasons = @($reasons); ExePath = $exePath }
    }
    if ($exists -eq $false) {
        $reasons += (Get-WinForgeText 'arquivo não existe mais')
        return [PSCustomObject]@{ Risk = "Medio"; Reasons = @($reasons); ExePath = $exePath }
    }
    if ($signature -eq "Invalid") {
        $reasons += (Get-WinForgeText 'assinatura inválida')
        return [PSCustomObject]@{ Risk = "Alto"; Reasons = @($reasons); ExePath = $exePath }
    }
    if ($signature -eq "NotSigned" -and $writable) {
        $reasons += (Get-WinForgeText 'sem assinatura em pasta gravável')
        return [PSCustomObject]@{ Risk = "Alto"; Reasons = @($reasons); ExePath = $exePath }
    }
    if ($signature -eq "NotSigned" -and -not $inProgramFiles) {
        $reasons += (Get-WinForgeText 'sem assinatura fora das pastas de programa')
        return [PSCustomObject]@{ Risk = "Medio"; Reasons = @($reasons); ExePath = $exePath }
    }
    if ($writable -and $signature -ne "Valid") {
        $reasons += (Get-WinForgeText 'em pasta gravável')
        return [PSCustomObject]@{ Risk = "Medio"; Reasons = @($reasons); ExePath = $exePath }
    }
    if ($signature -eq "NotSigned") { $reasons += (Get-WinForgeText 'sem assinatura') ; return [PSCustomObject]@{ Risk = "Baixo"; Reasons = @($reasons); ExePath = $exePath } }
    return [PSCustomObject]@{ Risk = "Ok"; Reasons = @($reasons); ExePath = $exePath }
}

function Get-WinForgeAutorunSignature {
    # Assinatura sem executar: status e editor. Arquivo sumido = Exists $false.
    param ([AllowEmptyString()][string]$ExePath)

    if ([string]::IsNullOrWhiteSpace($ExePath) -or $ExePath -notmatch '^[a-zA-Z]:\\') {
        return [PSCustomObject]@{ Exists = $null; Signature = "Unknown"; Publisher = "" }
    }
    if (-not (Test-Path -LiteralPath $ExePath)) {
        return [PSCustomObject]@{ Exists = $false; Signature = "Unknown"; Publisher = "" }
    }
    try {
        $sig = Get-AuthenticodeSignature -LiteralPath $ExePath -ErrorAction Stop
        $publisher = ""
        if ($null -ne $sig.SignerCertificate) {
            $publisher = [string]$sig.SignerCertificate.GetNameInfo([System.Security.Cryptography.X509Certificates.X509NameType]::SimpleName, $false)
        }
        $status = switch ([string]$sig.Status) {
            "Valid" { "Valid" }
            "NotSigned" { "NotSigned" }
            default { "Invalid" }
        }
        return [PSCustomObject]@{ Exists = $true; Signature = $status; Publisher = $publisher }
    }
    catch {
        return [PSCustomObject]@{ Exists = $true; Signature = "Unknown"; Publisher = "" }
    }
}

function New-WinForgeAutorunEntry {
    param ([string]$Name, [string]$Source, [AllowEmptyString()][string]$Command)

    $exePath = Get-WinForgeAutorunExePath -Command $Command
    $sig = Get-WinForgeAutorunSignature -ExePath $exePath
    $entry = [PSCustomObject]@{
        Name = $Name; Source = $Source; Command = $Command; ExePath = $exePath
        Exists = $sig.Exists; Signature = $sig.Signature; Publisher = $sig.Publisher
    }
    $risk = Get-WinForgeAutorunRisk -Entry $entry
    $entry | Add-Member -NotePropertyName Risk -NotePropertyValue $risk.Risk
    $entry | Add-Member -NotePropertyName Reasons -NotePropertyValue @($risk.Reasons)
    return $entry
}

function Get-WinForgeAutorunsData {
    # Coleta somente leitura, com teto. Devolve Entries, Total e Truncated.
    param ([int]$MaxItems = 300)

    $entries = New-Object System.Collections.Generic.List[object]
    $add = {
        param($Name, $Source, $Command)
        if ($entries.Count -lt $MaxItems -and -not [string]::IsNullOrWhiteSpace([string]$Command)) {
            $entries.Add((New-WinForgeAutorunEntry -Name ([string]$Name) -Source $Source -Command ([string]$Command)))
        }
    }

    # Run/RunOnce: usuário, máquina e 32 bits.
    $runKeys = @(
        @{ Path = "HKCU:\Software\Microsoft\Windows\CurrentVersion\Run"; Source = (Get-WinForgeText 'Registro do usuário (Run)') },
        @{ Path = "HKCU:\Software\Microsoft\Windows\CurrentVersion\RunOnce"; Source = (Get-WinForgeText 'Registro do usuário (RunOnce)') },
        @{ Path = "HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Run"; Source = (Get-WinForgeText 'Registro da máquina (Run)') },
        @{ Path = "HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\RunOnce"; Source = (Get-WinForgeText 'Registro da máquina (RunOnce)') },
        @{ Path = "HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Run"; Source = (Get-WinForgeText 'Registro da máquina 32 bits (Run)') }
    )
    foreach ($key in $runKeys) {
        try {
            $props = Get-ItemProperty -LiteralPath $key.Path -ErrorAction Stop
            foreach ($prop in $props.PSObject.Properties) {
                if ($prop.Name -like "PS*") { continue }
                & $add $prop.Name $key.Source ([string]$prop.Value)
            }
        }
        catch { Write-Verbose "Autoruns $($key.Path): $($_.Exception.Message)" }
    }

    # Winlogon fora do padrão.
    try {
        $winlogon = Get-ItemProperty -LiteralPath "HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Winlogon" -ErrorAction Stop
        if ([string]$winlogon.Shell -and [string]$winlogon.Shell -ne "explorer.exe") {
            & $add "Shell" (Get-WinForgeText 'Winlogon') ([string]$winlogon.Shell)
        }
        if ([string]$winlogon.Userinit -and [string]$winlogon.Userinit -notmatch '(?i)^C:\\Windows\\system32\\userinit\.exe,?$') {
            & $add "Userinit" (Get-WinForgeText 'Winlogon') ([string]$winlogon.Userinit)
        }
    }
    catch { Write-Verbose "Autoruns Winlogon: $($_.Exception.Message)" }

    # Pastas de inicialização.
    foreach ($folder in @([Environment]::GetFolderPath("Startup"), [Environment]::GetFolderPath("CommonStartup"))) {
        if (-not $folder -or -not (Test-Path -LiteralPath $folder)) { continue }
        foreach ($file in @(Get-ChildItem -LiteralPath $folder -File -ErrorAction SilentlyContinue)) {
            if ($file.Name -eq "desktop.ini") { continue }
            $target = $file.FullName
            if ($file.Extension -eq ".lnk") {
                try {
                    $shell = New-Object -ComObject WScript.Shell
                    $target = [string]$shell.CreateShortcut($file.FullName).TargetPath
                }
                catch { Write-Verbose "Autoruns atalho: $($_.Exception.Message)" }
            }
            & $add $file.BaseName (Get-WinForgeText 'Pasta de inicialização') $target
        }
    }

    # Tarefas agendadas não-Microsoft.
    try {
        foreach ($task in @(Get-ScheduledTask -ErrorAction Stop)) {
            if ([string]$task.TaskPath -like "\Microsoft\*") { continue }
            if ([string]$task.State -eq "Disabled") { continue }
            foreach ($action in @($task.Actions)) {
                $command = ([string]$action.Execute + " " + [string]$action.Arguments).Trim()
                & $add $task.TaskName (Get-WinForgeText 'Tarefa agendada') $command
            }
        }
    }
    catch { Write-Verbose "Autoruns tarefas: $($_.Exception.Message)" }

    # Serviços automáticos de terceiros (fora do System32 ou editor não-Microsoft).
    try {
        foreach ($service in @(Get-CimInstance -ClassName Win32_Service -Filter "StartMode='Auto'" -ErrorAction Stop)) {
            $pathName = [string]$service.PathName
            if ($pathName -match '(?i)\\windows\\(system32|syswow64)\\') { continue }
            & $add $service.DisplayName (Get-WinForgeText 'Serviço automático') $pathName
        }
    }
    catch { Write-Verbose "Autoruns serviços: $($_.Exception.Message)" }

    $order = @{ Alto = 0; Medio = 1; Baixo = 2; Ok = 3 }
    $sorted = @($entries.ToArray() | Sort-Object @{ Expression = { $order[[string]$_.Risk] } }, Source, Name)
    return [PSCustomObject]@{ Entries = $sorted; Total = $sorted.Count; Truncated = ($entries.Count -ge $MaxItems) }
}

function Show-WinForgeAutoruns {
    [void](Assert-WinForgeProfileAllows -Access "Read" -Name "Show-WinForgeAutoruns")
    Write-WinForgeSection -Title (Get-WinForgeText 'O que abre sozinho (autoruns)')
    Write-WinForgeStatus -Type Info -Message (Get-WinForgeText 'Somente leitura: nada é desativado aqui. Para desligar, use Desempenho > Gerenciar inicialização ou o Agendador de Tarefas, depois de conferir o que é.')

    $data = Get-WinForgeAutorunsData
    if ($data.Total -eq 0) {
        Write-WinForgeStatus -Type Ok -Message (Get-WinForgeText 'Nada fora do padrão abre sozinho neste PC.')
        return
    }
    $high = @($data.Entries | Where-Object { $_.Risk -eq "Alto" }).Count
    $medium = @($data.Entries | Where-Object { $_.Risk -eq "Medio" }).Count
    Write-WinForgeKeyValue -Label (Get-WinForgeText 'Resumo') -Value (Get-WinForgeText '{0} item(ns): {1} de risco alto, {2} de risco médio.' "$($data.Total)" "$high" "$medium") -Level $(if ($high -gt 0) { "Bad" } elseif ($medium -gt 0) { "Warn" } else { "Ok" })
    if ($data.Truncated) {
        Write-WinForgeStatus -Type Warning -Message (Get-WinForgeText 'Lista cortada no teto de itens: há mais autoruns do que o mostrado.')
    }

    foreach ($entry in $data.Entries) {
        $level = switch ($entry.Risk) { "Alto" { "Bad" } "Medio" { "Warn" } "Ok" { "Ok" } default { "Normal" } }
        $sigText = switch ($entry.Signature) {
            "Valid" { if ($entry.Publisher) { (Get-WinForgeText 'assinado por {0}' "$($entry.Publisher)") } else { (Get-WinForgeText 'assinatura válida') } }
            "NotSigned" { (Get-WinForgeText 'sem assinatura') }
            "Invalid" { (Get-WinForgeText 'assinatura inválida') }
            default { (Get-WinForgeText 'assinatura não conferida') }
        }
        $command = [string]$entry.Command
        if ($command.Length -gt 140) { $command = $command.Substring(0, 140) + "…" }
        $reason = if (@($entry.Reasons).Count -gt 0) { " — " + (@($entry.Reasons) -join ", ") } else { "" }
        Write-WinForgeKeyValue -Label (Get-WinForgeText '{0} · {1}' "$($entry.Source)" "$($entry.Name)") -Value (Get-WinForgeText '{0} ({1}){2}' "$command" "$sigText" "$reason") -Level $level
    }
    if ($high -gt 0) {
        Write-WinForgeStatus -Type Warning -Message (Get-WinForgeText 'Item de risco alto não é prova de vírus, mas merece conferência: se você não reconhece, rode a verificação completa do Defender e não desative no escuro.')
    }
}

Export-ModuleMember -Function *
