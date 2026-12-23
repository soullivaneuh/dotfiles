# PowerShell profile (Windows PowerShell 5.1), read at every start: keep it quick and without side effect.
# Aliases shared with zsh: ~/.alias.common holds lines `alias name="command arguments"`. A PowerShell alias cannot
# hold arguments, so a line with some becomes a function that forwards its own. PowerShell removes the first `--` given to
# a function (`gd -- file` runs `git d file`): a single command becomes a real alias, which keeps it (`g checkout -- file`).
$sharedAliases = Join-Path $env:USERPROFILE '.alias.common'
if (Test-Path $sharedAliases) {
    # Get-Command would look for each free name in all the installed modules, which is slow: only the loaded commands count.
    # Utility holds the cmdlets used below (Set-Alias, Remove-Variable) and would not be loaded by itself any more.
    Import-Module Microsoft.PowerShell.Utility
    $autoLoading = $PSModuleAutoLoadingPreference
    $PSModuleAutoLoadingPreference = 'None'
    try {
        foreach ($line in Get-Content $sharedAliases) {
            if ($line -match '^alias ([\w-]+)="([^"]+)"$') {
                $name = $Matches[1]
                $command, $leading = $Matches[2].Split(' ', [StringSplitOptions]::RemoveEmptyEntries)
                # Only when the tool exists here, and never over a command of the same name, except a built-in alias: it would win
                # over the function, so it is removed (e.g. `gp`, Get-ItemProperty; -Force as it is read-only).
                $existing = Get-Command $name -ErrorAction Ignore
                if ((Get-Command $command -ErrorAction Ignore) -and (-not $existing -or $existing.CommandType -eq 'Alias')) {
                    if ($existing) { Remove-Item -Path "Alias:$name" -Force }
                    if ($leading) {
                        Set-Item -Path "Function:global:$name" -Value ([scriptblock]::Create("& '$command' $($leading -join ' ') @args"))
                    } else {
                        Set-Alias -Name $name -Value $command -Scope Global
                    }
                }
            }
        }
    } finally {
        # Not set by default: back to that state rather than to an empty value.
        if ($autoLoading) { $PSModuleAutoLoadingPreference = $autoLoading } else { Remove-Variable PSModuleAutoLoadingPreference }
    }
}
Remove-Variable sharedAliases, autoLoading, line, name, existing, command, leading -ErrorAction SilentlyContinue

# `ll` of zsh (`ls -lh`): not shared, as `ls` is Get-ChildItem here and does not take the options of the Linux one. Files with
# the Hidden attribute need `ll -Force`; dot files are always listed, as they are not hidden on Windows.
Set-Alias -Name ll -Value Get-ChildItem -Scope Global
# `la`, `l` and `lsa` of zsh (home/linux/.alias) add the hidden files. All the same here: there is no `.` nor `..` to leave out.
# -Force is a parameter so that `la -Force` does not give it twice.
function global:la { param([switch]$Force = $true) Get-ChildItem -Force:$Force @args }
Set-Alias -Name l -Value la -Scope Global
Set-Alias -Name lsa -Value la -Scope Global
