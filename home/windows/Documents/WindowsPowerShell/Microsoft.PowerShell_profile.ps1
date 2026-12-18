# PowerShell profile (Windows PowerShell 5.1), read at every start: keep it quick and without side effect.
# Aliases shared with zsh: ~/.alias.common holds lines `alias name="command arguments"`. A PowerShell alias cannot
# take arguments, so each one becomes a function that forwards its arguments.
$sharedAliases = Join-Path $env:USERPROFILE '.alias.common'
if (Test-Path $sharedAliases) {
    foreach ($line in Get-Content $sharedAliases) {
        if ($line -match '^alias ([\w-]+)="([^"]+)"$') {
            $name, $words = $Matches[1], $Matches[2].Split(' ', [StringSplitOptions]::RemoveEmptyEntries)
            # Only when the tool exists here, and never over a command of the same name (e.g. `p`, `m` are free).
            if ((Get-Command $words[0] -ErrorAction SilentlyContinue) -and -not (Get-Command $name -ErrorAction SilentlyContinue)) {
                $command, $leading = $words[0], @($words | Select-Object -Skip 1)
                Set-Item -Path "Function:global:$name" -Value ([scriptblock]::Create("& '$command' $($leading -join ' ') @args"))
            }
        }
    }
}
Remove-Variable sharedAliases, line, name, words, command, leading -ErrorAction SilentlyContinue
