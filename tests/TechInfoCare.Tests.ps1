# SPDX-License-Identifier: GPL-3.0-only
# Pester 5 tests run by .github/workflows/ci.yml. Locally: Invoke-Pester -Path tests
# What needs Windows PowerShell 5.1 and the real WPF is in TechInfoCare.Windows.ps1.

BeforeAll {
    $root = Split-Path -Parent $PSScriptRoot

    # The messages of a .po or .pot file (msgid = msgstr), with the continuation lines joined, as written in the file.
    # The header (empty msgid) stays out. A msgid that appears twice (msgctxt) is empty when either one is.
    function Get-PoMessages([string]$Path) {
        $messages = New-Object 'System.Collections.Generic.Dictionary[string,string]' ([System.StringComparer]::Ordinal)
        $id = ''
        $text = ''
        $part = ''

        foreach ($line in @([System.IO.File]::ReadAllLines($Path, [System.Text.Encoding]::UTF8)) + 'msgid ""') {
            if ($line -match '^msgid "(.*)"$') {
                $next = $Matches[1]
                if ($id -and (-not $messages.ContainsKey($id) -or -not $text)) { $messages[$id] = $text }
                $id = $next
                $text = ''
                $part = 'id'
            } elseif ($line -match '^msgstr "(.*)"$') {
                $text = $Matches[1]
                $part = 'text'
            } elseif ($line -match '^"(.*)"$') {
                if ($part -eq 'id') { $id += $Matches[1] } elseif ($part -eq 'text') { $text += $Matches[1] }
            } else {
                $part = ''
            }
        }

        return , $messages
    }

    # The {0}, {1}... of a text, in order. A translation with other ones would lose a number or a name.
    function Get-Placeholders([string]$Text) {
        return (@([regex]::Matches($Text, '\{\d+\}') | ForEach-Object { $_.Value } | Sort-Object -Unique) -join ' ')
    }

    # The functions of a script, by the parser.
    function Get-FunctionNames([string]$Path) {
        $ast = [System.Management.Automation.Language.Parser]::ParseFile($Path, [ref]$null, [ref]$null)
        $isFunction = { param ($node) $node -is [System.Management.Automation.Language.FunctionDefinitionAst] }
        return @($ast.EndBlock.Statements | Where-Object { & $isFunction $_ } | ForEach-Object { $_.Name })
    }

    # Every script that goes to the PC: the entry points, the modules and the parts of the window.
    $manifest = Import-PowerShellDataFile -LiteralPath (Join-Path $root 'modules/Modules.psd1')
    $scripts = @(Get-ChildItem -LiteralPath $root -Filter 'TechInfoCare.*.ps1' -File) +
        @(Get-ChildItem -LiteralPath (Join-Path $root 'modules') -Filter '*.psm1' -File) +
        @(Get-ChildItem -LiteralPath (Join-Path $root 'gui') -Filter '*.ps1' -File)
}

Describe 'Translations' {
    It 'lang/<Language>.po has every text from tools/TechInfoCare.pot' -ForEach @(
        @{ Language = 'en' }
        @{ Language = 'es' }
    ) {
        $template = Get-PoMessages (Join-Path $root 'tools/TechInfoCare.pot')
        $translation = Get-PoMessages (Join-Path $root "lang/$Language.po")
        $missing = @($template.Keys | Where-Object { -not $translation.ContainsKey($_) })

        $template.Count | Should -BeGreaterThan 0
        $missing.Count | Should -Be 0 -Because ("these texts are missing: " + (($missing | Select-Object -First 5) -join ' | '))
    }

    It 'lang/<Language>.po has no empty translation' -ForEach @(
        @{ Language = 'en' }
        @{ Language = 'es' }
    ) {
        $translation = Get-PoMessages (Join-Path $root "lang/$Language.po")
        $empty = @($translation.Keys | Where-Object { -not $translation[$_] })

        $empty.Count | Should -Be 0 -Because ("these texts have no translation: " + (($empty | Select-Object -First 5) -join ' | '))
    }

    It 'lang/<Language>.po keeps the {0}, {1}... of every text' -ForEach @(
        @{ Language = 'en' }
        @{ Language = 'es' }
    ) {
        $translation = Get-PoMessages (Join-Path $root "lang/$Language.po")
        $wrong = @($translation.Keys | Where-Object { (Get-Placeholders $_) -ne (Get-Placeholders $translation[$_]) })

        $wrong.Count | Should -Be 0 -Because ("these translations have other placeholders: " + (($wrong | Select-Object -First 5) -join ' | '))
    }
}

