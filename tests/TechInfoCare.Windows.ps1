# SPDX-License-Identifier: GPL-3.0-only
# What only Windows can check: TechInfoCare on Windows PowerShell 5.1, with its C# compiler and the real WPF.
# Run by .github/workflows/ci.yml. On a PC, with TechInfoCare closed:
#
#   powershell -NoProfile -ExecutionPolicy Bypass -STA -File tests\TechInfoCare.Windows.ps1
#   powershell -NoProfile -ExecutionPolicy Bypass -STA -File tests\TechInfoCare.Windows.ps1 -OpenWindow
#
# The first one loads the modules, the C# blocks, the parts of the window and both XAML files. With -OpenWindow, the window
# opens, goes through every page in light and dark, searches, runs one action that only reads (Version and folders) and
# closes. Nothing on the PC changes: the data folder is a temporary one. Exit code: 0, or 1 when something failed.

#requires -Version 5.1
param ([switch]$OpenWindow)

$root = Split-Path -Parent $PSScriptRoot
$failures = New-Object System.Collections.Generic.List[string]
$InformationPreference = "Continue"
$dataFolder = Join-Path ([System.IO.Path]::GetTempPath()) "TechInfoCare-test-$PID"
[void](New-Item -ItemType Directory -Path $dataFolder -Force)
$env:LOCALAPPDATA = $dataFolder

function Test-Part([string]$Name, [scriptblock]$Check) {
    try {
        [void](. $Check)
        Write-Information "ok    $Name"
    }
    catch {
        $failures.Add("${Name}: $($_.Exception.Message)")
        Write-Information "FAIL  ${Name}: $($_.Exception.Message)"
    }
}

function Test-WindowMarkup([string]$File, [string[]]$Names) {
    # The same steps the window takes before showing: the motion, the texts and the WPF parser.
    $text = Convert-WinForgeXamlMotion -Xaml ([System.IO.File]::ReadAllText((Join-Path $root "gui\$File"))) -Animate $true
    $markup = [xml](Convert-WinForgeXamlText -Xaml $text)
    $loaded = [System.Windows.Markup.XamlReader]::Load((New-Object System.Xml.XmlNodeReader $markup))
    $missing = @($Names | Where-Object { $null -eq $loaded.FindName($_) })

    if ($Names.Count -eq 0) { throw "no element name to look for" }
    if ($missing.Count -gt 0) { throw "elements not found: $($missing -join ', ')" }
}

Add-Type -AssemblyName PresentationFramework, PresentationCore, WindowsBase

