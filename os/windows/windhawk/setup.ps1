# Install Windhawk and style the taskbar and the Start menu with Gruvbox (Windows 11).
#
# It needs the admin rights: it asks for them (UAC prompt) when run from a normal shell.
# The styles are in the <mod id>.json files next to this script, applied with windhawk-cli.exe.
#
# Windhawk 2.0 is a beta: the winget package only has the 1.x releases, which have no command line interface.
# Go back to `winget install --id RamenSoftware.Windhawk` once 2.0 is stable (issue #92).
param([string]$Log)

Set-StrictMode -Version latest
$ErrorActionPreference = 'Stop'

$isAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole(
    [Security.Principal.WindowsBuiltInRole]::Administrator)
if (-not $isAdmin) {
    # The elevated shell is another process: its output goes to a log, shown here.
    $log = Join-Path $env:TEMP 'windhawk-setup.log'
    Remove-Item $log -ErrorAction SilentlyContinue
    $arguments = '-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', "`"$PSCommandPath`"", '-Log', "`"$log`""
    $process = Start-Process powershell.exe -Verb RunAs -Wait -PassThru -WindowStyle Hidden -ArgumentList $arguments
    if (Test-Path $log) { Get-Content $log }
    if ($process.ExitCode -ne 0) {
        Write-Warning "Windhawk setup failed (exit code $($process.ExitCode)), see $log"
        exit $process.ExitCode
    }
    exit 0
}

# Only reached by an elevated shell. -Log is the file the parent shell reads.
if ($Log) { Start-Transcript -Path $Log | Out-Null }

try {
    $root = Join-Path $env:ProgramFiles 'Windhawk'
    $cli = Join-Path $root 'windhawk-cli.exe'

    if (-not (Test-Path $cli)) {
        # Pinned release, and the SHA256 published by GitHub for its installer.
        $url = 'https://github.com/ramensoftware/windhawk/releases/download/2.0.0-beta.1/windhawk_setup.exe'
        $sha256 = 'c1b437e0a4684966aafa19a61f74994d069f72d602df273d7ebf7b6bc0fce4f4'
        $downloadDir = Join-Path $env:TEMP "windhawk-setup-$([guid]::NewGuid())"
        New-Item -ItemType Directory -Path $downloadDir | Out-Null
        $installer = Join-Path $downloadDir 'windhawk_setup.exe'
        try {
            $ProgressPreference = 'SilentlyContinue'
            Invoke-WebRequest -Uri $url -OutFile $installer -UseBasicParsing
            $hash = (Get-FileHash -Algorithm SHA256 -Path $installer).Hash
            if ($hash -ne $sha256) { throw "Unexpected SHA256 for $url`: $hash (expected $sha256)" }
            # Same switches as the winget manifest of the 1.x releases: silent, standard (not portable) install.
            $install = Start-Process $installer -ArgumentList '/S', '/STANDARD' -Wait -PassThru
            if ($install.ExitCode -ne 0) { throw "Windhawk installer failed (exit code $($install.ExitCode))" }
        } finally {
            Remove-Item $downloadDir -Recurse -Force -ErrorAction SilentlyContinue
        }
        if (-not (Test-Path $cli)) { throw "$cli not found after the install" }
    }

    # Runs windhawk-cli.exe and returns its output lines, as the transcript only records what goes through the
    # pipeline. Its stderr is merged into the output, which is not an error for PowerShell 5.1 once 'Continue'.
    function Invoke-WindhawkCli {
        $ErrorActionPreference = 'Continue'
        $output = & $cli @args 2>&1 | ForEach-Object { "$_" }
        $exitCode = $LASTEXITCODE
        $ErrorActionPreference = 'Stop'
        if ($exitCode -ne 0) {
            $output | Write-Host
            throw "windhawk-cli $($args -join ' ') failed (exit code $exitCode)"
        }
        return $output
    }

    # windhawk-cli.exe settings are flat keys: controlStyles[0].styles[1]. The JSON files are nested, easier to read.
    function ConvertTo-FlatSettings($Value, [string]$Prefix, $Result) {
        if ($Value -is [array]) {
            for ($i = 0; $i -lt $Value.Count; $i++) { ConvertTo-FlatSettings $Value[$i] "$Prefix[$i]" $Result }
        } elseif ($Value -is [pscustomobject]) {
            foreach ($property in $Value.PSObject.Properties) {
                $key = if ($Prefix) { "$Prefix.$($property.Name)" } else { $property.Name }
                ConvertTo-FlatSettings $property.Value $key $Result
            }
        } else {
            $Result[$Prefix] = $Value
        }
    }

    # Pinned mod versions: the targets of the styles depend on them. The mod is installed disabled, then enabled
    # once its settings are written, so it never shows up with its default look.
    $mods = @(
        @{ Id = 'windows-11-taskbar-styler'; Version = '1.11.2' },
        @{ Id = 'windows-11-start-menu-styler'; Version = '1.8' }
    )
    foreach ($mod in $mods) {
        # `mod show` exits with an error when the mod is not installed.
        $ErrorActionPreference = 'Continue'
        & $cli mod show $mod.Id *> $null
        $installed = $LASTEXITCODE -eq 0
        $ErrorActionPreference = 'Stop'
        if (-not $installed) {
            Invoke-WindhawkCli mod install $mod.Id $mod.Version --disabled | Write-Host
        }

        # `mod settings write` replaces all the settings and refuses a file that misses a declared one, so start
        # from the defaults of the mod and replace what the JSON file defines (all the keys of these top-level names).
        $defaults = (Invoke-WindhawkCli --json mod settings defaults $mod.Id) -join "`n" | ConvertFrom-Json
        $styled = Get-Content (Join-Path $PSScriptRoot "$($mod.Id).json") -Raw -Encoding UTF8 | ConvertFrom-Json
        $names = @($styled.PSObject.Properties.Name)
        $flat = [ordered]@{}
        foreach ($property in $defaults.data.settings.PSObject.Properties) {
            $topLevelName = ($property.Name -split '[.\[]')[0]
            if ($names -notcontains $topLevelName) { $flat[$property.Name] = $property.Value }
        }
        ConvertTo-FlatSettings $styled '' $flat

        $settingsFile = Join-Path $env:TEMP "windhawk-$($mod.Id).json"
        try {
            # No BOM: Windows PowerShell 5.1 adds one with -Encoding UTF8.
            [IO.File]::WriteAllText($settingsFile, ($flat | ConvertTo-Json), (New-Object Text.UTF8Encoding $false))
            Invoke-WindhawkCli mod settings write $mod.Id $settingsFile | Write-Host
        } finally {
            Remove-Item $settingsFile -ErrorAction SilentlyContinue
        }
        Invoke-WindhawkCli mod enable $mod.Id | Write-Host
    }
    exit 0
} catch {
    Write-Host "Windhawk setup failed: $_"
    exit 1
} finally {
    if ($Log) { Stop-Transcript | Out-Null }
}
