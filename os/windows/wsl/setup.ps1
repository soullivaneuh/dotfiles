# Installs WSL and the distribution of the dotfiles.
# @see https://learn.microsoft.com/windows/wsl/install
# Also run alone, downloaded and piped to iex, on a fresh machine (see the README): it must not need any other file.
# Idempotent: installs nothing when the distribution is already there, and only prints the next steps.
# What follows is interactive (user and password of the distribution, then sudo and Keybase in setup.sh) and can need a
# restart of Windows first: this script stops there and prints the next steps (see the README).
Set-StrictMode -Version latest
$ErrorActionPreference = 'Stop'

# The default Ubuntu: the latest LTS.
$distribution = 'Ubuntu'

# Read from the registry: the output of `wsl --list` is in UTF-16, and the wsl.exe of a fresh Windows is only an installer.
function Test-Distribution {
  $keys = Get-ChildItem 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Lxss' -ErrorAction SilentlyContinue
  # State 1: installed (other values: installation or removal in progress).
  return [bool]($keys | Where-Object { $_.GetValue('DistributionName') -eq $distribution -and $_.GetValue('State') -eq 1 })
}

if (Test-Distribution) {
  Write-Host "WSL: $distribution is already installed."
} else {
  # --no-launch: the first launch asks for the user to create, then leaves a Linux shell open, which would block setup.ps1.
  $global:LASTEXITCODE = 0
  wsl.exe --install --distribution $distribution --no-launch
  if ($global:LASTEXITCODE -ne 0) { throw "wsl --install failed (exit code $global:LASTEXITCODE)" }
}

# When a Windows component was missing (Virtual Machine Platform), wsl only enables it and exits with 0, without installing
# the distribution: it has to be asked again after the restart. The distribution belongs to the Windows user who installs it.
Write-Host "`nWSL, next steps (as the Windows user ${env:USERNAME}):" -ForegroundColor Yellow
if (Test-Distribution) {
  Write-Host "  - run: wsl --distribution $distribution (the first launch creates the Linux user)"
} else {
  Write-Host '  - restart Windows'
  Write-Host "  - run: wsl --install --distribution $distribution (installs it and creates the Linux user)"
}
Write-Host '  - in this Linux shell, clone the dotfiles, then run the setup.ps1 of that clone from Windows (see the README)'
