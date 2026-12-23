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
