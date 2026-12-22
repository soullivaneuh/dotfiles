# Bootstrap a fresh Windows machine: the counterpart of setup.sh (everything comes in one pack, the per-tool steps are in
# os/windows/<tool>/). From a clone in WSL, run it as \\wsl$\<distribution>\... or with `powershell -ExecutionPolicy Bypass -File`:
# see AGENTS.md.
# Needed by deploy.ps1 (symlinks): stop before anything is installed.
#Requires -RunAsAdministrator
# The personal (non-professional) software is in os/windows/personal.ps1, installed only after a confirmation:
#   setup.ps1               asks (default: no; no question, so no install, when the session is not interactive)
#   setup.ps1 -Personal     installs it without asking
#   setup.ps1 -NoPersonal   skips it without asking
param(
  [switch]$Personal,
  [switch]$NoPersonal
)
Set-StrictMode -Version latest
if ($Personal -and $NoPersonal) { throw '-Personal and -NoPersonal exclude each other' }
. (Join-Path $PSScriptRoot 'os\windows\setup-lib.ps1')
$global:SetupFailures = @()

# WSL first: the dot files are linked to the clone this script is run from, which must be the permanent one, in WSL. From
# anywhere else, only install WSL, then stop.
if ($PSScriptRoot -notmatch '^\\\\wsl(\.localhost|\$)\\[^\\]+\\home\\[^\\]+') {
  Invoke-SetupStep 'WSL' { & (Join-Path $PSScriptRoot 'os\windows\wsl\setup.ps1') }
  if ($global:SetupFailures.Count) { exit 1 }
  Write-Host "`nStopped: this copy of the dotfiles is not in WSL. Once they are cloned there, continue with the setup.ps1 of that clone, as administrator (see the README)." -ForegroundColor Yellow
  exit 0
}
# Asked first, so that the rest runs without waiting for an answer.
$installPersonal = [bool]$Personal
if (-not $Personal -and -not $NoPersonal) {
  try {
    $installPersonal = $Host.UI.PromptForChoice('Personal software', 'Install the personal (non-professional) software too, such as the game platforms?', @('&Yes', '&No'), 1) -eq 0
  } catch {
    Write-Host 'Not an interactive session: personal software skipped (use -Personal to install it).'
  }
}
# Without winget, nothing can be installed: stop now.
if (-not (Get-Command winget -ErrorAction SilentlyContinue)) { throw 'winget is required (App Installer, from the Microsoft Store)' }

# Packages
Install-WingetPackage Microsoft.PowerToys
Install-WingetPackage Microsoft.Sysinternals.ProcessMonitor

## Development
Install-WingetPackage GitHub.cli
Install-WingetPackage Git.Git
### git-extras (git brv...), installed into Git for Windows by its own script
Invoke-SetupStep 'git-extras' { & (Join-Path $PSScriptRoot 'os\windows\git-extras\setup.ps1') }
### Python
# For all users (Program Files), with its folders put in front of the machine PATH: the Microsoft Store aliases python.exe
# and python3.exe (WindowsApps, also in the machine PATH) would otherwise come first and open the Store. By default, winget
# installs it for the user only, and its folders land after WindowsApps. Needs this elevated session.
Install-WingetPackage Python.Python.3.13 @('--custom', 'InstallAllUsers=1 PrependPath=1')
### HTTPie CLI (http, and the https alias), through pip: the winget package is only the desktop application
Invoke-SetupStep 'HTTPie' { & (Join-Path $PSScriptRoot 'os\windows\httpie\setup.ps1') }

### Docker Desktop, also used from WSL
# The winget package accepts its terms (--accept-license): see the README for the paid subscription.
Install-WingetPackage Docker.DockerDesktop
Invoke-SetupStep 'Docker Desktop start' { & (Join-Path $PSScriptRoot 'os\windows\docker\setup.ps1') }

### Claude Code
# @see https://code.claude.com/docs/en/setup
# In its own process: the installer calls exit on failure, which would end this script.
Invoke-SetupStep 'Claude Code' {
  $global:LASTEXITCODE = 0
  powershell -NoProfile -ExecutionPolicy Bypass -Command 'irm https://claude.ai/install.ps1 | iex'
  if ($global:LASTEXITCODE -ne 0) { throw "installer failed (exit code $global:LASTEXITCODE)" }
}
# The installer puts claude.exe in ~\.local\bin, which is not in the PATH by default.
Invoke-SetupStep 'Claude Code PATH' {
  $localBin = Join-Path $env:USERPROFILE '.local\bin'
  $userPath = [Environment]::GetEnvironmentVariable('Path', 'User')
  if (($userPath -split ';') -notcontains $localBin) {
    [Environment]::SetEnvironmentVariable('Path', "$userPath;$localBin", 'User')
  }
  if (($env:Path -split ';') -notcontains $localBin) {
    $env:Path = "$env:Path;$localBin"
  }
}

