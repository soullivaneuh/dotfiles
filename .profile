# shellcheck shell=bash
# Global configuration and init.

# PATH: the only place where it is defined.
# Read at session start, before any shell is chosen, so keep this block
# POSIX-only. Entries already present are not added twice.
path_prepend() { case ":${PATH}:" in *":$1:"*) ;; *) PATH="$1:${PATH}" ;; esac; }
path_append() { case ":${PATH}:" in *":$1:"*) ;; *) PATH="${PATH}:$1" ;; esac; }

export GOPATH="${HOME}/go"
export BUN_INSTALL="${HOME}/.bun"
export PNPM_HOME="${HOME}/.local/share/pnpm"

# Prepended in reverse order: the last one has the highest priority.
path_prepend "${HOME}/.cargo/bin"
path_prepend "${HOME}/.gem/bin"
path_prepend "${HOME}/.zsh/bin"
path_prepend "${HOME}/.config/composer/vendor/bin"
path_prepend "/usr/local/go/bin"
path_prepend "${HOME}/bin"
path_prepend "${BUN_INSTALL}/bin"
path_prepend "${PNPM_HOME}"

path_append "${GOPATH}/bin"
path_append "${HOME}/.rvm/bin"
path_append "${HOME}/.local/bin"

unset -f path_prepend path_append
export PATH

export TERMINAL="alacritty"
export EDITOR="vi"
export VISUAL="view"
export FILE="ranger"
export READER="zathura"

export LESS="-R --no-init --quit-if-one-screen"
# @see https://unix.stackexchange.com/a/501164/173927
export LESS_TERMCAP_mb=$'\e[6m'
export LESS_TERMCAP_md=$'\e[34m'
export LESS_TERMCAP_us=$'\e[4;32m'
export LESS_TERMCAP_so=$'\e[1;31m'
export LESS_TERMCAP_me=$'\e[m'
export LESS_TERMCAP_ue=$'\e[m'
export LESS_TERMCAP_se=$'\e[m'

# NPM settings
# @see https://docs.npmjs.com/cli/using-npm/config
export npm_config_prefer_offline="true"
export npm_config_audit="false"
export npm_config_fund="false"

if [[ -f ~/.profile.local ]]; then
  source ~/.profile.local
fi

eval "$(hub alias -s)"

# Default numlock activation.
if [[ -x "$(command -v numlockx)" ]]; then
  numlockx on
fi

if [[ -f ~/.screenlayout/default.sh ]]; then
  sh ~/.screenlayout/default.sh
fi

[ "$(tty)" = "/dev/tty1" ] && ! pgrep -x i3 >/dev/null && exec startx

[[ -s "$HOME/.rvm/scripts/rvm" ]] && source "$HOME/.rvm/scripts/rvm" # Load RVM into a shell session *as a function*

if [[ -f "$HOME/.cargo/env" ]]; then
  . "$HOME/.cargo/env"
fi
