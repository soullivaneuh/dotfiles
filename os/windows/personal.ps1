# Personal (non-professional) software of the Windows machine. Called by setup.ps1 once the user agreed
# (-Personal, or the answer to its question): it does not ask anything itself.

## Game platforms
. (Join-Path $PSScriptRoot 'setup-lib.ps1')
Install-WingetPackage EpicGames.EpicGamesLauncher
Install-WingetPackage Valve.Steam