Describe 'Scripts' {
    It 'modules/Modules.psd1 lists every module, and only them' {
        $listed = @(@($manifest.Common) + @($manifest.Console) + @($manifest.Gui) + @($manifest.Setup) | Sort-Object -Unique)
        $found = @(Get-ChildItem -LiteralPath (Join-Path $root 'modules') -Filter '*.psm1' -File | ForEach-Object { $_.BaseName } | Sort-Object)

        ($listed -join ' ') | Should -Be ($found -join ' ')
    }

    It 'modules/Modules.psd1 lists every part of the window, and only them' {
        $listed = @($manifest.Window | ForEach-Object { "MainWindow.$_.ps1" } | Sort-Object)
        $found = @(Get-ChildItem -LiteralPath (Join-Path $root 'gui') -Filter '*.ps1' -File | ForEach-Object { $_.Name } | Sort-Object)

        $found.Count | Should -BeGreaterThan 0
        ($listed -join ' ') | Should -Be ($found -join ' ')
    }

    It 'a part of the window only defines functions' {
        # What runs when the window opens stays in TechInfoCare.Gui.ps1, where the order can be read.
        $loose = @(foreach ($file in $scripts | Where-Object { $_.Directory.Name -eq 'gui' }) {
                $ast = [System.Management.Automation.Language.Parser]::ParseFile($file.FullName, [ref]$null, [ref]$null)
                $ast.EndBlock.Statements | Where-Object { $_ -isnot [System.Management.Automation.Language.FunctionDefinitionAst] } | ForEach-Object { "$($file.Name):$($_.Extent.StartLineNumber)" }
            })

        $loose.Count | Should -Be 0 -Because ("these lines run on load: " + ($loose -join ' | '))
    }

    It 'no function is defined twice' {
        # Get-WinForgeStartupText and Get-WinForgeStartupProfile are in the console and in the window on purpose: they run when a file may be missing / before the modules load.
        $names = @($scripts | ForEach-Object { Get-FunctionNames $_.FullName } | Where-Object { $_ -notin @('Get-WinForgeStartupText', 'Get-WinForgeStartupProfile') })
        $repeated = @($names | Group-Object | Where-Object { $_.Count -gt 1 } | ForEach-Object { $_.Name })

        $names.Count | Should -BeGreaterThan 1000
        $repeated.Count | Should -Be 0 -Because ("these are defined twice: " + ($repeated -join ' | '))
    }

    It 'every item of the navigation runs a function that exists' {
        $names = @($scripts | ForEach-Object { Get-FunctionNames $_.FullName })
        $source = [System.IO.File]::ReadAllText((Join-Path $root 'modules/Navigation.psm1'))
        $commands = @([regex]::Matches($source, "-Command ['`"]([A-Za-z]+-WinForge\w+)['`"]") | ForEach-Object { $_.Groups[1].Value } | Sort-Object -Unique)
        $lost = @($commands | Where-Object { $names -notcontains $_ })

        $commands.Count | Should -BeGreaterThan 50
        $lost.Count | Should -Be 0 -Because ("these functions do not exist: " + ($lost -join ' | '))
    }

    It 'every element the window looks for is in gui/MainWindow.xaml' {
        $source = [System.IO.File]::ReadAllText((Join-Path $root 'TechInfoCare.Gui.ps1'))
        $wanted = @([regex]::Matches($source, 'FindName\("(\w+)"\)') | ForEach-Object { $_.Groups[1].Value } | Sort-Object -Unique)
        $xaml = [System.IO.File]::ReadAllText((Join-Path $root 'gui/MainWindow.xaml'))
        $names = @([regex]::Matches($xaml, 'x:Name="(\w+)"') | ForEach-Object { $_.Groups[1].Value })
        $lost = @($wanted | Where-Object { $names -notcontains $_ })

        $wanted.Count | Should -BeGreaterThan 50
        $lost.Count | Should -Be 0 -Because ("these elements do not exist: " + ($lost -join ' | '))
    }

    It 'every script is UTF-8 with BOM and has the license header' {
        # Without the BOM, Windows PowerShell 5.1 reads the accents wrong.
        $wrong = @(foreach ($file in $scripts) {
                $bytes = [System.IO.File]::ReadAllBytes($file.FullName)
                $bom = ($bytes.Length -gt 3 -and $bytes[0] -eq 0xEF -and $bytes[1] -eq 0xBB -and $bytes[2] -eq 0xBF)
                if (-not $bom -or [System.IO.File]::ReadAllText($file.FullName) -notmatch '^# SPDX-License-Identifier: GPL-3\.0-only') { $file.Name }
            })

        $wrong.Count | Should -Be 0 -Because ("these files are wrong: " + ($wrong -join ' | '))
    }
}

Describe 'Package' {
    It 'TechInfoCare.zip has what TechInfoCare installs, with the right hashes, and nothing else' {
        $path = Join-Path ([System.IO.Path]::GetTempPath()) "TechInfoCare-test-$PID.zip"

        try {
            [void](& (Join-Path $root 'tools/New-TechInfoCarePackage.ps1') -Destination $path 6> $null)
            Add-Type -AssemblyName System.IO.Compression.FileSystem
            $zip = [System.IO.Compression.ZipFile]::OpenRead($path)

            try {
                $hashes = @{}
                $sums = ''

                foreach ($entry in $zip.Entries) {
                    $stream = $entry.Open()

                    try {
                        if ($entry.Name -eq 'SHA256SUMS.txt') { $sums = (New-Object System.IO.StreamReader $stream).ReadToEnd() }
                        else { $hashes[$entry.FullName] = [System.BitConverter]::ToString([System.Security.Cryptography.SHA256]::Create().ComputeHash($stream)).Replace('-', '').ToLowerInvariant() }
                    }
                    finally { $stream.Dispose() }
                }
            }
            finally { $zip.Dispose() }
        }
        finally { Remove-Item -LiteralPath $path -Force -ErrorAction SilentlyContinue }

        $expected = @($hashes.Keys | Sort-Object | ForEach-Object { "$($hashes[$_])  $($_.Substring('TechInfoCare/'.Length))" })
        $written = @($sums -split "`r?`n" | Where-Object { $_ } | Sort-Object { $_.Substring(66) })
        $extra = @($hashes.Keys | Where-Object { $_ -notmatch '^TechInfoCare/(modules|gui|lang|assets|brand|brand/logo)/[^/]+$|^TechInfoCare/[^/]+$' })
        $missing = @($scripts | Where-Object { $name = $_.Name; @($hashes.Keys | Where-Object { $_.EndsWith("/$name") }).Count -eq 0 } | ForEach-Object { $_.Name })

        ($written -join "`n") | Should -Be ($expected -join "`n")
        $extra.Count | Should -Be 0 -Because ("these files should not be there: " + ($extra -join ' | '))
        $missing.Count | Should -Be 0 -Because ("these scripts are missing: " + ($missing -join ' | '))
    }
}

Describe 'Catalog' {
    It 'catalog/catalog.json is valid JSON with Format and Version' {
        $catalog = Get-Content -LiteralPath (Join-Path $root 'catalog/catalog.json') -Raw -Encoding UTF8 | ConvertFrom-Json

        $catalog.Format | Should -Be 'WinForge.Catalog'
        $catalog.Version | Should -Not -BeNullOrEmpty
    }
}
