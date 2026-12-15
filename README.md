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

From a PowerShell session, install the applications (via `winget`) and Claude Code:

```
.\os\windows.ps1
```

### Manual

On your home directory (or anywhere else):

```
git clone git@github.com:Soullivaneuh/dotfiles.git
cd dotfiles
make install
```

For more information about the available commands:

```
make help
```
