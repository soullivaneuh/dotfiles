source ~/.shrc

# Interactive settings, read by oh-my-zsh and the zplug plugins when they load.
HYPHEN_INSENSITIVE="true"
HIST_STAMPS="yyyy-mm-dd"
ZSH_AUTOSUGGEST_HIGHLIGHT_STYLE='fg=10'

export EMOJI_CLI_KEYBIND="^e"

export ZPLUG_THREADS=64

setopt HIST_IGNORE_ALL_DUPS
setopt HIST_SAVE_NO_DUPS
setopt HIST_REDUCE_BLANKS

TMP_PATH=/tmp/${USER}/zsh
UPDATE_LOCK=${TMP_PATH}/update.lock
mkdir --parent ${TMP_PATH}
if [[ ! -f ${UPDATE_LOCK} ]]; then
  touch ${UPDATE_LOCK}
  echo "Update: Dotfiles"
  (cd ~/p/github.com/soullivaneuh/dotfiles && make update deploy)
fi

# zplug and tpm are installed by setup.sh.
LOAD_FLAGS=""
if [[ -r ~/.zplug/init.zsh ]]; then
  export ZPLUG_LOADFILE=~/.zsh/zplug.zsh
  source ~/.zplug/init.zsh

  if ! zplug check --verbose; then
    LOAD_FLAGS="--verbose"
    zplug install
  fi
else
  echo "zplug is not installed: run setup.sh" >&2
fi

if [[ -f ~/.zshrc.local ]]; then
  source ~/.zshrc.local
fi

if (( $+functions[zplug] )); then
  zplug load ${LOAD_FLAGS}
fi

source ~/.alias

export NVM_DIR="$HOME/.nvm"
[ -s "$NVM_DIR/nvm.sh" ] && \. "$NVM_DIR/nvm.sh"  # This loads nvm
[ -s "$NVM_DIR/bash_completion" ] && \. "$NVM_DIR/bash_completion"  # This loads nvm bash_completion

autoload -U +X bashcompinit && bashcompinit
complete -o nospace -C /usr/bin/terraform terraform

# bun completions
[ -s "$HOME/.bun/_bun" ] && source "$HOME/.bun/_bun"
