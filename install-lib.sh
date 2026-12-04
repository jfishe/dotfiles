# shellcheck shell=bash
#
# Shared setup and helpers for install.sh and update.sh. Source it after
# setting STEPS (the number of step headers the script prints).
#
#   DEBUG=1          trace every command (xtrace)
#   COOLDOWN_DAYS=N  skip releases younger than N days (default 7; 0 = newest)

# Exit immediately if a command exits with a non-zero status.
set -o errexit
# The return value of a pipeline is the status of the last command to exit with
# a non-zero status, or zero if no command exited with a non-zero status
set -o pipefail

# Colored xtrace when DEBUG is set.
if [[ -n "${DEBUG:-}" ]]; then
  PS4=$'+\e[33m ${BASH_SOURCE[0]}:${LINENO} \e[0m+ '
  set -o xtrace
fi

# Message helpers. Colors only when stderr is a terminal.
if [[ -t 2 ]]; then
  c_red=$'\e[31m' c_yellow=$'\e[33m' c_bold=$'\e[1m' c_reset=$'\e[0m'
else
  c_red='' c_yellow='' c_bold='' c_reset=''
fi
STEP=0
: "${STEPS:=0}"
step() {
  STEP=$((STEP + 1))
  printf '%s==> [%d/%d] %s%s\n' "$c_bold" "$STEP" "$STEPS" "$*" "$c_reset"
}
info() { printf '    %b\n' "$*" >&2; }
warn() { printf '%s!   %b%s\n' "$c_yellow" "$*" "$c_reset" >&2; }
die() {
  local code=$1
  shift
  printf '%s✗   %b%s\n' "$c_red" "$*" "$c_reset" >&2
  exit "$code"
}

TMP="$(mktemp -d)"

on_error() {
  printf '%s✗   %s:%s: %s failed (exit %s)%s\n' \
    "$c_red" "$4" "$2" "'$3'" "$1" "$c_reset" >&2
}
cleanup() { /usr/bin/rm -rf "${TMP}"; }
trap 'on_error $? $LINENO "$BASH_COMMAND" "${BASH_SOURCE[0]}"' ERR
trap cleanup EXIT
trap 'exit 130' INT TERM

# 'command -v' returns 0 if found, non-zero otherwise
command_exists() { command -v "$1" >/dev/null 2>&1; }

# Run rcm commands with the repository rcrc. Without it (e.g. on a clean
# install where ~/.rcrc is not linked yet) rcm ignores EXCLUDES/SYMLINK_DIRS,
# descends into the vim/ submodules and chokes on file names containing regex
# characters ("grep: Unmatched [", "sed: ... Invalid range end").
rc() { env RCRC="$HOME/.dotfiles/rcrc" "$@"; }

# uv, pixi, go and cargo install into these directories. Add them to PATH now:
# ~/.profile and ~/.zshrc only add the ones that existed when the shell
# started, so on a clean install tools would not be found right after install.
export PATH="$HOME/.local/bin:$HOME/.pixi/bin:$PATH:$HOME/go/bin:$HOME/.cargo/bin"
# profile and zshrc already set PATH: stop the uv, pixi and rustup installers
# from appending to the shell rc files, which are symlinks into ~/.dotfiles.
export UV_NO_MODIFY_PATH=1 PIXI_NO_PATH_UPDATE=1

# ---------------------------------------------------------------------------
# Release cooldown: hold back anything published in the last COOLDOWN_DAYS
# days. Most malicious or broken releases are yanked within that window.
# uv reads exclude-newer from config/uv/uv.toml; pixi global from its manifest
# (set by pixi_cooldown). Go, Nim, cargo and git sources use the helpers below.
# ---------------------------------------------------------------------------
COOLDOWN_DAYS="${COOLDOWN_DAYS:-7}"
# Your own repositories are not held back.
COOLDOWN_EXEMPT_RE='github\.com[:/]jfishe/'
STATE_DIR="${XDG_STATE_HOME:-$HOME/.local/state}/dotfiles"

# Override uv.toml when COOLDOWN_DAYS is not the default.
if [[ $COOLDOWN_DAYS != 7 ]]; then
  export UV_EXCLUDE_NEWER="$COOLDOWN_DAYS days"
fi

# Set the pixi global cutoff. update.sh restores 7d on exit when overridden.
pixi_cooldown() { pixi global exclude-newer set "${1:-$COOLDOWN_DAYS}d" --no-sync; }

# Blobless clone of <url> into $TMP, reused within one run. Prints the path.
_cooldown_clone() {
  local dir
  dir="$TMP/clone/$(basename "$1" .git)"
  if [[ ! -d $dir ]]; then
    git clone -q --filter=blob:none --no-checkout "$1" "$dir" >&2
  fi
  printf '%s\n' "$dir"
}

# Newest commit on <ref> (default HEAD) older than the cooldown.
cooldown_commit() { # <url> [ref] -> sha
  local dir
  dir=$(_cooldown_clone "$1")
  git -C "$dir" rev-list -1 --before="$COOLDOWN_DAYS days ago" "${2:-HEAD}"
}

