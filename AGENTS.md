# AGENTS.md

Guidance for AI coding agents working in this repository.

## What this repo is

Personal dotfiles for a Debian/Ubuntu machine (also WSL), cloned at `~/p/github.com/soullivaneuh/dotfiles` (the path is hardcoded in `.zshrc` and `setup.sh`). There is no build or test suite; changes are shell scripts, config files and a small Docker stack.

## Commands

- `make deploy`: link the dot files into `$HOME` (runs `deploy.sh`, then builds `~/.Xdefaults` from `home/linux/.Xresources`).
- `make update`: `git diff --exit-code` (fails on a dirty tree), `git pull --rebase`, then updates submodules. The first interactive zsh after a reboot runs `make update deploy` by itself (`.zshrc`, lock in `/tmp/$USER/zsh/update.lock`).
- `make init`: runs `init.sh` (gruvbox xfce4 themes, then `docker compose` pull/build/up of `.stack.yml` as project `desktop`). Needs a running Docker daemon.
- `make clean` / `sh deploy.sh --clean`: remove the links created by deploy.
- `sh setup.sh`: full bootstrap of a fresh machine (apt packages, ghq, keybase/GPG, zplug, tpm, nvm, rvm, Claude Code). `os/linux-desktop.sh` and `os/windows.ps1` are the platform-specific extras (provisioning only: nothing under `os/` is linked).
- `.\deploy.ps1` (Windows, PowerShell): the counterpart of `deploy.sh` for `home/common` and `home/windows`, linked into `%USERPROFILE%` (`-Clean` removes the links). Like `deploy.sh`, it links only the tracked files (it needs `git`, installed by `os/windows.ps1`).

## Architecture

### Deployment (`deploy.sh`)
The repository holds one home tree per environment under `home/`: `home/common` (shared by Linux/WSL and Windows, e.g. `.claude`), `home/linux` and `home/windows` (mirrors `%USERPROFILE%`, `AppData` included; deployed by `deploy.ps1`, not by `deploy.sh`). The path of a file below `home/<environment>/` is its path in `$HOME`; the same path in two trees makes `deploy.sh` fail. Links are made **file by file** for every tracked path of the trees listed in `HOME_TREES` (`deploy.sh`), so `~/.config`, `~/.gnupg`, etc. stay real directories and app state never lands in the repo. A submodule is linked as a whole directory. Consequences when adding files:
- A new tracked file below `home/common/` or `home/linux/` is linked on the next `make deploy`. What is outside `home/` (Makefile, README, AGENTS.md, CLAUDE.md, the scripts, `.stack.yml`, `.services/`, `os/`, `.gitignore`, `.gitmodules`, `.editorconfig`) is never deployed.
- An existing real file in `$HOME` is moved to `<file>.back`; links pointing into the repo whose target vanished are removed.
- A directory linked into the repo by the former layout (`~/.config`, `~/.gnupg`...) is replaced by a real directory: its untracked content is moved to `$HOME`.
- Only tracked files are deployed, so a new file must be `git add`ed before `make deploy` picks it up.

### Shell startup chain
In `home/linux`, `PATH` is defined only in `.pathrc` (POSIX-only), sourced by both `.profile` (login, may run under dash; `.zprofile` is a symlink to it) and `.zshenv` (non-login zsh, e.g. `ssh host cmd`). `.shrc` is sourced by `.zshrc` and, like `.profile`, must stay POSIX-compatible. `.zshrc` loads zplug (`.zsh/zplug.zsh`), then the numbered `.zsh/NN_*.zsh` files, and finally optional machine-local overrides `~/.zshrc.local` and `~/.profile.local` (not tracked). `.zsh/bin` is on `PATH`.

