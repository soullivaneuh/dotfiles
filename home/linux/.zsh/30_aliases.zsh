# Just typing the file path without command will open them with vim
alias -s {php,yml,yaml}=vim

alias zshreload="source $HOME/.zshrc"

alias -g G='| grep -i' # ls G file_to_match

# With the dates. Here rather than in ~/.alias: the function comes from oh-my-zsh (lib/history.zsh).
alias history="omz_history -i"
