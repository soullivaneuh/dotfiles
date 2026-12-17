# Let Git for Windows work in the repositories kept in WSL (\\wsl.localhost\<distro>\...).
#
# Git for Windows refuses a repository owned by another user ("dubious ownership"), and the owner of a WSL folder seen
# from Windows is never the Windows user. This adds to the global safe.directory of the user the UNC roots of WSL, with
# "/*" (every repository below them): all the distros, present or future, and their new clones, with nothing to
# configure. The Windows disks and the other network shares stay protected; "*" would turn the check off everywhere.
# Both spellings of the root are listed, as Git compares the path as it was given (\\wsl$\ is the old one).
#
# Idempotent: nothing is written for an entry already there. Only the global git config (~\.gitconfig) is changed.
Set-StrictMode -Version latest
$ErrorActionPreference = 'Stop'

if (-not (Get-Command git -ErrorAction SilentlyContinue)) {
    throw 'git is required (winget install Git.Git, then open a new PowerShell session)'
}

# %(prefix)/ is how Git for Windows reads a UNC path in this setting (same as deploy.ps1).
$entries = '%(prefix)///wsl.localhost/*', '%(prefix)///wsl$/*'

$current = @(git config --global --get-all safe.directory)
# Exit code 1 only means "no such key" here.
if ($LASTEXITCODE -gt 1) { throw 'git config --global --get-all safe.directory failed' }
foreach ($entry in $entries) {
    if ($current -contains $entry) {
        Write-Host "git: safe.directory already has $entry"
    } else {
        git config --global --add safe.directory $entry
        if ($LASTEXITCODE -ne 0) { throw 'git config --global --add safe.directory failed' }
        Write-Host "git: safe.directory added: $entry"
    }
}
