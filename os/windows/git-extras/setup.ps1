# @see https://github.com/tj/git-extras/blob/main/Installation.md#windows
# Needs Git for Windows in the PATH, and an elevated session when Git was installed for all users (os/windows.ps1 is).
# Idempotent: does nothing when git-extras is already installed.
Set-StrictMode -Version latest
$ErrorActionPreference = 'Stop'

# git was probably just installed by os/windows.ps1: refresh the PATH of this session.
$env:Path = [Environment]::GetEnvironmentVariable('Path', 'Machine') + ';' + [Environment]::GetEnvironmentVariable('Path', 'User')

# Without git, the check below would not fail (a missing command leaves the exit code at 0) and git-extras would look installed.
if (-not (Get-Command git -CommandType Application -ErrorAction SilentlyContinue)) {
  throw 'git is required (winget install Git.Git, then open a new PowerShell session)'
}

# Native stderr becomes a terminating error under 'Stop': a missing git-extras is an expected answer here.
$global:LASTEXITCODE = 0
$ErrorActionPreference = 'Continue'
git extras --version *> $null
$installed = $global:LASTEXITCODE -eq 0
$ErrorActionPreference = 'Stop'
if ($installed) {
  Write-Host 'git-extras is already installed.'
  return
}

# Outside of the dotfiles clone: nothing is left in it.
$source = Join-Path ([IO.Path]::GetTempPath()) ('git-extras-' + [Guid]::NewGuid())
try {
  git clone --quiet https://github.com/tj/git-extras.git $source
  if ($global:LASTEXITCODE -ne 0) { throw "git clone failed (exit code $global:LASTEXITCODE)" }
  $tag = git -C $source describe --tags (git -C $source rev-list --tags --max-count=1)
  if ($global:LASTEXITCODE -ne 0) { throw "cannot find the latest tag (exit code $global:LASTEXITCODE)" }
  git -C $source checkout --quiet $tag
  if ($global:LASTEXITCODE -ne 0) { throw "git checkout $tag failed (exit code $global:LASTEXITCODE)" }
  # install.cmd reads its files from the current directory (a UNC one is refused by cmd.exe, hence the temporary clone) and
  # installs into the directory that holds libexec\git-core, given here so that it does not guess another one.
  $archDir = (Resolve-Path (Join-Path (git --exec-path) '..\..')).Path
  Push-Location $source
  try { & cmd.exe /c install.cmd "$archDir" } finally { Pop-Location }
  if ($global:LASTEXITCODE -ne 0) { throw "install.cmd failed (exit code $global:LASTEXITCODE)" }
} finally {
  Remove-Item -Recurse -Force $source -ErrorAction SilentlyContinue
}

git extras --version
if ($global:LASTEXITCODE -ne 0) { throw 'git-extras is installed but "git extras" does not run' }
