# SPDX-License-Identifier: GPL-3.0-only
# Copyright (C) 2026 Guilherme Henn

# Dados que mudam mais rápido que o TechInfoCare: a lista de programas essenciais e as datas de fim de suporte do Windows.
#
# Só a cópia embutida vale (TechInfoCare 4, Fase 2, lote 1): nada é baixado do repositório do autor original, e uma
# cópia guardada por uma versão anterior na pasta de dados é ignorada. Atualizar estes dados é mudança de código, com
# revisão, até existir um repositório próprio assinado.


# ---------------------------------------------------------------------------
# Cópia embutida
# ---------------------------------------------------------------------------

function Get-WinForgeBuiltInCatalog {
    # Updated: a data destes dados.
    # Fora da lista: programas cujo instalador recusa rodar como Administrador (o Spotify, por exemplo), porque a janela
    # do TechInfoCare sempre roda assim e a instalação falharia sempre. A tela mostra as categorias na ordem de
    # Get-WinForgeEssentialCategoryRank (Software.psm1): "Para programadores" fica por último.
    $essentials = @(
        @("Básico", "7-Zip", "7zip.7zip", "Abre e cria arquivos compactados (.zip, .7z, .rar)"),
        @("Básico", "Adobe Acrobat Reader", "Adobe.Acrobat.Reader.64-bit", "Abre e assina PDFs"),
        @("Básico", "Google Chrome", "Google.Chrome", "Navegador do Google"),
        @("Básico", "Mozilla Firefox", "Mozilla.Firefox", "Navegador da Mozilla"),
        @("Básico", "Notepad++", "Notepad++.Notepad++", "Editor de texto e de código"),
        @("Básico", "VLC Media Player", "VideoLAN.VLC", "Toca quase todo formato de vídeo e áudio"),
        @("Comunicação e mídia", "Discord", "Discord.Discord", "Conversa por voz, vídeo e texto"),
        @("Comunicação e mídia", "Zoom", "Zoom.Zoom", "Reuniões e aulas por vídeo"),
        @("Produtividade", "Everything", "voidtools.Everything", "Acha qualquer arquivo do PC pelo nome, na hora"),
        @("Produtividade", "LibreOffice", "TheDocumentFoundation.LibreOffice", "Textos, planilhas e apresentações, grátis"),
        @("Produtividade", "Microsoft PowerToys", "Microsoft.PowerToys", "Utilitários extras da Microsoft para o Windows"),
        @("Jogos", "Steam", "Valve.Steam", "Loja e biblioteca de jogos"),
        @("Para programadores", "Git", "Git.Git", "Controle de versões de código"),
        @("Para programadores", "Java JDK 25 (Temurin, LTS)", "EclipseAdoptium.Temurin.25.JDK", "Java mais recente com suporte longo"),
        @("Para programadores", "Java JDK 21 (Temurin, LTS)", "EclipseAdoptium.Temurin.21.JDK", "Java anterior com suporte longo, para projetos que pedem a 21"),
        @("Para programadores", "Node.js LTS", "OpenJS.NodeJS.LTS", "JavaScript fora do navegador, na versão com suporte longo"),
        @("Para programadores", "PowerShell 7", "Microsoft.PowerShell", "O PowerShell atual, instalado ao lado do Windows PowerShell"),
        @("Para programadores", "Python 3.15", "Python.Python.3.15", "Linguagem Python"),
        @("Para programadores", "Visual Studio Code", "Microsoft.VisualStudioCode", "Editor de código da Microsoft")
    )

    # Datas da página "Windows 11 release information" e do ciclo de vida do Windows 10 (Microsoft). HomeEnd vale para
    # Home e Pro; EnterpriseEnd, para Enterprise e Education; LtscEnd, para as edições LTSC/LTSB; EsuEnd, para o programa
    # de Atualizações de Segurança Estendidas do consumidor. IotLtscEnd é o prazo das edições IoT Enterprise LTSC quando
    # ele é diferente do LTSC comum (vazio = o mesmo de LtscEnd). EsuFirstRevision é a revisão da build (o "6575" de
    # 19045.6575) da primeira atualização que só chega a quem está no ESU: com ela instalada, o PC está no programa
    # (0 = não se aplica). EsuOrgEnd é o último dia do ESU que empresas e escolas contratam (Enterprise e Education;
    # vazio = não há). UpdateRevision é a revisão da atualização de segurança mensal de um mês antes de Updated (a de
    # novembro de 2026 nesta lista; a última, numa versão que já parou de receber), e UpdateDate, o dia em que ela saiu: um
    # PC sem ela, 35 dias depois, está atrasado (Get-WinForgeWindowsUpdateLag). 0 e vazio = não há o que conferir. Quando
    # o mês é de hotpatch (atualização sem reinício do Windows 11 Enterprise, como novembro), vale a revisão do hotpatch,
    # que é menor: senão os PCs que o recebem contariam como atrasados.
    $lifecycle = @(
        @(14393, "Windows 10 1607", "2018-04-10", "2019-04-09", "2026-10-13", "", "", 0, "", 9612, "2026-10-13"),
        @(17763, "Windows 10 1809", "2020-11-10", "2021-05-11", "2029-01-09", "", "", 0, "", 9487, "2026-11-10"),
        @(19044, "Windows 10 21H2", "2023-06-13", "2024-06-11", "2027-01-12", "", "2032-01-13", 0, "", 7846, "2026-11-10"),
        @(19045, "Windows 10 22H2", "2025-10-14", "2025-10-14", "", "2027-10-12", "", 6575, "2028-10-10", 7846, "2026-11-10"),
        @(22000, "Windows 11 21H2", "2023-10-10", "2024-10-08", "", "", "", 0, "", 0, ""),
        @(22621, "Windows 11 22H2", "2024-10-08", "2025-10-14", "", "", "", 0, "", 0, ""),
        @(22631, "Windows 11 23H2", "2025-11-11", "2026-11-10", "", "", "", 0, "", 7711, "2026-11-10"),
        @(26100, "Windows 11 24H2", "2026-10-13", "2027-10-12", "2029-10-09", "", "2034-10-10", 0, "", 9911, "2026-11-10"),
        @(26200, "Windows 11 25H2", "2027-10-12", "2028-10-10", "", "", "", 0, "", 9911, "2026-11-10"),
        @(26300, "Windows 11 26H2", "2028-10-10", "2029-10-09", "", "", "", 0, "", 9911, "2026-11-10"),
        @(28000, "Windows 11 26H1", "2028-03-14", "2029-03-13", "", "", "", 0, "", 3501, "2026-11-10")
    )

    # Objetos (e não hashtables): a conferência de ConvertFrom-WinForgeCatalogDocument vale para eles.
    return [PSCustomObject]@{
        Format           = "WinForge.Catalog"
        Version          = 1
        Updated          = "2026-12-26"
        Essentials       = @($essentials | ForEach-Object { [PSCustomObject]@{ Categoria = $_[0]; Nome = $_[1]; Id = $_[2]; Descricao = $_[3] } })
        WindowsLifecycle = @($lifecycle | ForEach-Object { [PSCustomObject]@{ Build = $_[0]; Name = $_[1]; HomeEnd = $_[2]; EnterpriseEnd = $_[3]; LtscEnd = $_[4]; EsuEnd = $_[5]; IotLtscEnd = $_[6]; EsuFirstRevision = $_[7]; EsuOrgEnd = $_[8]; UpdateRevision = $_[9]; UpdateDate = $_[10] } })
    }
}


