# shellcheck shell=sh
# Global configuration and init.
# Read by the session at login, possibly with dash (/bin/sh), then by zsh via
# .zprofile: keep it POSIX-only.

# PATH, see .pathrc
[ -r "${HOME}/.pathrc" ] && . "${HOME}/.pathrc"

export TERMINAL="alacritty"
export EDITOR="vi"
export VISUAL="view"
export FILE="ranger"
export READER="zathura"
export RIPGREP_CONFIG_PATH="${HOME}/.ripgreprc"

export LESS="-R --no-init --quit-if-one-screen"
# @see https://unix.stackexchange.com/a/501164/173927
esc=$(printf '\033')
export LESS_TERMCAP_mb="${esc}[6m"
export LESS_TERMCAP_md="${esc}[34m"
export LESS_TERMCAP_us="${esc}[4;32m"
export LESS_TERMCAP_so="${esc}[1;31m"
export LESS_TERMCAP_me="${esc}[m"
export LESS_TERMCAP_ue="${esc}[m"
export LESS_TERMCAP_se="${esc}[m"
unset esc

# NPM settings
# @see https://docs.npmjs.com/cli/using-npm/config
export npm_config_prefer_offline="true"
export npm_config_audit="false"
export npm_config_fund="false"

if [ -f ~/.profile.local ]; then
  . ~/.profile.local
fi

# Default numlock activation.
if [ -x "$(command -v numlockx)" ]; then
  numlockx on
fi

if [ -f ~/.screenlayout/default.sh ]; then
  sh ~/.screenlayout/default.sh
fi

[ "$(tty)" = "/dev/tty1" ] && ! pgrep -x i3 >/dev/null && exec startx

# Load RVM into a shell session *as a function* (bash and zsh only).
if [ -n "${BASH_VERSION:-}${ZSH_VERSION:-}" ] && [ -s "$HOME/.rvm/scripts/rvm" ]; then
  . "$HOME/.rvm/scripts/rvm"
fi

if [ -f "$HOME/.cargo/env" ]; then
  . "$HOME/.cargo/env"
fi
