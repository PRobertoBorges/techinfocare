# SPDX-License-Identifier: GPL-3.0-only
# Copyright (C) 2026 Guilherme Henn

# Atualização do próprio TechInfoCare (lote 20): só quando a pessoa clica, nada em segundo plano.
# Consulta a release mais recente do repositório oficial no GitHub, compara a versão e só baixa/instala
# com confirmação padrão Não, hash SHA-256 conferido contra o SHA256SUMS da release e MANIFEST.sha256
# interno íntegro. Sem hash publicado, recusa instalar. Backup da pasta atual antes da troca.

$script:WinForgeUpdateRepo = "PRobertoBorges/techinfocare"
$script:WinForgeUpdateApiUrl = "https://api.github.com/repos/PRobertoBorges/techinfocare/releases/latest"

function Compare-WinForgeVersion {
    # -1, 0 ou 1: A menor, igual ou maior que B. Aceita "v4.1.0", "4.1" e sufixo "-dev" (pré-lançamento
    # vale menos que a versão cheia do mesmo número).
    param (
        [Parameter(Mandatory)][AllowEmptyString()][string]$A,
        [Parameter(Mandatory)][AllowEmptyString()][string]$B
    )
    $parse = {
        param($text)
        $clean = ([string]$text).Trim().TrimStart('v', 'V')
        $pre = $clean -match '-'
        $core = ($clean -split '-')[0]
        $parts = @($core -split '\.' | ForEach-Object { if ($_ -match '^\d+$') { [int]$_ } else { 0 } })
        while ($parts.Count -lt 3) { $parts += 0 }
        return [PSCustomObject]@{ Parts = $parts[0..2]; Pre = [bool]$pre }
    }
    $va = & $parse $A
    $vb = & $parse $B
    for ($i = 0; $i -lt 3; $i++) {
        if ($va.Parts[$i] -lt $vb.Parts[$i]) { return -1 }
        if ($va.Parts[$i] -gt $vb.Parts[$i]) { return 1 }
    }
    if ($va.Pre -and -not $vb.Pre) { return -1 }
    if (-not $va.Pre -and $vb.Pre) { return 1 }
    return 0
}

function Test-WinForgeGitHubUrl {
    # Só HTTPS em github.com, api.github.com ou no domínio de download de assets do GitHub.
    param ([Parameter(Mandatory)][AllowEmptyString()][string]$Url)
    try {
        $uri = [uri]$Url
        return ($uri.Scheme -eq 'https' -and $uri.Host -in @('github.com', 'api.github.com', 'objects.githubusercontent.com', 'release-assets.githubusercontent.com'))
    }
    catch { return $false }
}

function ConvertFrom-WinForgeRelease {
    # Objeto da API de releases -> o que a tela usa: versão, nome, notas resumidas, ZIP e SHA256SUMS.
    param ([Parameter(Mandatory)]$Release)
    $tag = [string](Get-WinForgeJsonValue -Object $Release -Name 'tag_name' -Default '')
    $assets = @(Get-WinForgeJsonValue -Object $Release -Name 'assets' -Default @())
    $zip = $null
    $sums = $null
    foreach ($asset in $assets) {
        $name = [string](Get-WinForgeJsonValue -Object $asset -Name 'name' -Default '')
        $url = [string](Get-WinForgeJsonValue -Object $asset -Name 'browser_download_url' -Default '')
        if ($name -match '^TechInfoCare-.*\.zip$') { $zip = [PSCustomObject]@{ Name = $name; Url = $url } }
        elseif ($name -eq 'SHA256SUMS.txt') { $sums = [PSCustomObject]@{ Name = $name; Url = $url } }
    }
    $body = [string](Get-WinForgeJsonValue -Object $Release -Name 'body' -Default '')
    if ($body.Length -gt 1200) { $body = $body.Substring(0, 1200) + '...' }
    return [PSCustomObject]@{
        Version = $tag.TrimStart('v', 'V')
        Tag     = $tag
        Name    = [string](Get-WinForgeJsonValue -Object $Release -Name 'name' -Default $tag)
        Notes   = $body
        Zip     = $zip
        Sums    = $sums
        PageUrl = [string](Get-WinForgeJsonValue -Object $Release -Name 'html_url' -Default '')
    }
}

