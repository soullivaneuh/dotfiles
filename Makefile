# Source: https://github.com/b4b4r07/dotfiles/blob/master/Makefile

DOTPATH    := $(realpath $(dir $(lastword $(MAKEFILE_LIST))))
LINUX_HOME := $(DOTPATH)/home/linux

.DEFAULT_GOAL := help

all:

deploy: ## Link the dot files to the home directory, file by file
	@echo '==> Start to deploy dotfiles to home directory.'
	@echo ''
	@sh $(DOTPATH)/deploy.sh
	@# Built aside: a missing include (submodule not checked out) must not truncate the current file.
	cd $(LINUX_HOME) && { cat `grep '#include' .Xresources | cut -d' ' -f2 | tr -d '"'` && grep -v '#include' .Xresources; } > $(HOME)/.Xdefaults.new \
		&& mv $(HOME)/.Xdefaults.new $(HOME)/.Xdefaults \
		|| { rm -f $(HOME)/.Xdefaults.new; exit 1; }

init: ## Setup environment settings
	@DOTPATH=$(DOTPATH) sh $(DOTPATH)/init.sh

update: ## Fetch changes for this repo
	git diff --exit-code
	git pull --rebase
	git submodule init
	git submodule update
	git submodule foreach git pull origin master

install: update deploy init ## Run make update, deploy, init
	@exec $$SHELL

clean: ## Remove the links to the dot files
	@echo 'Remove dot files links from your home directory...'
	@sh $(DOTPATH)/deploy.sh --clean

help: ## Self-documented Makefile
	@grep -E '^[a-zA-Z_-]+:.*?## .*$$' $(MAKEFILE_LIST) \
		| sort \
		| awk 'BEGIN {FS = ":.*?## "}; {printf "\033[36m%-30s\033[0m %s\n", $$1, $$2}'