# ---------------------------------------------------------------------------
# Conferência e leitura
# ---------------------------------------------------------------------------


function Test-WinForgeCatalogDate {
    <#
    "2026-10-30" (ou vazio, quando -AllowEmpty). Outra forma de data seria lida de jeitos diferentes conforme o idioma. As
    datas de suporte ficam entre 2015 (o Windows 10) e 2045: "1900-01-01" ou "9999-12-31" num catálogo publicado por
    engano marcariam todo Windows como sem suporte (ou com suporte para sempre).
    #>
    param (
        [AllowEmptyString()][string]$Text,
        [switch]$AllowEmpty
    )

    if ([string]::IsNullOrEmpty($Text)) { return [bool]$AllowEmpty }
    if ($Text -notmatch '^[0-9]{4}-[0-9]{2}-[0-9]{2}$') { return $false }

    $parsed = [datetime]::MinValue

    if (-not [datetime]::TryParseExact($Text, "yyyy-MM-dd", [System.Globalization.CultureInfo]::InvariantCulture, [System.Globalization.DateTimeStyles]::None, [ref]$parsed)) { return $false }

    return ($parsed.Year -ge 2015 -and $parsed.Year -le 2045)
}


function ConvertFrom-WinForgeCatalogDocument {
    <#
    Confere e normaliza o catálogo embutido. Devolve $null quando qualquer parte está fora do formato. Os IDs do winget
    só podem ter letras, números e . + _ -, e os textos não podem ser vazios nem longos demais.
    #>
    param (
        $Document
    )

    if ($null -eq $Document) { return $null }
    if ([string](Get-WinForgeJsonValue -Object $Document -Name "Format" -Default "") -ne "WinForge.Catalog") { return $null }
    if ([string](Get-WinForgeJsonValue -Object $Document -Name "Version" -Default "") -ne "1") { return $null }

    $updated = [string](Get-WinForgeJsonValue -Object $Document -Name "Updated" -Default "")
    if (-not (Test-WinForgeCatalogDate -Text $updated)) { return $null }

    $essentials = @()

    foreach ($entry in @(Get-WinForgeJsonValue -Object $Document -Name "Essentials" -Default @())) {
        $item = [PSCustomObject]@{
            Categoria = [string](Get-WinForgeJsonValue -Object $entry -Name "Categoria" -Default "")
            Nome      = [string](Get-WinForgeJsonValue -Object $entry -Name "Nome" -Default "")
            Id        = [string](Get-WinForgeJsonValue -Object $entry -Name "Id" -Default "")
            Descricao = [string](Get-WinForgeJsonValue -Object $entry -Name "Descricao" -Default "")
        }

        # Caracteres de controle (quebra de linha, ESC) deixariam um texto desenhar linhas falsas no console
        # ("[OK] Tudo certo") ou mexer na tela; nenhum nome ou descrição de verdade tem isso.
        foreach ($text in @($item.Categoria, $item.Nome, $item.Descricao)) {
            if ([string]::IsNullOrWhiteSpace($text) -or $text.Length -gt 120 -or $text -match '[\x00-\x1f\x7f]') { return $null }
        }

        if ($item.Id -notmatch '^[A-Za-z0-9][A-Za-z0-9.+_-]{1,99}$') { return $null }

        $essentials += $item
    }

    if ($essentials.Count -eq 0 -or @($essentials | Group-Object -Property Id | Where-Object { $_.Count -gt 1 }).Count -gt 0) { return $null }

    $lifecycle = @()

    foreach ($entry in @(Get-WinForgeJsonValue -Object $Document -Name "WindowsLifecycle" -Default @())) {
        $build = [string](Get-WinForgeJsonValue -Object $entry -Name "Build" -Default "")
        $name = [string](Get-WinForgeJsonValue -Object $entry -Name "Name" -Default "")

        if ($build -notmatch '^[0-9]{4,6}$' -or [string]::IsNullOrWhiteSpace($name) -or $name.Length -gt 60 -or $name -match '[\x00-\x1f\x7f]') { return $null }

        # IotLtscEnd, EsuFirstRevision e EsuOrgEnd vieram depois: sem eles, vale "mesmo prazo do LTSC" e "não se sabe
        # qual atualização é só do ESU".
        $esuFirst = [string](Get-WinForgeJsonValue -Object $entry -Name "EsuFirstRevision" -Default "")
        if ($esuFirst -notmatch '^[0-9]{0,6}$') { return $null }

        # UpdateRevision e UpdateDate podem faltar; sem eles, não se confere o atraso das atualizações.
        $updateRevision = [string](Get-WinForgeJsonValue -Object $entry -Name "UpdateRevision" -Default "")
        if ($updateRevision -notmatch '^[0-9]{0,6}$') { return $null }

        $item = [PSCustomObject]@{
            Build            = [int]$build
            Name             = $name
            HomeEnd          = [string](Get-WinForgeJsonValue -Object $entry -Name "HomeEnd" -Default "")
            EnterpriseEnd    = [string](Get-WinForgeJsonValue -Object $entry -Name "EnterpriseEnd" -Default "")
            LtscEnd          = [string](Get-WinForgeJsonValue -Object $entry -Name "LtscEnd" -Default "")
            EsuEnd           = [string](Get-WinForgeJsonValue -Object $entry -Name "EsuEnd" -Default "")
            IotLtscEnd       = [string](Get-WinForgeJsonValue -Object $entry -Name "IotLtscEnd" -Default "")
            EsuFirstRevision = $(if ($esuFirst) { [int]$esuFirst } else { 0 })
            EsuOrgEnd        = [string](Get-WinForgeJsonValue -Object $entry -Name "EsuOrgEnd" -Default "")
            UpdateRevision   = $(if ($updateRevision) { [int]$updateRevision } else { 0 })
            UpdateDate       = [string](Get-WinForgeJsonValue -Object $entry -Name "UpdateDate" -Default "")
        }

        if (-not (Test-WinForgeCatalogDate -Text $item.HomeEnd) -or -not (Test-WinForgeCatalogDate -Text $item.EnterpriseEnd)) { return $null }
        if (-not (Test-WinForgeCatalogDate -Text $item.LtscEnd -AllowEmpty) -or -not (Test-WinForgeCatalogDate -Text $item.EsuEnd -AllowEmpty)) { return $null }
        if (-not (Test-WinForgeCatalogDate -Text $item.IotLtscEnd -AllowEmpty) -or -not (Test-WinForgeCatalogDate -Text $item.EsuOrgEnd -AllowEmpty)) { return $null }
        if (-not (Test-WinForgeCatalogDate -Text $item.UpdateDate -AllowEmpty)) { return $null }

        # O suporte das edições Enterprise e Education nunca acaba antes do das Home e Pro.
        if ([string]::CompareOrdinal($item.EnterpriseEnd, $item.HomeEnd) -lt 0) { return $null }

        $lifecycle += $item
    }

    if ($lifecycle.Count -eq 0 -or @($lifecycle | Group-Object -Property Build | Where-Object { $_.Count -gt 1 }).Count -gt 0) { return $null }

    return [PSCustomObject]@{
        Updated          = $updated
        Essentials       = @($essentials)
        WindowsLifecycle = @($lifecycle | Sort-Object -Property Build)
        Source           = ""
    }
}


