#!/usr/bin/env sh
# Link the dot files of this repository into the home directory, file by file.
#
#   deploy.sh          create the links (and remove the dangling ones)
#   deploy.sh --clean  remove the links created by this script
#
# The files are the ones tracked by git, so the directories of the home
# directory (~/.config, ~/.gnupg...) stay real directories: the state of the
# applications never ends up in this repository. A submodule is linked as a
# whole directory.

# What is not configuration of the home directory.
is_excluded() {
  case "$1" in
    Makefile | README.md | AGENTS.md | CLAUDE.md | deploy.sh | init.sh | setup.sh | gpg-trust.exp) return 0 ;;
    .gitignore | .gitmodules | .editorconfig) return 0 ;;
    .stack.yml | .services/* | os/*) return 0 ;;
  esac
  return 1
}

# Files an application rewrites through its link when the user changes a setting
# from its interface (Claude Code does so for ~/.claude/settings.json). They are
# made read-only, so that the repository does not drift: the change is then only
# valid for the current session of the application.
is_readonly() {
  case "$1" in
    .claude/settings.json) return 0 ;;
  esac
  return 1
}

DOTPATH="$(cd "$(dirname "$0")" && pwd -P)"
failures=0

warn() {
  printf 'deploy: %s\n' "$*" >&2
  failures=$((failures + 1))
}

# Is $1 inside the repository, once the links are resolved?
in_repo() {
  case "$1" in
    "${DOTPATH}" | "${DOTPATH}"/*) return 0 ;;
  esac
  return 1
}

# The tracked files to link (a submodule is one path).
list_files() {
  git -C "${DOTPATH}" -c core.quotepath=off ls-files |
    while IFS= read -r path; do
      is_excluded "${path}" || printf '%s\n' "${path}"
    done
}

link() {
  path="$1"
  src="${DOTPATH}/${path}"
  dst="${HOME}/${path}"
  parent="$(dirname "${dst}")"

  mkdir -p "${parent}" || { warn "cannot create ${parent}"; return; }
  # A parent that is still a link to a directory of the repository (the former
  # layout of this script) would make the file a link to itself.
  if in_repo "$(cd "${parent}" && pwd -P)"; then
    warn "${parent} is a link into the repository, not linking ${path} (replace it by a real directory)"
    return
  fi

  if [ -L "${dst}" ]; then
    current="$(readlink "${dst}")"
    [ "${current}" = "${src}" ] && return
    if ! in_repo "${current}"; then
      warn "${dst} is a link to ${current}, leaving it"
      return
    fi
  elif [ -d "${dst}" ]; then
    warn "${dst} is a directory, leaving it"
    return
  elif [ -e "${dst}" ]; then
    if [ -e "${dst}.back" ] || [ -L "${dst}.back" ]; then
      warn "${dst} exists and so does ${dst}.back, leaving it"
      return
    fi
    mv "${dst}" "${dst}.back" || { warn "cannot move ${dst}"; return; }
    printf 'moved %s to %s.back\n' "${dst}" "${dst}"
  fi

  ln --symbolic --force --no-dereference "${src}" "${dst}" || { warn "cannot link ${dst}"; return; }
  printf 'link %s\n' "${path}"
}

unlink_one() {
  path="$1"
  dst="${HOME}/${path}"
  if [ -L "${dst}" ] && [ "$(readlink "${dst}")" = "${DOTPATH}/${path}" ]; then
    rm "${dst}" && printf 'unlink %s\n' "${path}"
  fi
}

# Links of the home directory to a file that does not exist anymore.
remove_dangling() {
  # Every directory above a deployed file, ~ included.
  { printf '%s\n' "${HOME}"
    while IFS= read -r path; do
      dir="$(dirname "${path}")"
      while [ "${dir}" != "." ]; do
        printf '%s\n' "${HOME}/${dir}"
        dir="$(dirname "${dir}")"
      done
    done < "${list}"
  } |
    sort -u |
    while IFS= read -r dir; do
      [ -d "${dir}" ] || continue
      in_repo "$(cd "${dir}" && pwd -P)" && continue
      find "${dir}" -maxdepth 1 -type l -lname "${DOTPATH}/*" ! -exec test -e {} \; -print -delete |
        sed 's/^/removed dangling /'
    done
}

case "${1:-}" in
  --clean) action=unlink_one ;;
  "") action=link ;;
  *) printf 'Usage: %s [--clean]\n' "$0" >&2; exit 2 ;;
esac

list="$(mktemp)" || exit 1
trap 'rm -f "${list}"' EXIT
list_files > "${list}"

while IFS= read -r path; do
  "${action}" "${path}"
  if [ "${action}" = link ] && is_readonly "${path}"; then
    chmod a-w "${DOTPATH}/${path}" || warn "cannot make ${path} read-only"
  fi
done < "${list}"

remove_dangling

[ "${failures}" -eq 0 ]
