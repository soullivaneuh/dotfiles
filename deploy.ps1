# Link the dot files of this repository into the user profile, file by file (Windows counterpart of deploy.sh).
#
#   deploy.ps1          create the links
#   deploy.ps1 -Clean   remove the links created by this script
#
# Besides the dot files, %USERPROFILE%\p is linked to the ~/p folder of the WSL home the clone lives in (created by deploy.sh).
# The Claude Code projects of the WSL folders are shared too (os/windows/claude/link-projects.ps1).
# Both are skipped when the clone is not in WSL.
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
    $global:LASTEXITCODE = 0
    $tracked = git -c "safe.directory=$safeDirectory" -C $PSScriptRoot -c core.quotepath=off ls-files "home/$tree"
    if ($global:LASTEXITCODE -ne 0) { throw "git ls-files failed for home/$tree" }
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

# ~/p of the WSL home the clone is in, in the form of the path this script was run from (\\wsl$\<distribution>\home\<user>).
$wslHome = $null
if ($PSScriptRoot -match '^\\\\wsl(\.localhost|\$)\\[^\\]+\\home\\[^\\]+') { $wslHome = $Matches[0] }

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

# %USERPROFILE%\p -> ~/p in WSL.
if (-not $wslHome) {
    Write-Host 'p link skipped: the clone is not under \\wsl$\<distribution>\home\<user>'
} else {
    $source = Join-Path $wslHome 'p'
    $destination = Join-Path $env:USERPROFILE 'p'
    $item = Get-Item -Force $destination -ErrorAction SilentlyContinue
    $isLink = $item -and $item.LinkType -eq 'SymbolicLink'
    if ($Clean) {
        if ($isLink -and (Get-LinkTarget $item) -eq $source) {
            # Remove-Item throws a NullReferenceException on a link to a directory (Windows PowerShell 5.1).
            [System.IO.Directory]::Delete($destination)
            Write-Host 'unlink p'
        }
    } elseif ($isLink -and (Get-LinkTarget $item) -eq $source -and (Test-Path -PathType Container $source)) {
        Write-Host 'link p (already)'
    } else {
        if (-not (Test-Path $source)) {
            # Created on the Linux side by deploy.sh (make deploy).
            Write-Warning "$source does not exist, run deploy.sh in WSL first: leaving $destination"
            $failures++
        } elseif (Test-Path -PathType Leaf $source) {
            Write-Warning "$source is a file, not a folder, leaving $destination"
            $failures++
        } elseif ($item -and -not $isLink -and (Test-Path "$destination.back")) {
            Write-Warning "$destination exists and so does $destination.back, leaving it"
            $failures++
        } else {
            $moved = $false
            if ($item -and -not $isLink) {
                Move-Item $destination "$destination.back"
                $moved = $true
                Write-Host "moved $destination to $destination.back"
            }
            try {
                New-Item -ItemType SymbolicLink -Force -Path $destination -Target $source | Out-Null
            } catch {
                if ($moved) { Move-Item "$destination.back" $destination; Write-Host "restored $destination" }
                throw
            }
            Write-Host 'link p'
        }
    }
}

# Claude Code projects of the WSL folders -> the ones of WSL.
if ($wslHome) {
    try {
        & (Join-Path $PSScriptRoot 'os\windows\claude\link-projects.ps1') -WslHome $wslHome -Clean:$Clean
    } catch {
        Write-Warning "$_"
        $failures++
    }
}

if ($failures -gt 0) { exit 1 }
