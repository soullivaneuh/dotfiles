#!/usr/bin/env sh
# Link the dot files of this repository into the home directory, file by file.
#
#   deploy.sh          create the links (and remove the dangling ones)
#   deploy.sh --clean  remove the links created by this script
#
# The files are the ones tracked by git in the home trees of this repository
# (home/common, home/linux), so the directories of the home directory (~/.config, ~/.gnupg...)
# stay real directories: the state of the applications never ends up in this
# repository. A submodule is linked as a whole directory. The path of a file in
# the repository is its path in the home directory, below home/<environment>/.

# The home trees to deploy, in this order.
HOME_TREES="home/common home/linux"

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

# Print the first of $1 and its parents, below ~, that is a link into the repository.
repo_link() {
  candidate="$1"
  while [ "${candidate}" != "${HOME}" ] && [ "${candidate}" != / ]; do
    if [ -L "${candidate}" ] && in_repo "$(cd "${candidate}" 2>/dev/null && pwd -P)"; then
      printf '%s\n' "${candidate}"
      return 0
    fi
    candidate="$(dirname "${candidate}")"
  done
  return 1
}

# The tracked files to link, as paths of the repository (a submodule is one path).
list_files() {
  for tree in ${HOME_TREES}; do
    git -C "${DOTPATH}" -c core.quotepath=off ls-files "${tree}"
  done
}

# The path in the home directory of a path of the repository: home/linux/.zshrc -> .zshrc
home_path() {
  printf '%s\n' "${1#home/*/}"
}

link() {
  repo="$1"
  path="$(home_path "${repo}")"
  src="${DOTPATH}/${repo}"
  dst="${HOME}/${path}"
  parent="$(dirname "${dst}")"

  # A directory is a submodule, without .git until it is checked out.
  if [ -d "${src}" ] && [ ! -L "${src}" ] && [ ! -e "${src}/.git" ]; then
    warn "${repo} is not checked out, not linking ${path} (git submodule update --init)"
    return
  fi

  # A parent that is still a link to a directory of the repository (the former
  # layout of this script) would put the file, and the directories created for
  # it, in the repository: check before creating anything.
  if linked="$(repo_link "${parent}")"; then
    warn "${linked} is a link into the repository, not linking ${path} (replace it by a real directory)"
    return
  fi
  mkdir -p "${parent}" || { warn "cannot create ${parent}"; return; }

  if [ -L "${dst}" ]; then
    current="$(readlink "${dst}")"
    [ "${current}" = "${src}" ] && return
    if ! in_repo "${current}"; then
      warn "${dst} is a link to ${current}, leaving it"
      return
    fi
  # A directory is left, unless it is the former checkout of a submodule: that one is moved away, like a file.
  elif [ -d "${dst}" ] && ! { [ -d "${src}" ] && [ -f "${dst}/.git" ]; }; then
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
  repo="$1"
  path="$(home_path "${repo}")"
  dst="${HOME}/${path}"
  # The former layout linked the file from the root of the repository.
  if [ -L "${dst}" ]; then
    case "$(readlink "${dst}")" in
      "${DOTPATH}/${repo}" | "${DOTPATH}/${path}") rm "${dst}" && printf 'unlink %s\n' "${path}" ;;
    esac
  fi
}

# Every directory above a deployed file, ~ excluded, the parents first.
deployed_dirs() {
  while IFS= read -r repo; do
    dir="$(dirname "$(home_path "${repo}")")"
    while [ "${dir}" != "." ]; do
      printf '%s\n' "${HOME}/${dir}"
      dir="$(dirname "${dir}")"
    done
  done < "${list}" | sort -u
}

# The former layout linked whole directories (~/.config -> <repository>/.config). What they still hold is the
# untracked state of the applications, private keys included: move it to the home directory, delete nothing.
# A failure is reported when linking, as the link is then still there.
migrate_former_dirs() {
  deployed_dirs |
    while IFS= read -r dir; do
      [ -L "${dir}" ] || continue
      former="${DOTPATH}/${dir#"${HOME}"/}"
      [ "$(readlink "${dir}")" = "${former}" ] && [ -d "${former}" ] || continue
      [ -z "$(git -C "${DOTPATH}" ls-files "${former}")" ] || continue
      rm "${dir}" || continue
      if mv "${former}" "${dir}"; then
        printf 'moved %s to %s\n' "${former}" "${dir}"
      else
        [ -e "${dir}" ] || ln -s "${former}" "${dir}"
      fi
    done
}

# Links of the home directory to a file that does not exist anymore.
remove_dangling() {
  { printf '%s\n' "${HOME}"; deployed_dirs; } |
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

# A path present in several trees would be linked to the last one: refuse it (not when cleaning, which must stay possible).
duplicates="$(while IFS= read -r repo; do home_path "${repo}"; done < "${list}" | sort | uniq -d)"
if [ -n "${duplicates}" ] && [ "${action}" = link ]; then
  printf 'deploy: present in several home trees:\n%s\n' "${duplicates}" >&2
  exit 1
fi

# First, what the former layout left: the links to directories, then the dangling links (they would make mkdir fail).
[ "${action}" = link ] && migrate_former_dirs
remove_dangling

while IFS= read -r path; do
  "${action}" "${path}"
done < "${list}"

# ~/p (the projects folder) must exist: deploy.ps1 links %USERPROFILE%\p to it from Windows.
if [ "${action}" = link ]; then
  mkdir -p "${HOME}/p" || warn "cannot create ${HOME}/p"
fi

[ "${failures}" -eq 0 ]