function Get-WinForgeExpectedHash {
    # O SHA-256 esperado de FileName no texto do SHA256SUMS ("<hash>  <arquivo>" por linha), ou "".
    param (
        [Parameter(Mandatory)][AllowEmptyString()][string]$SumsText,
        [Parameter(Mandatory)][string]$FileName
    )
    foreach ($line in ($SumsText -split "`r?`n")) {
        $match = [regex]::Match($line.Trim(), '^([0-9a-fA-F]{64})[ \t]+\*?(.+)$')
        if ($match.Success -and $match.Groups[2].Value.Trim() -eq $FileName) {
            return $match.Groups[1].Value.ToLowerInvariant()
        }
    }
    return ""
}

function Test-WinForgeUpdateInstallable {
    # As travas antes de baixar: ZIP e SHA256SUMS presentes, URLs do GitHub em HTTPS.
    # Devolve Ok e Reason (chave pt-BR para a tela traduzir).
    param ([Parameter(Mandatory)]$ReleaseInfo)
    if ($null -eq $ReleaseInfo.Zip) {
        return [PSCustomObject]@{ Ok = $false; Reason = (Get-WinForgeText 'A versão nova não traz o pacote ZIP do TechInfoCare.') }
    }
    if ($null -eq $ReleaseInfo.Sums) {
        return [PSCustomObject]@{ Ok = $false; Reason = (Get-WinForgeText 'A versão nova não traz o arquivo de hashes (SHA256SUMS.txt). Sem hash publicado, o TechInfoCare não instala sozinho: baixe e confira manualmente na página da versão.') }
    }
    if (-not (Test-WinForgeGitHubUrl -Url $ReleaseInfo.Zip.Url) -or -not (Test-WinForgeGitHubUrl -Url $ReleaseInfo.Sums.Url)) {
        return [PSCustomObject]@{ Ok = $false; Reason = (Get-WinForgeText 'O endereço de download não é do GitHub em HTTPS. Nada foi baixado.') }
    }
    return [PSCustomObject]@{ Ok = $true; Reason = '' }
}

