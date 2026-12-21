# @see https://github.com/tj/git-extras/blob/main/Installation.md#windows
# Needs Git for Windows in the PATH, and an elevated session when Git was installed for all users (os/windows.ps1 is).
# Idempotent: does nothing when git-extras is already installed.
Set-StrictMode -Version latest
$ErrorActionPreference = 'Stop'

# git was probably just installed by os/windows.ps1: refresh the PATH of this session.
$env:Path = [Environment]::GetEnvironmentVariable('Path', 'Machine') + ';' + [Environment]::GetEnvironmentVariable('Path', 'User')

$LASTEXITCODE = 0
git extras --version *> $null
if ($LASTEXITCODE -eq 0) {
  Write-Host 'git-extras is already installed.'
  return
}

# Outside of the dotfiles clone: nothing is left in it.
$source = Join-Path ([IO.Path]::GetTempPath()) ('git-extras-' + [Guid]::NewGuid())
try {
  git clone --quiet https://github.com/tj/git-extras.git $source
  if ($LASTEXITCODE -ne 0) { throw "git clone failed (exit code $LASTEXITCODE)" }
  $tag = git -C $source describe --tags (git -C $source rev-list --tags --max-count=1)
  if ($LASTEXITCODE -ne 0) { throw "cannot find the latest tag (exit code $LASTEXITCODE)" }
  git -C $source checkout --quiet $tag
  if ($LASTEXITCODE -ne 0) { throw "git checkout $tag failed (exit code $LASTEXITCODE)" }
  # install.cmd asks git where it lives (git --exec-path) and installs into that directory.
  & cmd.exe /c (Join-Path $source 'install.cmd')
  if ($LASTEXITCODE -ne 0) { throw "install.cmd failed (exit code $LASTEXITCODE)" }
} finally {
  Remove-Item -Recurse -Force $source -ErrorAction SilentlyContinue
}

git extras --version
if ($LASTEXITCODE -ne 0) { throw 'git-extras is installed but "git extras" does not run' }
