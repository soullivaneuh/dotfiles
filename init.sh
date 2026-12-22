#!/usr/bin/env sh

# Set by "make init"; the repository of this script otherwise.
DOTPATH="${DOTPATH:-$(cd "$(dirname "$0")" && pwd)}"

# @see https://github.com/morhetz/gruvbox-contrib/tree/master/xfce4-terminal
mkdir --parent ${HOME}/.local/share/xfce4/terminal/colorschemes
ln --symbolic --force "${DOTPATH}"/home/linux/.gruvbox-contrib/xfce4-terminal/*.theme \
    ${HOME}/.local/share/xfce4/terminal/colorschemes/

if ! docker compose version >/dev/null 2>&1; then
  echo "Error: docker with the compose plugin is not available (native Linux: see os/linux-desktop.sh; WSL: see the README)." >&2
  exit 1
fi
if ! docker info >/dev/null 2>&1; then
  echo "Error: cannot reach the docker daemon (is it running? is your user in the docker group?)." >&2
  exit 1
fi

compose="docker compose --project-name desktop --file ${DOTPATH}/.stack.yml"
${compose} pull
${compose} build --pull
${compose} up --remove-orphans --detach

echo "Enjoy!"