## Windows Terminal (WSL terminal)
# Its settings, with a Gruvbox dark scheme (Windows Terminal has no built-in one), are in the dotfiles
# (home/windows) and linked by deploy.ps1.
Install-WingetPackage Microsoft.WindowsTerminal

## Visual Studio Code
Install-WingetPackage Microsoft.VisualStudioCode
# Gruvbox theme: the extension is installed here, and the theme ("Gruvbox Dark Medium") is selected in the user settings,
# which are kept by Settings Sync (not in the dotfiles). The installer adds code to the PATH: refresh that of this session.
$env:Path = [Environment]::GetEnvironmentVariable('Path', 'Machine') + ';' + [Environment]::GetEnvironmentVariable('Path', 'User')
Invoke-SetupStep 'VS Code Gruvbox extension' {
  $global:LASTEXITCODE = 0
  code --install-extension jdinhlife.gruvbox
  if ($global:LASTEXITCODE -ne 0) { throw "install failed (exit code $global:LASTEXITCODE)" }
}

## Dot files (home/common and home/windows), see deploy.ps1
# deploy.ps1 needs git, just installed: refresh the PATH of this session.
$env:Path = [Environment]::GetEnvironmentVariable('Path', 'Machine') + ';' + [Environment]::GetEnvironmentVariable('Path', 'User')
Invoke-SetupStep 'deploy.ps1' {
  $global:LASTEXITCODE = 0
  & (Join-Path $PSScriptRoot 'deploy.ps1')
  if ($global:LASTEXITCODE -ne 0) { throw "failed (exit code $global:LASTEXITCODE)" }
}

## Theme: dark mode and Gruvbox accent (HKCU only, no admin needed)
Invoke-SetupStep 'Windows theme' {
  # Gruvbox bright orange #d65d0e. Registry colors: ABGR DWORDs (0xFF, blue, green, red) for the accent keys,
  # 0xC4 (alpha) then RGB for the DWM colorization keys.
  # Windows rebuilds the accent from AccentPalette (7 shades, light to dark, as RGB0 bytes + a legacy 8th color), and
  # overwrites the other keys with the default blue if it does not match: write the palette too.
  $accentPalette = 'efbe9f00e69e6e00de7d3e00d65d0e00b64f0c00803808004b210500f7630c00'
  $paletteBytes = [byte[]]($accentPalette -split '(?<=\G..)(?=.)' | ForEach-Object { [Convert]::ToByte($_, 16) })
  # New-Item -Force on an existing key empties it (lost values): create the keys only when missing.
  $personalize = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize'
  if (-not (Test-Path $personalize)) { New-Item -Path $personalize -Force | Out-Null }
  Set-ItemProperty -Path $personalize -Name AppsUseLightTheme -Type DWord -Value 0
  Set-ItemProperty -Path $personalize -Name SystemUsesLightTheme -Type DWord -Value 0
  # Keep the Start menu and the taskbar neutral (no accent tint): Gruvbox backgrounds come with Windhawk.
  Set-ItemProperty -Path $personalize -Name ColorPrevalence -Type DWord -Value 0
  $dwm = 'HKCU:\Software\Microsoft\Windows\DWM'
  if (-not (Test-Path $dwm)) { New-Item -Path $dwm -Force | Out-Null }
  Set-ItemProperty -Path $dwm -Name ColorPrevalence -Type DWord -Value 0
  Set-ItemProperty -Path $dwm -Name AccentColor -Type DWord -Value ([int]0xFF0E5DD6)
  Set-ItemProperty -Path $dwm -Name ColorizationColor -Type DWord -Value ([int]0xC4D65D0E)
  Set-ItemProperty -Path $dwm -Name ColorizationAfterglow -Type DWord -Value ([int]0xC4D65D0E)
  $explorerAccent = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Accent'
  if (-not (Test-Path $explorerAccent)) { New-Item -Path $explorerAccent -Force | Out-Null }
  Set-ItemProperty -Path $explorerAccent -Name AccentPalette -Type Binary -Value $paletteBytes
  Set-ItemProperty -Path $explorerAccent -Name AccentColorMenu -Type DWord -Value ([int]0xFF0E5DD6)
  Set-ItemProperty -Path $explorerAccent -Name StartColorMenu -Type DWord -Value ([int]0xFF0C4FB6)
  # Tell the running apps (Explorer, Chrome...) that the colors changed, so no sign out is needed.
  if (-not ('Win32.Native' -as [type])) {
    Add-Type -Namespace Win32 -Name Native -MemberDefinition '[DllImport("user32.dll", CharSet = CharSet.Auto)] public static extern IntPtr SendMessageTimeout(IntPtr hWnd, uint Msg, UIntPtr wParam, string lParam, uint flags, uint timeout, out UIntPtr result);'
  }
  $broadcastResult = [UIntPtr]::Zero
  [Win32.Native]::SendMessageTimeout([IntPtr]0xFFFF, 0x1A, [UIntPtr]::Zero, 'ImmersiveColorSet', 2, 5000, [ref]$broadcastResult) | Out-Null
  # The taskbar (tray flyouts included) and the Start menu keep the previous tint in cache until Explorer restarts.
  # Windows starts it again by itself, and the Start menu with it. Open File Explorer windows are closed.
  Stop-Process -Name explorer -Force -ErrorAction SilentlyContinue
}

