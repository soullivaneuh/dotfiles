# Personal dotfiles

Here is my personal dotfiles and a way to run one command installation.

## Installation

Command line environment (Debian/Ubuntu, uses `apt`):

```
git clone https://github.com/soullivaneuh/dotfiles.git ~/p/github.com/soullivaneuh/dotfiles
cd ~/p/github.com/soullivaneuh/dotfiles
sh setup.sh
```

`setup.sh` is the entry point of the command line environment (`os/linux-desktop.sh` is an extra for a native Linux desktop).

### Linux desktop (Ubuntu)

Optional: Regolith (i3), fonts, terminals, Chrome, Docker and Podman.

```
sh os/linux-desktop.sh
```

### Windows

`setup.ps1` is the Windows counterpart of `setup.sh`: it installs the applications (via `winget`, with per-tool steps in `os/windows/<tool>/`) and links the dot files of `home/common` and `home/windows` (`deploy.ps1`, which can also be run alone). Run both scripts from the clone in WSL, which the dot files are linked to: from anywhere else, `setup.ps1` only installs WSL and stops.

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

5. In the Linux shell, run `setup.sh`. It needs a running Docker, which these steps do not install yet ([#155](https://github.com/soullivaneuh/dotfiles/issues/155)): without it, it stops at `make init`. When it ends, open a new shell: Windows does not need the reboot it asks for.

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

The files live in one home tree per environment: `home/common` (Linux and Windows), `home/linux` and `home/windows`. On a clone made before this layout, `make deploy` moves the content of the formerly linked directories (`.config`, `.gnupg`, `.vendor`) from the repository to the home directory. The former `.gruvbox-contrib` submodule directory stays at the root as an untracked directory, and `~/.vendor/gruvbox-rofi.back` is the former `gruvbox-rofi` one: both can be removed.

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

`dnsTunneling=true` and `autoProxy=true`, which the `mirrored` setup used, are not needed: both are on by default, and nothing depends on them here (under `consomme`, WSL uses the DNS server of the LAN, not the tunnel; and no HTTP proxy is configured in Windows, so there is nothing to copy). Keep `autoProxy` if your Windows uses an HTTP proxy.

The `router` ports are published on `127.0.0.1` only: Docker's default publication on `[::]` too is not relayed to Windows in `consomme` mode.

Only `consomme` under a VPN has been tested.
