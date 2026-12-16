# Let Git for Windows work in the projects kept in WSL (\\wsl.localhost\<distro>\home\<user>\p).
#
# Git for Windows refuses a repository owned by another user ("dubious ownership"), and the owner of a WSL folder seen
# from Windows is never the Windows user. This adds ONE entry to the global safe.directory of the user: the projects
# directory with "/*" (every repository below it, new clones included). Other WSL folders and the Windows disks stay
# protected; "*" would turn the check off everywhere.
#
#   setup.ps1                       distro taken from the path of this script (when run from the WSL clone)
#   setup.ps1 -Distro Ubuntu        distro named
#   setup.ps1 -Directory /home/me/w directory of the projects in WSL (default: ~/p)
#
# Idempotent: nothing is written when the entry is already there. Only the global git config (~\.gitconfig) is changed.
param(
    [string]$Distro,
    [string]$Directory
)

Set-StrictMode -Version latest
$ErrorActionPreference = 'Stop'

if (-not (Get-Command git -ErrorAction SilentlyContinue)) {
    throw 'git is required (winget install Git.Git, then open a new PowerShell session)'
}

if (-not $Distro) {
    if ($PSScriptRoot -match '^\\\\wsl(\.localhost|\$)\\([^\\]+)\\') { $Distro = $Matches[2] }
    else { throw 'Distro not found from the path of this script: pass -Distro <name> (wsl.exe -l -q lists them)' }
}
if (-not $Directory) {
    # The home of the default user of the distro (wsl.exe starts the distro if needed).
    $wslHome = (& wsl.exe -d $Distro --exec sh -c 'printf %s "$HOME"')
    if ($LASTEXITCODE -ne 0 -or -not $wslHome) { throw "Cannot read the home directory of the distro $Distro" }
    $Directory = "$wslHome/p"
}

# %(prefix)/ is how Git for Windows reads a UNC path in this setting (same as deploy.ps1).
$entry = "%(prefix)///wsl.localhost/$Distro/" + $Directory.Trim('/') + '/*'

$current = @(git config --global --get-all safe.directory)
# Exit code 1 only means "no such key" here.
if ($LASTEXITCODE -gt 1) { throw 'git config --global --get-all safe.directory failed' }
if ($current -contains $entry) {
    Write-Host "git: safe.directory already has $entry"
} else {
    git config --global --add safe.directory $entry
    if ($LASTEXITCODE -ne 0) { throw 'git config --global --add safe.directory failed' }
    Write-Host "git: safe.directory added: $entry"
}
