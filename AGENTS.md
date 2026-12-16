# AGENTS.md

Guidance for AI coding agents working in this repository.

## What this repo is

Personal dotfiles for a Debian/Ubuntu machine (also WSL), cloned at `~/p/github.com/soullivaneuh/dotfiles` (the path is hardcoded in `.zshrc` and `setup.sh`). There is no build or test suite; changes are shell scripts, config files and a small Docker stack.

## Commands

- `make deploy`: link the dot files into `$HOME` (runs `deploy.sh`, then builds `~/.Xdefaults` from `home/linux/.Xresources`).
- `make update`: `git diff --exit-code` (fails on a dirty tree), `git pull --rebase`, then updates submodules. The first interactive zsh after a reboot runs `make update deploy` by itself (`.zshrc`, lock in `/tmp/$USER/zsh/update.lock`).
- `make init`: runs `init.sh` (gruvbox xfce4 themes, then `docker compose` pull/build/up of `.stack.yml` as project `desktop`). Needs a running Docker daemon.
- `make clean` / `sh deploy.sh --clean`: remove the links created by deploy.
- `sh setup.sh`: full bootstrap of a fresh machine (apt packages, ghq, keybase/GPG, zplug, tpm, nvm, rvm, Claude Code). `os/linux-desktop.sh` and `os/windows.ps1` are the platform-specific extras (provisioning only: nothing under `os/` is linked). `os/windows.ps1` runs `os/windows/windhawk/setup.ps1`, which installs Windhawk 2.0 beta (pinned URL and SHA256) and applies the Gruvbox styles of `os/windows/windhawk/<mod id>.json` with `windhawk-cli.exe`: the nested JSON is flattened and merged into the defaults of the mod, as `mod settings write` replaces all the settings.
- `.\deploy.ps1` (Windows, PowerShell): the counterpart of `deploy.sh` for `home/common` and `home/windows`, linked into `%USERPROFILE%` (`-Clean` removes the links). Like `deploy.sh`, it links only the tracked files (it needs `git`, installed by `os/windows.ps1`).

## Architecture

### Deployment (`deploy.sh`)
The repository holds one home tree per environment under `home/`: `home/common` (shared by Linux/WSL and Windows, e.g. `.claude`), `home/linux` and `home/windows` (mirrors `%USERPROFILE%`, `AppData` included; deployed by `deploy.ps1`, not by `deploy.sh`). The path of a file below `home/<environment>/` is its path in `$HOME`; the same path in two trees makes `deploy.sh` fail. Links are made **file by file** for every tracked path of the trees listed in `HOME_TREES` (`deploy.sh`), so `~/.config`, `~/.gnupg`, etc. stay real directories and app state never lands in the repo. A submodule is linked as a whole directory. Consequences when adding files:
- A new tracked file below `home/common/` or `home/linux/` is linked on the next `make deploy`. What is outside `home/` (Makefile, README, AGENTS.md, CLAUDE.md, the scripts, `.stack.yml`, `.services/`, `os/`, `.gitignore`, `.gitmodules`, `.editorconfig`) is never deployed.
- An existing real file in `$HOME` is moved to `<file>.back`; links pointing into the repo whose target vanished are removed.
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

## Conventions
- Commits use Conventional Commits (`feat(home): ...`, `fix(...)`), via commitizen (`.czrc`); PRs are merged with merge commits.
- Editor settings are in `.editorconfig`; keep scripts `sh`-compatible unless they are zsh/bash-specific files.
