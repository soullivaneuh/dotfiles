# Starts Docker Desktop, installed by setup.ps1 just before, and waits for its engine: setup.sh needs it in WSL.
# Idempotent: does nothing when the engine already answers.
param([int]$TimeoutSeconds = 300)
Set-StrictMode -Version latest
$ErrorActionPreference = 'Stop'

# Installed for all users (the default of winget), or for the current user only.
$desktop = @("$env:ProgramFiles\Docker\Docker\Docker Desktop.exe", "$env:LOCALAPPDATA\Programs\DockerDesktop\Docker Desktop.exe") |
  Where-Object { Test-Path -LiteralPath $_ } | Select-Object -First 1
if (-not $desktop) { throw 'Docker Desktop.exe not found: is Docker Desktop installed?' }
# By its full path: the PATH of this session may be older than the install.
$docker = Join-Path (Split-Path $desktop) 'resources\bin\docker.exe'

# In its own process, to be able to stop it: docker can hang while the engine starts.
function Test-DockerEngine {
  $process = Start-Process -FilePath $docker -ArgumentList 'info' -WindowStyle Hidden -PassThru
  $null = $process.Handle # Without it, ExitCode stays empty.
  if (-not $process.WaitForExit(15000)) {
    Stop-Process -InputObject $process -Force -ErrorAction SilentlyContinue
    return $false
  }
  return $process.ExitCode -eq 0
}

if (Test-DockerEngine) {
  Write-Host 'Docker Desktop is already running.'
  return
}

# Through Explorer, so that it does not run as administrator like this session.
Start-Process -FilePath explorer.exe -ArgumentList "`"$desktop`""
Write-Host "Waiting for Docker Desktop to start (up to $TimeoutSeconds seconds)..."
$deadline = (Get-Date).AddSeconds($TimeoutSeconds)
while (-not (Test-DockerEngine)) {
  if ((Get-Date) -gt $deadline) {
    throw "the engine does not answer after $TimeoutSeconds seconds: look at the Docker Desktop window (a restart of Windows may be needed)"
  }
  Start-Sleep -Seconds 5
}
Write-Host 'Docker Desktop is running.'
