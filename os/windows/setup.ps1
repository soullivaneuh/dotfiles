Set-StrictMode -Version latest
# TODO: Exit on failure (set -e like)
# => https://stackoverflow.com/q/9948517
# If not possible, consider using bash script (call winget.exe) with previous manual WSL installation instead?

# Packages
winget install --disable-interactivity --accept-package-agreements --accept-source-agreements --exact --id Microsoft.PowerToys
winget install --disable-interactivity --accept-package-agreements --accept-source-agreements --exact --id Microsoft.Sysinternals.ProcessMonitor

## Development
winget install --disable-interactivity --accept-package-agreements --accept-source-agreements --exact --id GitHub.cli
### Claude Code
# @see https://code.claude.com/docs/en/setup
irm https://claude.ai/install.ps1 | iex
# The installer puts claude.exe in ~\.local\bin, which is not in the PATH by default.
$localBin = Join-Path $env:USERPROFILE '.local\bin'
$userPath = [Environment]::GetEnvironmentVariable('Path', 'User')
if (($userPath -split ';') -notcontains $localBin) {
  [Environment]::SetEnvironmentVariable('Path', "$userPath;$localBin", 'User')
}
if (($env:Path -split ';') -notcontains $localBin) {
  $env:Path = "$env:Path;$localBin"
}
# Share settings.json with the dotfiles repo (symlink needs Developer Mode or an elevated shell).
$claudeDir = Join-Path $env:USERPROFILE '.claude'
New-Item -ItemType Directory -Force -Path $claudeDir | Out-Null
$claudeSettings = Join-Path $PSScriptRoot '..\..\.claude\settings.json'
New-Item -ItemType SymbolicLink -Force `
  -Path (Join-Path $claudeDir 'settings.json') `
  -Target $claudeSettings | Out-Null
# Read-only, like deploy.sh does: Claude Code then cannot rewrite the repository when a setting is
# changed from its interface (the change only lasts for the session).
Set-ItemProperty -Path $claudeSettings -Name IsReadOnly -Value $true

## Windows Terminal (WSL terminal), configuration shared with the dotfiles repo
# Gruvbox dark scheme included: Windows Terminal has no built-in Gruvbox.
# @see https://github.com/morhetz/gruvbox
winget install --disable-interactivity --accept-package-agreements --accept-source-agreements --exact --id Microsoft.WindowsTerminal
# Symlink needs Developer Mode or an elevated shell. A real settings.json is moved to settings.json.back.
$wtState = Join-Path $env:LOCALAPPDATA 'Packages\Microsoft.WindowsTerminal_8wekyb3d8bbwe\LocalState'
$wtSettings = Join-Path $wtState 'settings.json'
$wtTarget = (Resolve-Path -ErrorAction Stop (Join-Path $PSScriptRoot 'terminal\settings.json')).Path
New-Item -ItemType Directory -Force -Path $wtState | Out-Null
$wtItem = Get-Item -Force $wtSettings -ErrorAction SilentlyContinue
if ($wtItem -and $wtItem.LinkType -ne 'SymbolicLink') {
  Move-Item -Force $wtSettings "$wtSettings.back"
}
New-Item -ItemType SymbolicLink -Force -Path $wtSettings -Target $wtTarget | Out-Null

## Game platforms
winget install --disable-interactivity --accept-package-agreements --accept-source-agreements --exact --id EpicGames.EpicGamesLauncher
winget install --disable-interactivity --accept-package-agreements --accept-source-agreements --exact --id Valve.Steam

## Web browsers
winget install --disable-interactivity --accept-package-agreements --accept-source-agreements --exact --id Google.Chrome
winget install --disable-interactivity --accept-package-agreements --accept-source-agreements --exact --id Mozilla.Firefox
# TODO: Ensure default browser configuration (procmon -> registry set ?)
# -> https://www.tenforums.com/performance-maintenance/124376-settings-using-powershell-cmd-2.html

# TODO: WSL install
