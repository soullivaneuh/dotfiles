#!/bin/sh
# gpg.ssh.program of Git for Windows: signs with the SSH key of WSL, so that no private key is stored on Windows.
# Run by the sh of Git for Windows. Everything but the signature (the verifications) goes to its own ssh-keygen.
#
# Git calls it as: <program> -Y sign -n git -f <key> [-U] <file>, and reads the signature from <file>.sig.
# <key> is ignored: it is a Windows path (or a temporary file), and the key is always ~/.ssh/id_ed25519 of WSL, as in
# user.signingkey of common.gitconfig. The content goes through stdin and stdout, so no path has to be converted.
# The default WSL distribution is used: it must be the one that has the key.

[ "$1 $2" = '-Y sign' ] || exec ssh-keygen "$@"

# The last argument.
for file; do :; done

# Without this, the MSYS layer may rewrite the arguments that look like Unix paths.
export MSYS_NO_PATHCONV=1
# shellcheck disable=SC2016 # $HOME is the one of WSL.
if ! wsl.exe --exec sh -c 'exec ssh-keygen -Y sign -n git -f "$HOME/.ssh/id_ed25519"' <"$file" >"$file.sig"; then
	rm -f "$file.sig"
	echo 'ssh-sign.sh: cannot sign with ~/.ssh/id_ed25519 of the default WSL distribution' >&2
	exit 1
fi
