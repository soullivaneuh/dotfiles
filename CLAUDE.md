# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

Personal dotfiles of a Debian/Ubuntu (WSL included) machine, plus a Docker stack that gives the machine its `*.localhost` services. There is no test suite or linter: check what you touch (`sh -n deploy.sh`, `zsh -n .zshrc`, `docker compose --project-name desktop --file .stack.yml config --quiet`).

## Commands
- `sh setup.sh`: install a new machine (apt packages, ghq, zplug, tpm, deploy, Keybase, nvm...). `sh os/linux-desktop.sh` and `os/windows.ps1` are the optional platform parts.
- `make deploy`: link the dot files into `$HOME`. `make update`: `git pull --rebase` and the submodules; it fails if the working tree is dirty. `make clean` removes the links. `.zshrc` runs `make update deploy` itself once per boot.
- `make init`: pull, build and start the Docker stack, project name `desktop` (`init.sh`, which also links the xfce4 Gruvbox themes). It recreates the containers of the user's real stack: do not run it to test; use an isolated project instead.

## Deployment (`deploy.sh`)
- The files are the ones tracked by git, linked **one by one** into real directories of `$HOME`, so the state of applications (`~/.config`, `~/.gnupg`...) never lands in the repository. Submodules are linked as directories. What is not home configuration is listed once at the top of the script (Makefile, scripts, `os/`, `.stack.yml`, `.services/`, `.gitignore`, this file...): add a new non-home file there, or it ends up in `~`.
- A real file in the way is moved to `<name>.back`, never overwritten. A parent directory that is still a link into the repository is refused (it would turn tracked files into links to themselves). Dangling links to the repository are removed.
- Shell config layers: `.profile` is POSIX `sh`; `.alias` is shell-agnostic; `.zshrc` (zplug, plugins in `.zsh/zplug.zsh`) and the other zsh files come on top. zplug and tpm are cloned by `setup.sh`, not at shell start.

## The stack (`.stack.yml`, `.services/*`)
- Services are built from `.services/<name>/` (`Dockerfile` + `rootfs/` copied into the image). Image versions are pinned in the Dockerfiles and the compose file, never through variables.
- **router** is Traefik with the docker provider. Its `defaultRule` (`.services/router/rootfs/etc/traefik/traefik.yml`) gives `<service>.localhost` to the base project `desktop`, `<service>.<project>.localhost` to the other compose projects, and `<container>.c.localhost` to containers not started by compose. It is a folded YAML scalar: every Go template action needs the `{{-`/`-}}` trim markers, or spaces and newlines end up in the rule and the routers become `disabled`. The services that must not be routed (`dns`, `favicon`) carry `traefik.enable=false`.
- **home** (`home.localhost`) is an nginx page listing the hosts. `hosts.js` reads `/api/http/routers`, which nginx proxies to Traefik's API, parses the `Host(...)` rules (Go string literals, `&&`, `||`, `!`) and groups the hosts by project. nginx resolves the upstream names at request time (variable in `proxy_pass` + Docker's resolver `127.0.0.11`) so it starts even if the other containers are not up. It sends `Cache-Control: no-cache`.
- **favicon** (`/favicon?host=<name>.localhost`, Python standard library) fetches the page of a host through `router:80` with the `Host` header: a container cannot reach the other services by their `*.localhost` names, and generic favicon services refuse private addresses. It only ever contacts the router.
- **dns** is a CoreDNS forwarder published on port 53; **whoami** and **portainer** are plain images.
- On this WSL, `docker` may be missing from the PATH of a non-interactive shell: it lives in `/mnt/wsl/docker-desktop/cli-tools/usr/bin`.

## Conventions
- Commit and PR text in English. Commits are signed with an SSH key read through Keybase (`~/.ssh/id_ed25519.pub` links into `/keybase`): a commit fails if Keybase is stopped.
- One PR per topic. Commits are atomic and each one must bring something concrete on its own (no commit that only adds something not used yet), with the main commit last in the history. Colors follow the Gruvbox palette, light and dark.
- Running Python in the repository writes `__pycache__/`, which `.gitignore` covers; never commit it.