### Local services stack (`.stack.yml` + `.services/`)
Compose project `desktop`, started by `init.sh`. Each service in `.services/<name>/` has a `Dockerfile` and a `rootfs/` copied into the image:
- `router`: Traefik with the Docker provider; its `defaultRule` in `traefik.yml` derives hosts: `<service>.localhost` for this project, `<service>.<project>.localhost` for other compose projects, `<container>.c.localhost` for non-compose containers. The Traefik API is on `router.localhost`.
- `dns`: CoreDNS forwarder on port 53.
- `home`: nginx static page (`index.html`, `hosts.js`, `theme.js`) listing the hosts, built from Traefik's routers API, which nginx proxies at `/api/http/routers`. It also proxies `/favicon?host=...` to the `favicon` service.
- `favicon`: small Python server that resolves a host's icon by fetching its page through the `router` container (only `*.localhost` hosts are ever contacted).
- `portainer`, `whoami`: stock images.

Images and tags are pinned in the Dockerfiles/`.stack.yml`; bump them explicitly.

The stack is reached from a Windows browser through the WSL relay of `localhost`, so it depends on the WSL network mode (`networkingMode` in `C:\Users\<user>\.wslconfig`, not tracked: it depends on the machine and its VPN):
- `router` publishes its ports on `127.0.0.1` only. Docker's default dual-stack publication (`0.0.0.0` and `[::]`) is not relayed to Windows in `consomme` mode (`127.0.0.1` refused, `[::1]` timing out).
- Under a VPN that blocks the default `nat` mode (no access outside from WSL), `consomme` is the mode that works on the maintainer's machine: outside access through the VPN and the web interfaces reachable from Windows. `mirrored` also gives outside access, but the Hyper-V firewall of WSL (default inbound action `Block`) blocks every Windows to WSL connection, the stack included. Opening it needs administrator rights on Windows.
- Without a VPN, `nat` is enough. A WSL version that does not know `consomme` falls back to `nat`. The stack was only tested in `consomme`.

## Conventions
- Editor settings are in `.editorconfig`; keep scripts `sh`-compatible unless they are zsh/bash-specific files.
- Everything written on the hosting platform (pull request titles and bodies, issues, review comments and replies) is in English, whatever the language of the conversation with the agent. CodeRabbit reads this file, among others, as a guideline.
- Git config: what is shared by Linux/WSL and Windows is in `home/common/.gitconfig.d/common.gitconfig`, included first by `home/linux/.gitconfig` and `home/windows/.gitconfig`, which keep only what is specific to their environment. The shared file must work with Git for Windows: no zsh, no dashed command (`git-add`), no Linux-only tool, and `**/` rather than `~/` to match a path of `gitdir`.

## Merge requests
The general rules (one branch and PR per point, atomic signed commits, body template, merge commit, history review) are in `home/common/.claude/CLAUDE.md` of this repository. It is loaded as the global `~/.claude/CLAUDE.md` only once `make deploy` has linked it: in a clone where it has not run (CI, cloud session), read that file first. The rules are not repeated here, and this section wins if the two ever differ. Specific to this repository:
- `review(...)` commits (see the global file) are temporary: no hook or CI of this repository restricts the commit types, and they are always folded into the commit they fix at the history review.
- A PR that changes a provisioning step (`os/`, `deploy.ps1`): parse-check the PowerShell (`[System.Management.Automation.Language.Parser]::ParseFile`), test the step on a copy of the target config, and say what was not run.
- A step that changes the real machine (registry, installs, application config) needs the user's explicit yes first, a backup of the file, and the application closed; the user then checks the result.
- Windows tools reach the WSL clone through `\\wsl.localhost\...`, where Git for Windows refuses the repository ("dubious ownership"): `deploy.ps1` handles git's `safe.directory` for its own calls, and `home/windows/.gitconfig` (linked as `~\.gitconfig`) trusts the WSL roots (`\\wsl.localhost\*`, all distros) for everyday use. As that file is a link into the repository, `git config --global` on Windows writes into it: commit or revert what lands there.
- The links `deploy.ps1` creates cannot be followed by WSL `ls` (check them from PowerShell).
