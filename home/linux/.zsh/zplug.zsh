zplug 'zplug/zplug', hook-build:'zplug --self-manage'

# zplug installs and updates oh-my-zsh, which loads its own plugins: only its loader can skip their aliases (ours: ~/.alias).
zstyle ':omz:*' aliases no
zstyle ':omz:update' mode disabled
plugins=(
  capistrano
  docker
  docker-compose
  emoji
  fzf
  git-extras
  helm
  kubectl
  sudo
)
# Before the other plugins, as it resets the key bindings: zplug keeps no order between those of a same defer level.
zstyle ':zplug:tag' defer 1
zplug "robbyrussell/oh-my-zsh", use:"oh-my-zsh.sh", defer:0

zplug "~/.zsh", from:local, use:"*_*.zsh", defer:3

zplug "b4b4r07/emoji-cli"
zplug "junegunn/fzf", at:0.29.0, use:"shell/*.zsh", defer:2
zplug "kubernetes/kompose", from:gh-r, as:command
zplug "motemen/ghq", use:"zsh"
zplug "mrowa44/emojify", as:command

zplug "paulirish/git-open", if:"which git"
zplug "zsh-users/zsh-autosuggestions"
zplug "zsh-users/zsh-completions"
zplug "zsh-users/zsh-syntax-highlighting", defer:3

zplug "mafredri/zsh-async", from:github, defer:0 # used by pure: themes are loaded before the level 1
zplug "sindresorhus/pure", use:pure.zsh, from:github, as:theme
