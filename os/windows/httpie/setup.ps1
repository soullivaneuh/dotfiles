# HTTPie command-line client (`http`, `https` alias of the dotfiles). The winget package HTTPie.HTTPie is only the desktop
# application and puts no `http` on the PATH: the CLI comes from pip, with a real Python (the Microsoft Store one is a stub),
# which os/windows.ps1 installs before calling this script (for all users, with its Scripts folder in the machine PATH).
# Idempotent: does nothing when an `http` command is already on the PATH.
Set-StrictMode -Version latest
$ErrorActionPreference = 'Stop'

# Re-reads the machine and user PATH, and keeps what only this session added (e.g. earlier steps of os/windows.ps1).
function Update-SessionPath {
  $fresh = @([Environment]::GetEnvironmentVariable('Path', 'Machine'), [Environment]::GetEnvironmentVariable('Path', 'User')) -join ';' -split ';' | Where-Object { $_ }
  $extra = $env:Path -split ';' | Where-Object { $_ -and ($fresh -notcontains $_) }
  $env:Path = (@($fresh) + @($extra)) -join ';'
}

Update-SessionPath
if (Get-Command http -CommandType Application -ErrorAction SilentlyContinue) {
  Write-Host 'HTTPie is already installed.'
  return
}

# Python is installed by os/windows.ps1, with its folders in front of the machine PATH, so `python` is the real one here.
# $LASTEXITCODE is always the global one: assigning it without the scope would create a local copy that the native commands
# never update, and every check would read 0. Without Python, `python` is the Microsoft Store stub, which exits with an error.
# The stub writes on stderr, which 'Stop' turns into an error of its own: catch it to give the message below.
$pythonRuns = $false
try {
  $global:LASTEXITCODE = 0
  python -c 'import sys' *> $null
  $pythonRuns = $global:LASTEXITCODE -eq 0
} catch { }
if (-not $pythonRuns) { throw 'No working python (the Microsoft Store one is only a stub): install Python.Python.3.13 first (os/windows.ps1)' }

$global:LASTEXITCODE = 0
python -m pip install --disable-pip-version-check httpie
if ($global:LASTEXITCODE -ne 0) { throw "pip install httpie failed (exit code $global:LASTEXITCODE)" }
Update-SessionPath

$global:LASTEXITCODE = 0
http --version
if ($global:LASTEXITCODE -ne 0) { throw 'HTTPie is installed but "http" does not run (is the Scripts folder of Python in the PATH?)' }