if (-not $OpenWindow) {
    $manifest = Import-PowerShellDataFile -LiteralPath (Join-Path $root "modules\Modules.psd1")

    foreach ($module in @(@($manifest.Common) + @($manifest.Console) + @($manifest.Gui) + @($manifest.Setup) | Select-Object -Unique)) {
        Test-Part "module $module" { Import-Module -Name (Join-Path $root "modules\$module.psm1") -Force -DisableNameChecking -Global -ErrorAction Stop }
    }

    foreach ($part in @($manifest.Window)) {
        Test-Part "window part $part" { . (Join-Path $root "gui\MainWindow.$part.ps1") }
    }

    Test-Part "C#: shell and window" {
        if (-not (Initialize-WinForgeShellInterop)) { throw "it did not compile" }
        if ([WinForge.NativeWindow]::GetMonitors().Count -eq 0) { throw "no monitor was read" }
    }

    Test-Part "C#: host of the actions" {
        Initialize-WinForgeGuiHost
        if ([TechInfoCare.WindowsReading]::GetMemory().Count -ne 2) { throw "the memory was not read" }
        if ([TechInfoCare.WindowsReading]::GetProcesses().Count -eq 0) { throw "the processes were not read" }
    }

    Test-Part "C#: keyboard and mouse settings" { Initialize-WinForgeUserPreferenceNative }
    Test-Part "C#: windows of the programs" { Initialize-WinForgeWindowNative }

    Test-Part "gui\MainWindow.xaml" {
        $script = [System.IO.File]::ReadAllText((Join-Path $root "TechInfoCare.Gui.ps1"))
        Test-WindowMarkup -File "MainWindow.xaml" -Names @([regex]::Matches($script, 'FindName\("(\w+)"\)') | ForEach-Object { $_.Groups[1].Value })
    }

    Test-Part "gui\SetupWindow.xaml" { Test-WindowMarkup -File "SetupWindow.xaml" -Names @("TitleText", "BodyText", "StepsPanel", "PrimaryButton", "CloseButton") }

    Test-Part "every item runs a command that exists" {
        $lost = @(Get-WinForgeNavigation | ForEach-Object { $_.Items } | Where-Object { $_.Kind -eq "Action" -and -not (Get-Command -Name ([string]$_.Command) -ErrorAction SilentlyContinue) })
        if ($lost.Count -gt 0) { throw (@($lost | ForEach-Object { "$($_.Id): $($_.Command)" }) -join ", ") }
    }
}
else {
    $opened = $null

    if ([System.Threading.Mutex]::TryOpenExisting("Local\TechInfoCare.Window.$([Security.Principal.WindowsIdentity]::GetCurrent().User.Value)", [ref]$opened)) {
        $opened.Dispose()
        Write-Information "FAIL  TechInfoCare is open: close it and run this again."
        exit 1
    }

    # The window runs on this thread until it closes; a timer of ours, created before it, walks through it.
    $walk = @{ Steps = $null; Ticks = 0; Waiting = $false; Done = 0 }
    $walkTimer = New-Object System.Windows.Threading.DispatcherTimer
    $walkTimer.Interval = [TimeSpan]::FromMilliseconds(500)
    $walkTimer.Add_Tick({
            $walk.Ticks++

            if ($walk.Ticks -gt 240) {
                $failures.Add("the window did not finish in 2 minutes")
                $script:ForceClose = $true
                $walkTimer.Stop()
                $window.Close()
                return
            }

            if ($null -eq $walk.Steps) {
                # A message box would wait forever for an answer: here it is a failure.
                function script:Show-GuiMessage { $failures.Add("message: $($args -join ' ')"); return "No" }

                $walk.Steps = New-Object System.Collections.Queue

                foreach ($theme in @("Light", "Dark")) {
                    $walk.Steps.Enqueue(@("theme $theme", [scriptblock]::Create("Set-GuiThemePreference -Value '$theme'")))
                    foreach ($id in @("home") + @(Get-WinForgeNavigation | ForEach-Object { [string]$_.Id })) {
                        $walk.Steps.Enqueue(@("page $id, $theme", [scriptblock]::Create("Show-GuiPage -Id '$id'")))
                    }
                }

                $walk.Steps.Enqueue(@("search", { $searchBox.Text = "wifi"; Update-GuiSearch; if ($null -eq $script:SearchFirst) { throw "no result" }; Exit-GuiSearch }))
                $walk.Steps.Enqueue(@("action", { Invoke-GuiNavItem -Item (Get-WinForgeNavItem -Id "app.about"); if (-not $script:Running) { throw "it did not start" }; $walk.Waiting = $true }))
                return
            }

            if ($walk.Waiting) {
                if ($script:Running) { return }

                $walk.Waiting = $false
                if ($null -eq $script:LastRunView -or $script:LastRunView.Level -eq "Bad") { $failures.Add("action: $($script:LastRunView.StatusText)") }
            }

            if ($walk.Steps.Count -eq 0) {
                $walkTimer.Stop()
                $window.Close()
                return
            }

            $step = $walk.Steps.Dequeue()

            Test-Part $step[0] {
                . $step[1]
                $window.UpdateLayout()
                $walk.Done++
            }
        })
    $walkTimer.Start()

    . (Join-Path $root "TechInfoCare.Gui.ps1") -Relaunched

    if ($walk.Done -eq 0) { $failures.Add("the window did not open") }

    # What the window could not draw is written here by the window itself (Add-WinForgeWindowProblem).
    $problems = Join-Path $dataFolder "TechInfoCare\logs\janela.log"
    if (Test-Path -LiteralPath $problems) { foreach ($line in @([System.IO.File]::ReadAllLines($problems))) { $failures.Add("janela.log: $line") } }
}

Remove-Item -LiteralPath $dataFolder -Recurse -Force -ErrorAction SilentlyContinue

Write-Information ""
Write-Information "$(if ($failures.Count -eq 0) { 'Everything passed' } else { "$($failures.Count) failed" }) on Windows PowerShell $($PSVersionTable.PSVersion), $([Environment]::OSVersion.VersionString)."
foreach ($failure in $failures) { Write-Information "  $failure" }

exit $(if ($failures.Count -eq 0) { 0 } else { 1 })
