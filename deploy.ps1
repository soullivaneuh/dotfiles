# Link the dot files of this repository into the user profile, file by file (Windows counterpart of deploy.sh).
#
#   deploy.ps1          create the links
#   deploy.ps1 -Clean   remove the links created by this script
#
# The path of a file below home/<environment>/ is its path in %USERPROFILE%. The trees are
# home/common (shared with Linux) and home/windows.
# From a clone in WSL, run it as \\wsl$\<distribution>\... (\\wsl.localhost\... is in the Internet zone: "not digitally
# signed" under RemoteSigned), or with `powershell -ExecutionPolicy Bypass -File`: see AGENTS.md.
# Creating symlinks needs an elevated shell (Developer Mode is not enough for Windows PowerShell 5.1).
#Requires -RunAsAdministrator
param([switch]$Clean)

Set-StrictMode -Version latest
$ErrorActionPreference = 'Stop'

$trees = 'common', 'windows'
# Where a path of a home tree goes: Local AppData and Documents may be redirected, so they are not assumed below the profile.
function Get-Destination([string]$Path) {
    $localAppData = 'AppData\Local\'
    if ($Path.StartsWith($localAppData, [StringComparison]::OrdinalIgnoreCase)) {
        return Join-Path $env:LOCALAPPDATA $Path.Substring($localAppData.Length)
    }
    # Documents may be redirected too (OneDrive): the PowerShell profiles live there.
    $documents = 'Documents\'
    if ($Path.StartsWith($documents, [StringComparison]::OrdinalIgnoreCase)) {
        return Join-Path ([Environment]::GetFolderPath('MyDocuments')) $Path.Substring($documents.Length)
    }
    return Join-Path $env:USERPROFILE $Path
}

# The target of a link, in the form of the paths of the repository (a UNC target is reported as UNC\server\share).
function Get-LinkTarget($Item) {
    $target = @($Item.Target)[0]
    if ($target -like 'UNC\*') { $target = '\' + $target.Substring(3) }
    return $target
}

# Like deploy.sh, only the files tracked by git are linked: no local or temporary file reaches the profile.
if (-not (Get-Command git -ErrorAction SilentlyContinue)) {
    throw 'git is required (winget install Git.Git, then open a new PowerShell session)'
}
# The clone may be in WSL (\\wsl.localhost\...): Git for Windows then refuses it ("dubious ownership"), as the owner is
# not the Windows user. Trust it for these git calls only (command line, the configuration of the user is not changed).
$safeDirectory = $PSScriptRoot.Replace('\', '/')
if ($PSScriptRoot.StartsWith('\\')) { $safeDirectory = "%(prefix)/$safeDirectory" }
$files = foreach ($tree in $trees) {
    $prefix = "home/$tree/"
    $tracked = git -c "safe.directory=$safeDirectory" -C $PSScriptRoot -c core.quotepath=off ls-files "home/$tree"
    if ($LASTEXITCODE -ne 0) { throw "git ls-files failed for home/$tree" }
    foreach ($line in $tracked) {
        $path = $line.Substring($prefix.Length).Replace('/', '\')
        [pscustomobject]@{ Source = Join-Path $PSScriptRoot ($line.Replace('/', '\')); Path = $path }
    }
}

# A path present in several trees would be linked to the last one: refuse it (not when cleaning, which must stay possible).
$duplicates = $files | Group-Object Path | Where-Object Count -gt 1
if ($duplicates -and -not $Clean) {
    throw "Present in several home trees: $($duplicates.Name -join ', ')"
}

$failures = 0
foreach ($file in $files) {
    $destination = Get-Destination $file.Path
    $item = Get-Item -Force $destination -ErrorAction SilentlyContinue
    $isLink = $item -and $item.LinkType -eq 'SymbolicLink'

    if ($Clean) {
        # Only the links to this repository: a link set up by the user elsewhere stays.
        if ($isLink -and (Get-LinkTarget $item) -eq $file.Source) {
            Remove-Item -Force $destination
            Write-Host "unlink $($file.Path)"
        }
        continue
    }

    New-Item -ItemType Directory -Force -Path (Split-Path -Parent $destination) | Out-Null
    $moved = $false
    if ($item -and -not $isLink) {
        if (Test-Path "$destination.back") {
            Write-Warning "$destination exists and so does $destination.back, leaving it"
            $failures++
            continue
        }
        Move-Item $destination "$destination.back"
        $moved = $true
        Write-Host "moved $destination to $destination.back"
    }
    try {
        New-Item -ItemType SymbolicLink -Force -Path $destination -Target $file.Source | Out-Null
    } catch {
        # A file of the user never stays aside without its link.
        if ($moved) {
            Move-Item "$destination.back" $destination
            Write-Host "restored $destination"
        }
        throw
    }
    Write-Host "link $($file.Path)"
}

if ($failures -gt 0) { exit 1 }
