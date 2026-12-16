# Personal dotfiles

Here is my personal dotfiles and a way to run one command installation.

## Installation

Command line environment (Debian/Ubuntu, uses `apt`):

```
git clone https://github.com/soullivaneuh/dotfiles.git ~/p/github.com/soullivaneuh/dotfiles
cd ~/p/github.com/soullivaneuh/dotfiles
sh setup.sh
```

`setup.sh` is the entry point of the command line environment. Everything specific to a platform lives in `os/`.

### Linux desktop (Ubuntu)

Optional: Regolith (i3), fonts, terminals, Chrome, Docker and Podman.

```
sh os/linux-desktop.sh
```

### Windows

From a PowerShell session, install the applications (via `winget`), then link the dot files of `home/common` and `home/windows` (`deploy.ps1`, which can be run alone; it needs Developer Mode or an elevated shell):

```
.\os\windows.ps1
```

It also sets the Gruvbox desktop theme: dark mode and accent through the registry, then the taskbar and Start menu styles through [Windhawk](https://windhawk.net) (`os\windows\windhawk`, one UAC prompt; to run alone: `.\os\windows\windhawk\setup.ps1`). Windhawk is the 2.0 beta for now, as it is the first version with a command line interface.

## Update

On an already cloned repository, `make update` fetches the changes (`git pull --rebase`, submodules included) and `make deploy` links the dot files to the home directory:

```
cd ~/p/github.com/soullivaneuh/dotfiles
make update deploy
```

`make update` stops if the working tree has local changes. The first interactive zsh shell after a reboot runs both commands by itself.

The files live in one home tree per environment: `home/common` (Linux and Windows), `home/linux` and `home/windows`. On a clone made before this layout, the former submodule directories (`.gruvbox-contrib`, `.vendor`) stay at the root as untracked directories after the update: remove them once `make deploy` has run.

For more information about the available commands:

```
make help
```
