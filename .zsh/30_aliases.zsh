alias archive="arc archive"
alias unarchive="arc unarchive"
alias compress="arc compress"
alias extract="arc extract"
alias files="ranger"
alias f="files"
alias find="bfs"
alias https="http --default-scheme=https"
alias m="make"
alias mux="tmuxifier"
alias p="pwd"
alias gs="git status && echo && git brv"
alias gb="g brv"
alias gt="git tag | head"
alias mr="lab mr"
alias my_ip="ip route get 8.8.8.8 | sed -n '/src/{s/.*src *\([^ ]*\).*/\1/p;q}'"

# Just typing the file path without command will open them with vim
alias -s {php,yml,yaml}=vim

alias zshreload="source $HOME/.zshrc"

alias -g G='| grep -i' # ls G file_to_match