## Personal software (game platforms...), only when confirmed at the start
if ($installPersonal) { Invoke-SetupStep 'Personal software' { & (Join-Path $PSScriptRoot 'os\windows\personal.ps1') } }

## Web browsers
Install-WingetPackage Google.Chrome
### Chrome: Gruvbox theme
# Installed by a policy (the user part of the registry, no admin needed): Chrome fetches the theme "gruvbox theme" from the
# Chrome Web Store and applies it. normal_installed keeps it removable (force_installed would lock the theme).
# Chrome then shows "managed by your organization" in its menu. Check chrome://policy: when it does not list this policy
# (a Chrome managed by a company can ignore it), install the theme by hand:
# https://chromewebstore.google.com/detail/gruvbox-theme/ihennfdbghdiflogeancnalflhgmanop
Invoke-SetupStep 'Chrome theme' {
  $chromeThemeId = 'ihennfdbghdiflogeancnalflhgmanop'
  $chromePolicies = 'HKCU:\Software\Policies\Google\Chrome'
  if (-not (Test-Path -LiteralPath $chromePolicies)) { New-Item -Path $chromePolicies -Force | Out-Null }
  $chromeExtensionSettings = @{ $chromeThemeId = @{ installation_mode = 'normal_installed'; update_url = 'https://clients2.google.com/service/update2/crx' } }
  Set-ItemProperty -LiteralPath $chromePolicies -Name ExtensionSettings -Type String -Value (ConvertTo-Json $chromeExtensionSettings -Compress)
}
Install-WingetPackage Mozilla.Firefox
### Firefox: Gruvbox theme
# Installed by a policy (the user part of the registry, no admin needed): Firefox fetches the theme "Gruvbox Dark Theme"
# from addons.mozilla.org at its next start and, as for any theme installed by policy, makes it the active one.
# normal_installed keeps the theme removable. Firefox then shows "managed by your organization" in its menu.
# It has no effect when the machine already has an ExtensionSettings policy (a Firefox managed by a company): machine
# policies win and are not merged with this one. Then install the theme by hand (check about:policies):
# https://addons.mozilla.org/firefox/addon/gruvbox-dark-theme/
Invoke-SetupStep 'Firefox theme' {
  $firefoxThemeId = '{eb8c4a94-e603-49ef-8e81-73d3c4cc04ff}'
  $firefoxTheme = "HKCU:\Software\Policies\Mozilla\Firefox\ExtensionSettings\$firefoxThemeId"
  # New-Item -Force on an existing key empties it: create the key only when missing.
  if (-not (Test-Path -LiteralPath $firefoxTheme)) { New-Item -Path $firefoxTheme -Force | Out-Null }
  Set-ItemProperty -LiteralPath $firefoxTheme -Name installation_mode -Type String -Value 'normal_installed'
  Set-ItemProperty -LiteralPath $firefoxTheme -Name install_url -Type String -Value "https://addons.mozilla.org/firefox/downloads/latest/$firefoxThemeId/latest.xpi"
}
# TODO: Ensure default browser configuration (procmon -> registry set ?)
# -> https://www.tenforums.com/performance-maintenance/124376-settings-using-powershell-cmd-2.html

