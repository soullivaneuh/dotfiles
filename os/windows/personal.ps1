# Personal (non-professional) software of the Windows machine. Called by os/windows.ps1 once the user agreed
# (-Personal, or the answer to its question): it does not ask anything itself.

## Game platforms
winget install --disable-interactivity --accept-package-agreements --accept-source-agreements --exact --id EpicGames.EpicGamesLauncher
winget install --disable-interactivity --accept-package-agreements --accept-source-agreements --exact --id Valve.Steam
