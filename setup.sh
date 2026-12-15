#!/usr/bin/env sh
set -e
. /etc/os-release

sudo apt-get update
sudo apt-get dist-upgrade --yes
# Programation languages
sudo apt-get install --yes \
  php-cli \
  composer \
  golang-go \
  ruby \
  ruby-bundler
# Utilities
sudo apt-get install --yes \
  asciinema \
  atool \
  bfs \
  btop \
  colordiff \
  curl \
  expect \
  fzf \
  gh \
  git-extras \
  glab \
  gnupg2 \
  gpg \
  htop \
  httpie \
  jq \
  make \
  net-tools \
  ripgrep \
  screenfetch \
  ssh-audit \
  subversion \
  tmux \
  unzip \
  vim \
  wget \
  zsh

# GHQ
ghq_tmp="$(mktemp --directory)"
wget --output-document "${ghq_tmp}/ghq.zip" https://github.com/x-motemen/ghq/releases/download/v1.12.0/ghq_linux_amd64.zip
unzip -o "${ghq_tmp}/ghq.zip" -d "${ghq_tmp}"
sudo install -m755 "${ghq_tmp}/ghq_linux_amd64/ghq" /usr/local/bin/ghq
rm -rf "${ghq_tmp}"

# Keybase
curl --remote-name https://prerelease.keybase.io/keybase_amd64.deb
sudo apt-get install --yes ./keybase_amd64.deb
rm -f keybase_amd64.deb

git submodule init
git submodule update
git remote set-url origin git@github.com:soullivaneuh/dotfiles.git
CONFIG_PATH="${HOME}/.config"
if [ -d ${CONFIG_PATH} ]; then
  mv ${CONFIG_PATH} ${CONFIG_PATH}.back
fi
make deploy init
if [ -d ${CONFIG_PATH}.back ]; then
  echo "Backup old .config directory files:"
  for file in ${CONFIG_PATH}.back/*; do
    basefile=$(basename $file)
    echo -n "${basefile} => "
    if [ -e ${CONFIG_PATH}/${basefile} ]; then
      echo "[EXIST]"
      continue
    fi

    cp --recursive $file ${CONFIG_PATH}
    echo "[BACKUP]"
  done
fi
keybase login soullivaneuh || true
if [ -z $(gpg --fingerprint --with-colons | grep -o 04460CD228DF9E0D42F07643992EB6FAFD4E6361) ]; then
  keybase pgp export | gpg --import
  keybase pgp export --secret | gpg --import
  ./gpg-trust.exp FD4E6361
fi
cd -
sudo ln --force --symbolic /run/user/$(id -u)/keybase/kbfs /keybase || true

# zplug, loaded by .zshrc
if [ ! -d "${HOME}/.zplug" ]; then
  git clone https://github.com/zplug/zplug.git "${HOME}/.zplug"
fi

# tpm, the tmux plugin manager, run by .tmux.conf
if [ ! -d "${HOME}/.tmux/plugins/tpm" ]; then
  git clone https://github.com/tmux-plugins/tpm "${HOME}/.tmux/plugins/tpm"
fi

# NVM
curl -o- https://raw.githubusercontent.com/nvm-sh/nvm/v0.42.0/install.sh | bash

# RVM
curl -sSL https://get.rvm.io | bash

# Claude Code
# @see https://code.claude.com/docs/en/setup
curl -fsSL https://claude.ai/install.sh | bash

mkdir --parent --mode=700 "${HOME}/.ssh"

DEPLOY="private/soullivaneuh/deploy"
GHQ_ROOT="${HOME}/p" ghq get keybase://${DEPLOY}
bash "${HOME}/p/${DEPLOY}/deploy.sh"

BIN_PATH="${HOME}/bin"
mkdir --parent ${BIN_PATH}

GIT_SRC="github.com/git/git"
GHQ_ROOT="${HOME}/p" ghq get https://${GIT_SRC}
cd "${HOME}/p/${GIT_SRC}/contrib/diff-highlight" && make && cd -
ln --symbolic --force "${HOME}/p/${GIT_SRC}/contrib/diff-highlight/diff-highlight" "${BIN_PATH}/diff-highlight"

sudo chsh -s /bin/zsh $(whoami)

echo "Please reboot."