# Newest release tag (vX.Y.Z or X.Y.Z, no pre-releases) older than the cooldown.
cooldown_tag() { # <url> -> tag
  local dir cutoff
  dir=$(_cooldown_clone "$1")
  cutoff=$(date -d "$COOLDOWN_DAYS days ago" +%s)
  git -C "$dir" for-each-ref --sort=-creatordate \
    --format='%(creatordate:unix) %(refname:short)' refs/tags |
    awk -v c="$cutoff" '$1 <= c && $2 ~ /^v?[0-9]+(\.[0-9]+)*$/ {print $2; exit}'
}

# Installed-revision stamps for builds that cannot report their own version.
stamp_get() { cat "$STATE_DIR/$1.rev" 2>/dev/null || true; }
stamp_set() { mkdir -p "$STATE_DIR" && printf '%s\n' "$2" >"$STATE_DIR/$1.rev"; }

# Move every submodule of <repo>, recursively, to the newest commit of its
# tracked branch (.gitmodules branch, else the remote HEAD) that is older than
# the cooldown. Replaces `git submodule update --remote`, which takes the tip.
# The new pointers are left uncommitted for review.
update_submodules() { # <repo>
  local repo=$1 key path name url branch ref sm target
  git -C "$repo" submodule update --init
  while read -r key path; do
    name=${key#submodule.}
    name=${name%.path}
    url=$(git -C "$repo" config -f .gitmodules "submodule.$name.url")
    branch=$(git -C "$repo" config -f .gitmodules "submodule.$name.branch" || true)
    sm="$repo/$path"
    git -C "$sm" fetch -q origin
    if [[ -n $branch ]]; then
      ref="origin/$branch"
    else
      git -C "$sm" rev-parse -q --verify origin/HEAD >/dev/null ||
        git -C "$sm" remote set-head origin --auto >/dev/null
      ref=origin/HEAD
    fi
    if [[ $url =~ $COOLDOWN_EXEMPT_RE ]]; then
      target=$(git -C "$sm" rev-parse "$ref")
    else
      target=$(git -C "$sm" rev-list -1 --before="$COOLDOWN_DAYS days ago" "$ref")
    fi
    if [[ -n $target ]]; then
      git -C "$sm" checkout -q --detach "$target"
    fi
    update_submodules "$sm"
  done < <(git -C "$repo" config -f .gitmodules --get-regexp '^submodule\..*\.path$' 2>/dev/null || true)
}

# ---------------------------------------------------------------------------
# Installers shared by install.sh and update.sh. Each takes the revision to
# build, chosen with the cooldown helpers.
# ---------------------------------------------------------------------------

# taskopen (Nim) from source at <tag>.
install_taskopen() { # <tag>
  local tag=$1
  pixi global install nim pandoc # pandoc builds the man pages
  command_exists xdg-open || sudo apt install xdg-utils
  pushd "$TMP"
  rm -rf taskopen
  git clone -q --branch "$tag" --depth 1 https://github.com/jschlatow/taskopen.git
  cd taskopen
  if [ -z "${XDG_DATA_HOME:-}" ]; then
    export XDG_DATA_HOME="${HOME}/.local/share"
  fi
  mkdir -p "${XDG_DATA_HOME}"
  if [ -z "${XDG_CONFIG_HOME:-}" ]; then
    export XDG_CONFIG_HOME="${HOME}/.config"
  fi
  mkdir -p "${XDG_CONFIG_HOME}"
  make OPEN='xdg-open-cli' PREFIX="$XDG_DATA_HOME/taskopen/scripts:/usr/local" all manpages
  sudo make install
  popd
  stamp_set taskopen "$tag"
}

# fzf-bibtex commands (Go), used by vim-zettel and Vimwiki. The repository has
# no release tags, so pin to the newest commit past the cooldown. go install
# keeps dependencies at the module's go.mod versions.
FZF_BIBTEX=github.com/msprev/fzf-bibtex
FZF_BIBTEX_CMDS=(bibtex-ls bibtex-markdown bibtex-cite)
install_fzf_bibtex() {
  local sha cmd have
  sha=$(cooldown_commit "https://$FZF_BIBTEX.git")
  for cmd in "${FZF_BIBTEX_CMDS[@]}"; do
    # Pseudo-version ends in the 12-character commit hash.
    have=$(go version -m "$HOME/go/bin/$cmd" 2>/dev/null |
      awk '$1 == "mod" {print $3}' || true)
    if [[ -n $have && $sha == "${have##*-}"* ]]; then
      info "$cmd is current (${have})"
    else
      go install "$FZF_BIBTEX/cmd/$cmd@$sha"
    fi
  done
}

# tinty (Rust) at the newest release past the cooldown. --locked builds with
# the release's Cargo.lock instead of resolving brand-new dependency versions.
install_tinty() {
  local tag version have
  tag=$(cooldown_tag https://github.com/tinted-theming/tinty.git)
  [[ -n $tag ]] || die 1 "No tinty release older than $COOLDOWN_DAYS days"
  version=${tag#v}
  have=$(cargo install --list | awk '$1 == "tinty" {sub(/^v/, "", $2); sub(/:$/, "", $2); print $2}')
  if [[ $have == "$version" ]]; then
    info "tinty is current ($version)"
  else
    cargo install "tinty@$version" --locked
  fi
}