## Notepad++
Install-WingetPackage Notepad++.Notepad++
### Notepad++: Gruvbox theme
# The Markdown language definitions (userDefineLangs, light and dark mode) have Gruvbox colors: they are in the dotfiles
# (home/windows) and linked by deploy.ps1. Without them, Notepad++ uses its own Markdown colors (dark blue on light).
# "Gruvbox dark medium" of William J. Burton's port (GPL v3, https://github.com/wburton95/Notepadpp-Gruvbox-Port): downloaded at
# a pinned commit (SHA256 checked) into the themes of the user, then selected in config.xml (DarkMode).
Invoke-SetupStep 'Notepad++ theme' {
  $nppDir = Join-Path $env:APPDATA 'Notepad++'
  $nppThemeFile = Join-Path $nppDir 'themes\Gruvbox dark medium.xml'
  $nppThemeUrl = 'https://raw.githubusercontent.com/wburton95/Notepadpp-Gruvbox-Port/d657226673cf2f83dafcec6c684c6e80e428cefe/themes/Gruvbox%20dark%20medium.xml'
  $nppThemeSha256 = 'dab247f95ac24667a166e0ba73a0389c38e54dc9104386bf13f95f7c2db7699e'
  if (-not (Test-Path -LiteralPath (Split-Path $nppThemeFile))) { New-Item -ItemType Directory -Path (Split-Path $nppThemeFile) | Out-Null }
  $nppThemeTemp = Join-Path ([IO.Path]::GetTempPath()) 'npp-gruvbox-dark-medium.xml'
  Invoke-WebRequest -UseBasicParsing -Uri $nppThemeUrl -OutFile $nppThemeTemp
  if ((Get-FileHash -LiteralPath $nppThemeTemp -Algorithm SHA256).Hash -ne $nppThemeSha256) {
    Remove-Item -LiteralPath $nppThemeTemp
    throw 'SHA256 mismatch'
  }
  Move-Item -LiteralPath $nppThemeTemp -Destination $nppThemeFile -Force
  # Notepad++ (8.9) takes its theme from the DarkMode element of config.xml: dark mode on, with the file name of the theme in
  # themes\ as darkThemeName. It rewrites config.xml when it exits, and creates it at its first run: edit it only when
  # Notepad++ is not running and the file exists. Otherwise: Settings > Style Configurator, "Gruvbox dark medium".
  $nppConfig = Join-Path $nppDir 'config.xml'
  if ((Get-Process -Name notepad++ -ErrorAction SilentlyContinue) -or -not (Test-Path -LiteralPath $nppConfig)) {
    Write-Warning 'Notepad++ is running or was never started: select "Gruvbox dark medium" in Settings > Style Configurator.'
  } else {
    $nppXml = New-Object System.Xml.XmlDocument
    $nppXml.PreserveWhitespace = $true
    $nppXml.Load($nppConfig)
    $nppGuiConfigs = $nppXml.SelectSingleNode('/NotepadPlus/GUIConfigs')
    $nppDarkMode = $nppGuiConfigs.SelectSingleNode('GUIConfig[@name="DarkMode"]')
    if (-not $nppDarkMode) {
      $nppDarkMode = $nppXml.CreateElement('GUIConfig')
      $nppDarkMode.SetAttribute('name', 'DarkMode')
      $nppGuiConfigs.AppendChild($nppDarkMode) | Out-Null
    }
    $nppDarkMode.SetAttribute('enable', 'yes')
    $nppDarkMode.SetAttribute('darkThemeName', (Split-Path $nppThemeFile -Leaf))
    # Without a BOM, like the file written by Notepad++.
    $nppWriterSettings = New-Object System.Xml.XmlWriterSettings
    $nppWriterSettings.Encoding = New-Object System.Text.UTF8Encoding($false)
    $nppWriter = [System.Xml.XmlWriter]::Create($nppConfig, $nppWriterSettings)
    try { $nppXml.Save($nppWriter) } finally { $nppWriter.Close() }
  }
}

if ($global:SetupFailures.Count) {
  Write-Host "`nFailed:" -ForegroundColor Red
  $global:SetupFailures | ForEach-Object { Write-Host "  - $_" -ForegroundColor Red }
  exit 1
}
# Explicit: $LASTEXITCODE would otherwise keep that of the last native command (winget: not 0 when there is nothing to do).
exit 0