function Write-WinForgeUpdateLog {
    param ([Parameter(Mandatory)][string]$Message)
    try {
        $directory = Join-Path (Get-WinForgeDataPath) "logs"
        if (-not (Test-Path -LiteralPath $directory)) { [void](New-Item -Path $directory -ItemType Directory -Force) }
        Add-Content -LiteralPath (Join-Path $directory "atualizacao.log") -Encoding UTF8 `
            -Value "$((Get-Date).ToString('yyyy-MM-dd HH:mm:ss', [System.Globalization.CultureInfo]::InvariantCulture)) $Message"
    }
    catch { Write-Verbose "Atualização: log não gravado: $($_.Exception.Message)" }
}

function Update-WinForgeSelf {
    Enter-WinForgeAction -Title (Get-WinForgeText 'Atualizar o TechInfoCare')
    $final = New-WinForgeResult -Kind Ok
    try {
        [void](Assert-WinForgeProfileAllows -Access "Mutation" -Name "Update-WinForgeSelf")
        Write-WinForgeStatus -Type Info -Passing -Message (Get-WinForgeText 'Consulta a versão mais recente no GitHub (github.com/PRobertoBorges/techinfocare). Nada é baixado sem a sua confirmação, e não há checagem automática em segundo plano.')
        Write-WinForgeKeyValue -Label (Get-WinForgeText 'Versão atual') -Value (Get-WinForgeVersionText)

        Enable-WinForgeTls12
        $release = $null
        try {
            $release = Invoke-RestMethod -Uri $script:WinForgeUpdateApiUrl -Headers @{ 'User-Agent' = 'TechInfoCare'; 'Accept' = 'application/vnd.github+json' } -TimeoutSec 20 -ErrorAction Stop
        }
        catch {
            $status = 0
            try { $status = [int]$_.Exception.Response.StatusCode } catch { }
            if ($status -eq 404) {
                Write-WinForgeStatus -Type Info -Message (Get-WinForgeText 'Nenhuma versão publicada ainda no GitHub. Quando houver uma versão oficial, ela aparece aqui.')
                Write-WinForgeUpdateLog -Message "consulta sem release publicada"
                $final = New-WinForgeResult -Kind Ok -Detail (Get-WinForgeText 'nenhuma versão publicada ainda')
                [void](Set-WinForgeResultView -Result $final -Headline (Get-WinForgeText 'Nenhuma versão publicada ainda') -Note (Get-WinForgeText 'Você está na versão {0}.' "$(Get-WinForgeBuild)"))
                Exit-WinForgeAction -Result $final
                return
            }
            throw
        }

        $info = ConvertFrom-WinForgeRelease -Release $release
        Write-WinForgeKeyValue -Label (Get-WinForgeText 'Versão no GitHub') -Value $info.Version
        if ((Compare-WinForgeVersion -A $info.Version -B (Get-WinForgeBuild)) -le 0) {
            Write-WinForgeStatus -Type Ok -Message (Get-WinForgeText 'Você já está na versão mais recente publicada.')
            Write-WinForgeUpdateLog -Message "ja atualizado atual=$(Get-WinForgeBuild) github=$($info.Version)"
            $final = New-WinForgeResult -Kind Ok -Detail (Get-WinForgeText 'já está na versão mais recente')
            Exit-WinForgeAction -Result $final
            return
        }

        if (-not [string]::IsNullOrWhiteSpace($info.Notes)) {
            Write-WinForgeSection -Title (Get-WinForgeText 'O que há de novo')
            Write-Host $info.Notes
        }

        $installable = Test-WinForgeUpdateInstallable -ReleaseInfo $info
        if (-not $installable.Ok) {
            Write-WinForgeStatus -Type Warning -Message $installable.Reason
            Write-WinForgeUpdateLog -Message "recusado versao=$($info.Version) motivo=sem-hash-ou-url"
            $final = New-WinForgeResult -Kind Warning -Detail (Get-WinForgeText 'versão nova sem instalação automática segura')
            Exit-WinForgeAction -Result $final
            return
        }

        if (-not (Confirm-WinForgeHighImpact -Id 'app-update' -Message (Get-WinForgeText 'Baixar e instalar a versão {0}? O pacote é conferido pelo hash publicado e pelo manifesto interno, e a pasta atual ganha uma cópia de segurança antes da troca. Feche e reabra o TechInfoCare depois.' "$($info.Version)"))) {
            Write-WinForgeStatus -Type Info -Message (Get-WinForgeText 'Nada foi baixado.')
            $final = New-WinForgeResult -Kind Skipped -Detail (Get-WinForgeText 'cancelado pelo usuário')
            Exit-WinForgeAction -Result $final
            return
        }

        $temp = Join-Path ([System.IO.Path]::GetTempPath()) ("TechInfoCare-update-" + [guid]::NewGuid().ToString('N'))
        [void](New-Item -Path $temp -ItemType Directory -Force)
        try {
            $zipPath = Join-Path $temp $info.Zip.Name
            $sumsPath = Join-Path $temp $info.Sums.Name
            Invoke-WebRequest -Uri $info.Sums.Url -OutFile $sumsPath -Headers @{ 'User-Agent' = 'TechInfoCare' } -TimeoutSec 30 -ErrorAction Stop
            $expected = Get-WinForgeExpectedHash -SumsText ([System.IO.File]::ReadAllText($sumsPath)) -FileName $info.Zip.Name
            if ([string]::IsNullOrWhiteSpace($expected)) {
                throw (Get-WinForgeText 'O arquivo de hashes da versão não traz o hash do pacote. Nada foi instalado.')
            }
            Invoke-WebRequest -Uri $info.Zip.Url -OutFile $zipPath -Headers @{ 'User-Agent' = 'TechInfoCare' } -TimeoutSec 120 -ErrorAction Stop
            $actual = (Get-FileHash -LiteralPath $zipPath -Algorithm SHA256 -ErrorAction Stop).Hash.ToLowerInvariant()
            if ($actual -ne $expected) {
                Write-WinForgeUpdateLog -Message "recusado hash divergente versao=$($info.Version)"
                throw (Get-WinForgeText 'O hash do pacote baixado não confere com o publicado. Nada foi instalado.')
            }
            Write-WinForgeStatus -Type Ok -Passing -Message (Get-WinForgeText 'Hash do pacote conferido.')

            $extract = Join-Path $temp 'extraido'
            Expand-Archive -LiteralPath $zipPath -DestinationPath $extract -Force -ErrorAction Stop
            $newRoot = $null
            foreach ($candidate in @($extract) + @(Get-ChildItem -LiteralPath $extract -Directory -ErrorAction SilentlyContinue | ForEach-Object { $_.FullName })) {
                if (Test-Path -LiteralPath (Join-Path $candidate 'MANIFEST.sha256') -PathType Leaf) { $newRoot = $candidate; break }
            }
            if (-not $newRoot) { throw (Get-WinForgeText 'O pacote baixado não traz o manifesto de integridade. Nada foi instalado.') }
            $integrity = Test-WinForgePackageIntegrity -Root $newRoot
            if ($integrity.Status -ne 'Ok') {
                Write-WinForgeUpdateLog -Message "recusado manifesto versao=$($info.Version) detalhe=$($integrity.Detail)"
                throw (Get-WinForgeText 'A conferência interna do pacote falhou: {0}. Nada foi instalado.' "$($integrity.Detail)")
            }
            Write-WinForgeStatus -Type Ok -Passing -Message (Get-WinForgeText 'Manifesto interno conferido ({0} arquivos).' "$($integrity.Checked)")

            $currentRoot = Split-Path -Parent $PSScriptRoot
            $backupRoot = Join-Path (Split-Path -Parent $currentRoot) ("TechInfoCare-backup-" + (Get-WinForgeBuild) + "-" + (Get-Date -Format 'yyyyMMdd-HHmmss'))
            Copy-Item -LiteralPath $currentRoot -Destination $backupRoot -Recurse -Force -ErrorAction Stop
            Write-WinForgeStatus -Type Info -Passing -Message (Get-WinForgeText 'Cópia de segurança da versão atual em {0}.' "$backupRoot")

            try {
                foreach ($item in @(Get-ChildItem -LiteralPath $newRoot -Force)) {
                    Copy-Item -LiteralPath $item.FullName -Destination $currentRoot -Recurse -Force -ErrorAction Stop
                }
            }
            catch {
                Write-WinForgeStatus -Type Error -Message (Get-WinForgeText 'A troca falhou no meio ({0}). Restaurando a cópia de segurança.' "$($_.Exception.Message)")
                foreach ($item in @(Get-ChildItem -LiteralPath $backupRoot -Force)) {
                    Copy-Item -LiteralPath $item.FullName -Destination $currentRoot -Recurse -Force -ErrorAction SilentlyContinue
                }
                throw
            }

            Write-WinForgeUpdateLog -Message "instalado de=$(Get-WinForgeBuild) para=$($info.Version) backup=$backupRoot"
            Write-WinForgeStatus -Type Ok -Message (Get-WinForgeText 'Versão {0} instalada. Feche e reabra o TechInfoCare para usar a versão nova.' "$($info.Version)")
            $final = New-WinForgeResult -Kind Ok -Detail (Get-WinForgeText 'atualizado para {0}' "$($info.Version)")
            [void](Set-WinForgeResultView -Result $final -Headline (Get-WinForgeText 'Atualizado para {0}' "$($info.Version)") -Note (Get-WinForgeText 'Feche e reabra o TechInfoCare. A cópia de segurança ficou em {0}.' "$backupRoot"))
        }
        finally {
            Remove-Item -LiteralPath $temp -Recurse -Force -ErrorAction SilentlyContinue
        }
    }
    catch {
        Write-WinForgeStatus -Type Error -Message $_.Exception.Message
        $final = New-WinForgeResult -Kind Failed -Detail $_.Exception.Message
    }
    Exit-WinForgeAction -Result $final
}

Export-ModuleMember -Function *