function Get-WinForgeCatalog {
    <#
    O catálogo em uso: sempre o embutido (Source = "embutido"). Não acessa a internet nem lê cópia
    guardada. Catálogos por perfil (lote 8): os programas essenciais vêm filtrados pela classe do
    núcleo (Get-WinForgeCatalogItemPolicy) — no Casa e no Servidor, ferramenta de programador,
    servidor ou admin não é oferecida; no Tecnico, vem com o aviso reforçado (Class/Warning em cada
    item). -IncludeRestricted devolve a lista inteira, para a tela dizer quantos ficaram de fora e
    para os testes; quem instala confere de novo na trava do núcleo.
    #>
    param ([switch]$IncludeRestricted)

    $builtIn = ConvertFrom-WinForgeCatalogDocument -Document (Get-WinForgeBuiltInCatalog)
    $builtIn.Source = "embutido"

    $essentials = @(
        foreach ($entry in @($builtIn.Essentials)) {
            $policy = Get-WinForgeCatalogItemPolicy -Kind Program -Id ([string]$entry.Id) -Category ([string]$entry.Categoria)
            $entry | Add-Member -NotePropertyName Class -NotePropertyValue $policy.Class -Force
            $entry | Add-Member -NotePropertyName Warning -NotePropertyValue $policy.Warning -Force

            if ($IncludeRestricted -or (Test-WinForgeCatalogItemOffered -Kind Program -Id ([string]$entry.Id) -Category ([string]$entry.Categoria) -Action "Install")) { $entry }
        }
    )
    $builtIn.Essentials = $essentials

    return $builtIn
}



Export-ModuleMember -Function *
