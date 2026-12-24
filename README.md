# Personal dotfiles

Here is my personal dotfiles and a way to run one command installation.

## Installation

Command line environment (Debian/Ubuntu, uses `apt`):

```
git clone https://github.com/soullivaneuh/dotfiles.git ~/p/github.com/soullivaneuh/dotfiles
cd ~/p/github.com/soullivaneuh/dotfiles
sh setup.sh
```

### Linux desktop (Ubuntu)

Optional, after `setup.sh`, on a native Linux desktop (not WSL): Regolith (i3), fonts, terminals, Chrome, Docker and Podman.

```
sh os/linux-desktop.sh
```

### Windows

`setup.ps1` is the Windows counterpart of `setup.sh`: it installs the applications (via `winget`, with per-tool steps in `os/windows/<tool>/`) and links the dot files of `home/common` and `home/windows` (`deploy.ps1`, which can also be run alone). Run both scripts from the clone in WSL, which the dot files are linked to: from anywhere else, `setup.ps1` only installs WSL and stops.

`deploy.ps1` also makes Claude Code share its sessions and memory between Windows and WSL for the projects that live in WSL. A project is known once Claude Code was started in it: for a new one, close Claude Code on Windows and run `os\windows\claude\link-projects.ps1`.

In PowerShell **as administrator** (with the clone already in WSL, start at step 4):

1. Install WSL and Ubuntu:

   ```
   powershell -c "irm https://raw.githubusercontent.com/soullivaneuh/dotfiles/master/os/windows/wsl/setup.ps1 | iex"
   ```

2. Follow the steps it prints, until you are in the Linux shell.
3. In that shell, clone the repository:

   ```
   git clone https://github.com/soullivaneuh/dotfiles.git ~/p/github.com/soullivaneuh/dotfiles
   ```

4. Back in PowerShell, run `setup.ps1` from the clone in WSL:

   ```
   powershell -ExecutionPolicy Bypass -File '\\wsl$\Ubuntu\home\<user>\p\github.com\soullivaneuh\dotfiles\setup.ps1'
   ```

   It installs and starts Docker Desktop, and accepts its terms for you: professional use requires a [paid subscription](https://docs.docker.com/desktop/setup/install/windows-install/) in companies of more than 250 employees or $10 million of annual revenue.

5. Open a new Linux shell, where `docker info` must work: `setup.sh` stops at `make init` without a running Docker. If it does not:
   - Docker Desktop is not running: restart Windows if it asks for it, then start it from the Start menu.
   - `docker` is not found: enable `Ubuntu` in Settings > Resources > WSL integration.
   - Permission denied on the socket: run `sudo usermod --append --groups docker "$(whoami)"`, then `wsl --terminate Ubuntu` in PowerShell and open the shell again.
6. In this shell, run `setup.sh`. When it asks for a reboot, run `wsl --terminate Ubuntu` in PowerShell instead, then open a new shell: the Keybase services start with it.

   ```
   cd ~/p/github.com/soullivaneuh/dotfiles
   sh setup.sh
   ```

The personal software (game platforms) is only installed after a confirmation (default no), which `-Personal` or `-NoPersonal` answers in advance.

## Update

On an already cloned repository, `make update` fetches the changes (`git pull --rebase`, submodules included) and `make deploy` links the dot files to the home directory:

```
cd ~/p/github.com/soullivaneuh/dotfiles
make update deploy
```

`make update` stops if the working tree has local changes. The first interactive zsh shell after a reboot runs both commands by itself.

The files live in one home tree per environment: `home/common` (Linux and Windows), `home/linux` and `home/windows`.

For more information about the available commands:

```
make help
```

## WSL: network mode and local web interfaces

The local services stack (`make init`) serves its web interfaces on `*.localhost` (`home.localhost`, `router.localhost`, ...). From a Windows browser they are reached through the `localhost` relay of WSL, so they depend on the WSL network mode, set by `networkingMode` in `C:\Users\<user>\.wslconfig`. That file is not part of this repository: it depends on the machine and its VPN.

| Mode | Outside access under a VPN | Stack from Windows |
|---|---|---|
| `nat` (default) | Can be cut by the VPN | Works |
| `mirrored` | Works | Blocked while the Hyper-V firewall of WSL has its default inbound action to `Block` (changing it needs administrator rights on Windows) |
| `consomme` | Works | Works |

If WSL has no outside access while connected to a VPN, try `consomme`:

```
[wsl2]
networkingMode=consomme
```

Then run `wsl --shutdown` in PowerShell and reopen WSL. A WSL version that does not know `consomme` falls back to `nat`.

`dnsTunneling` and `autoProxy` need no line in `.wslconfig`: both are [on by default](https://learn.microsoft.com/windows/wsl/wsl-config). Do not turn `autoProxy` off if your Windows uses an HTTP proxy.

The `router` ports are published on `127.0.0.1` only: Docker's default publication on `[::]` too is not relayed to Windows in `consomme` mode.

Only `consomme` under a VPN has been tested.
