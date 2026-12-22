# Failure handling of the Windows bootstrap, dot-sourced by setup.ps1 and personal.ps1. A failure does not stop the run:
# it is recorded, and setup.ps1 lists them all at its end and exits with a non-zero code.
if (-not (Test-Path variable:global:SetupFailures)) { $global:SetupFailures = @() }

function Add-SetupFailure([string]$Message) {
  $global:SetupFailures += $Message
  Write-Warning $Message
}

# Runs a step and records what it throws. The errors of the cmdlets are terminating inside the step, so that the first one
# ends it. A native command does not throw: the step must check its exit code.
function Invoke-SetupStep([string]$Name, [scriptblock]$Step) {
  $ErrorActionPreference = 'Stop'
  try { & $Step } catch { Add-SetupFailure "${Name}: $($_.Exception.Message)" }
}

# Installs (or upgrades) a package. $Options are more arguments for winget.
function Install-WingetPackage([string]$Id, [string[]]$Options = @()) {
  $global:LASTEXITCODE = 0
  # When winget itself cannot start (not found, blocked), the exit code stays at 0: catch the error.
  try {
    winget install --disable-interactivity --accept-package-agreements --accept-source-agreements --exact --id $Id @Options
  } catch {
    Add-SetupFailure "winget install $Id failed: $($_.Exception.Message)"
    return
  }
  # Nothing to do is not a failure: no applicable upgrade (0x8A15002B), package already installed (0x8A150061).
  # https://github.com/microsoft/winget-cli/blob/master/doc/windows/package-manager/winget/returnCodes.md
  if (@(0, 0x8A15002B, 0x8A150061) -notcontains $global:LASTEXITCODE) {
    Add-SetupFailure ('winget install {0} failed (exit code 0x{1:X8})' -f $Id, $global:LASTEXITCODE)
  }
}
