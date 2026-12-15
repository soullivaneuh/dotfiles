#!/usr/bin/env sh

# @see https://github.com/morhetz/gruvbox-contrib/tree/master/xfce4-terminal
mkdir --parent ${HOME}/.local/share/xfce4/terminal/colorschemes
ln --symbolic --force ${HOME}/.gruvbox-contrib/xfce4-terminal/*.theme \
    ${HOME}/.local/share/xfce4/terminal/colorschemes/

if ! docker compose version >/dev/null 2>&1; then
  echo "Error: docker with the compose plugin is not installed (see os/linux-desktop.sh)." >&2
  exit 1
fi
if ! docker info >/dev/null 2>&1; then
  echo "Error: cannot reach the docker daemon (is it running? is your user in the docker group?)." >&2
  exit 1
fi

compose="docker compose --project-name desktop --file ${HOME}/.stack.yml"
${compose} pull
${compose} build --pull
${compose} up --remove-orphans --detach

echo "Enjoy!"
