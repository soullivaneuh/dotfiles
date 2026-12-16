Set-StrictMode -Version latest
# TODO: Exit on failure (set -e like)
# => https://stackoverflow.com/q/9948517
# If not possible, consider using bash script (call winget.exe) with previous manual WSL installation instead?

# Packages
winget install --disable-interactivity --accept-package-agreements --accept-source-agreements --exact --id Microsoft.PowerToys
winget install --disable-interactivity --accept-package-agreements --accept-source-agreements --exact --id Microsoft.Sysinternals.ProcessMonitor

## Development
winget install --disable-interactivity --accept-package-agreements --accept-source-agreements --exact --id GitHub.cli
winget install --disable-interactivity --accept-package-agreements --accept-source-agreements --exact --id Git.Git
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

## Windows Terminal (WSL terminal)
# Its settings, with a Gruvbox dark scheme (Windows Terminal has no built-in one), are in the dotfiles
# (home/windows) and linked by deploy.ps1.
winget install --disable-interactivity --accept-package-agreements --accept-source-agreements --exact --id Microsoft.WindowsTerminal

## Dot files (home/common and home/windows), see deploy.ps1
# deploy.ps1 needs git, just installed: refresh the PATH of this session.
$env:Path = [Environment]::GetEnvironmentVariable('Path', 'Machine') + ';' + [Environment]::GetEnvironmentVariable('Path', 'User')
$LASTEXITCODE = 0
& (Join-Path $PSScriptRoot '..\deploy.ps1')
if ($LASTEXITCODE -ne 0) {
  # Do not go on: the next commands would replace the exit code.
  Write-Error "deploy.ps1 failed (exit code $LASTEXITCODE)"
  exit $LASTEXITCODE
}

## Game platforms
winget install --disable-interactivity --accept-package-agreements --accept-source-agreements --exact --id EpicGames.EpicGamesLauncher
winget install --disable-interactivity --accept-package-agreements --accept-source-agreements --exact --id Valve.Steam

## Web browsers
winget install --disable-interactivity --accept-package-agreements --accept-source-agreements --exact --id Google.Chrome
winget install --disable-interactivity --accept-package-agreements --accept-source-agreements --exact --id Mozilla.Firefox
# TODO: Ensure default browser configuration (procmon -> registry set ?)
# -> https://www.tenforums.com/performance-maintenance/124376-settings-using-powershell-cmd-2.html

# TODO: WSL install
