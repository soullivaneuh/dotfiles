# Share the Claude Code projects (sessions and memory) of the WSL folders between Windows and WSL.
#
#   link-projects.ps1          link them, and move to WSL what Windows already has for them
#   link-projects.ps1 -Clean   remove the links (the sessions stay in WSL)
#
# Claude Code names a project after its folder, every character but letters and digits replaced by "-". The same WSL
# folder has thus one name in WSL and two in Windows, depending on the path it is opened with:
#   /home/me/foo                          -home-me-foo
#   \\wsl.localhost\Ubuntu\home\me\foo    --wsl-localhost-Ubuntu-home-me-foo
#   \\wsl$\Ubuntu\home\me\foo             --wsl--Ubuntu-home-me-foo             (also through %USERPROFILE%\p)
# Both Windows names are linked to the WSL project. The rest of the Windows store is left alone, and the name of the
# distribution is in the link: neither a Windows folder nor another distribution can end up in the same project.
#
# A project is known once Claude Code was started in it, on either side: run this again (or deploy.ps1) for the new ones.
# Close the Claude Code sessions of Windows first. No elevated shell needed where mklink works without one.
param(
    # Home of the user in WSL, as seen from Windows: \\wsl$\<distribution>\home\<user>. Default: the one of this clone.
    [string]$WslHome,
    [string]$WindowsStore = (Join-Path $env:USERPROFILE '.claude\projects'),
    [switch]$Clean
)

Set-StrictMode -Version latest
$ErrorActionPreference = 'Stop'

if (-not $WslHome) { $WslHome = $PSScriptRoot }
if ($WslHome -notmatch '^\\\\wsl(?:\.localhost|\$)\\([^\\]+)\\home\\([^\\]+)') {
    throw "Not a path of a WSL home (\\wsl`$\<distribution>\home\<user>): $WslHome"
}
$wslStore = Join-Path $Matches[0] '.claude\projects'
$distribution = $Matches[1] -replace '[^a-zA-Z0-9]', '-'
$homeName = '-home-' + ($Matches[2] -replace '[^a-zA-Z0-9]', '-')
$prefixes = "--wsl-localhost-$distribution", "--wsl--$distribution"
# With the home in the pattern, "Ubuntu" does not take the projects of "Ubuntu-22.04".
$windowsPattern = '^(?:' + (($prefixes | ForEach-Object { [regex]::Escape($_) }) -join '|') + ')(' + [regex]::Escape($homeName) + '(?:-.*)?)$'
# Above this length, Claude Code cuts the name and adds a hash of the path, which differs on each side.
$maxLength = 200
$backup = "$WindowsStore.back"

# The two forms of the WSL share are the same place (a UNC target is reported as UNC\server\share).
function Get-NormalizedPath([string]$Path) {
    return $Path -replace '^UNC\\', '\\' -replace '^\\\\wsl\$\\', '\\wsl.localhost\'
}

function Test-ProjectLink($Item) {
    if ($Item.LinkType -ne 'SymbolicLink') { return $false }
    $parent = Split-Path -Parent (Get-NormalizedPath @($Item.Target)[0])
    return $parent -eq (Get-NormalizedPath $wslStore)
}

# Files present on both sides with a different content.
function Get-Conflict([string]$Source, [string]$Destination) {
    foreach ($file in Get-ChildItem -LiteralPath $Source -Recurse -Force -File) {
        $path = Join-Path $Destination $file.FullName.Substring($Source.Length + 1)
        if ((Test-Path -LiteralPath $path) -and
            (Get-FileHash -LiteralPath $path).Hash -ne (Get-FileHash -LiteralPath $file.FullName).Hash) { $path }
    }
}

function Copy-MissingFile([string]$Source, [string]$Destination) {
    foreach ($file in Get-ChildItem -LiteralPath $Source -Recurse -Force -File) {
        $path = Join-Path $Destination $file.FullName.Substring($Source.Length + 1)
        if (Test-Path -LiteralPath $path) { continue }
        New-Item -ItemType Directory -Force -Path (Split-Path -Parent $path) | Out-Null
        Copy-Item -LiteralPath $file.FullName -Destination $path
    }
}

$windowsProjects = @()
if (Test-Path -LiteralPath $WindowsStore) {
    $windowsProjects = @(Get-ChildItem -LiteralPath $WindowsStore -Directory -Force | Where-Object Name -Match $windowsPattern)
}

# Read before any link is removed: LinkType is empty once the link is gone.
$windowsOnly = @($windowsProjects | Where-Object { -not $_.LinkType } | ForEach-Object { $_.Name -replace $windowsPattern, '$1' })

# When cleaning, all the links; otherwise only the dead ones (project deleted in WSL): Claude Code could not write there.
foreach ($item in $windowsProjects) {
    if (-not (Test-ProjectLink $item)) { continue }
    if ($Clean -or -not (Test-Path -LiteralPath @($item.Target)[0].Replace('UNC\', '\\'))) {
        # Remove-Item throws a NullReferenceException on a link to a directory (Windows PowerShell 5.1).
        [System.IO.Directory]::Delete($item.FullName)
        Write-Host "unlink Claude project $($item.Name)"
    }
}
if ($Clean) { return }

$names = @()
if (Test-Path -LiteralPath $wslStore) {
    $names += Get-ChildItem -LiteralPath $wslStore -Directory -Force | ForEach-Object Name |
        Where-Object { $_ -eq $homeName -or $_.StartsWith("$homeName-") }
}
$names += $windowsOnly

$failures = 0
foreach ($name in $names | Sort-Object -Unique) {
    $target = Join-Path $wslStore $name
    foreach ($prefix in $prefixes) {
        $linkName = "$prefix$name"
        $link = Join-Path $WindowsStore $linkName
        if ($linkName.Length -gt $maxLength) {
            Write-Warning "$linkName is too long to be shared, skipping it"
            continue
        }
        $item = Get-Item -Force -LiteralPath $link -ErrorAction SilentlyContinue
        if ($item -and $item.LinkType) {
            if (-not (Test-ProjectLink $item)) {
                Write-Warning "$link is a link to somewhere else, leaving it"
                $failures++
            }
            continue
        }

        $saved = $null
        try {
            if ($item) {
                $conflicts = @(Get-Conflict $link $target)
                $saved = Join-Path $backup $linkName
                if ($conflicts -or (Test-Path -LiteralPath $saved)) {
                    if ($conflicts) { Write-Warning "$link differs from WSL, merge it by hand: $($conflicts -join ', ')" }
                    else { Write-Warning "$link exists and so does $saved, leaving it" }
                    $saved = $null
                    $failures++
                    continue
                }
                New-Item -ItemType Directory -Force -Path $backup | Out-Null
                try { [System.IO.Directory]::Move($link, $saved) } catch { $saved = $null; throw }
                Copy-MissingFile $saved $target
                Write-Host "moved Claude project $linkName to WSL (copy kept in $backup)"
            }
            New-Item -ItemType Directory -Force -Path $target, $WindowsStore | Out-Null
            # Not New-Item: in Windows PowerShell 5.1, it always wants an elevated shell for a link.
            $output = cmd /c mklink /D $link $target 2>&1
            if ($LASTEXITCODE -ne 0) { throw "mklink failed: $output" }
            Write-Host "link Claude project $linkName"
        } catch {
            # The sessions of the user never stay aside without their link.
            if ($saved) {
                [System.IO.Directory]::Move($saved, $link)
                Write-Host "restored $link"
            }
            Write-Warning "${linkName}: $_"
            $failures++
        }
    }
}

if ($failures -gt 0) { throw "$failures Claude project(s) not shared, see the warnings above" }
