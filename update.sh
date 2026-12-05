#!/usr/bin/env bash
#
# Update everything install.sh installed. Releases younger than COOLDOWN_DAYS
# (default 7) are held back; your own repositories are not.
#
# Usage: ./update.sh                  # progress headers only
#        DEBUG=1 ./update.sh          # also trace every command (xtrace)
#        COOLDOWN_DAYS=0 ./update.sh  # take the newest releases (urgent fix)
#
# Narrower overrides:
#   uv tool upgrade ruff --exclude-newer-package ruff=2026-12-04
#   pixi global exclude-newer exempt <package>

STEPS=10
# shellcheck source=install-lib.sh
source "$(dirname "${BASH_SOURCE[0]}")/install-lib.sh"

info "Cooldown: $COOLDOWN_DAYS days"

step "Upgrading apt packages"
# Ubuntu stages and vets updates already: no cooldown.
sudo apt update
sudo apt full-upgrade -y
sudo apt autoremove -y

step "Updating uv, pixi and rustup"
uv self update || warn "uv self update failed: uv was not installed by its installer?"
pixi self-update || warn "pixi self-update failed"
if command_exists rustup; then
  rustup update
fi

step "Updating ~/.dotfiles and submodules"
git -C "$HOME/.dotfiles" pull
update_submodules "$HOME/.dotfiles"
# Pin vim-plug plugins and plug.vim (update_submodules covered vim's submodules).
COOLDOWN_DAYS="$COOLDOWN_DAYS" "$HOME/.dotfiles/config/vim/update.sh" plug
rc rcup -v # link files added upstream

step "Updating oh-my-zsh"
zsh_dir="${ZSH:-$HOME/.oh-my-zsh}"
git -C "$zsh_dir" fetch -q origin
target=$(git -C "$zsh_dir" rev-list -1 --before="$COOLDOWN_DAYS days ago" origin/master)
if [[ -n $target ]]; then
  # Fast-forward only: stay on master, as `omz update` does.
  git -C "$zsh_dir" merge -q --ff-only "$target" ||
    warn "oh-my-zsh: cannot fast-forward to $target (local commits?)"
fi
unset zsh_dir target

step "Upgrading uv tools and the Vim Python environment"
uv tool upgrade --all
if [[ -d "$HOME/.vim/.venv" ]]; then
  (cd "$HOME/.vim" && uv sync --upgrade)
fi

step "Updating pixi global environments"
pixi_cooldown
status=0
pixi global update || status=$?
# A one-off COOLDOWN_DAYS must not stick in the manifest.
[[ $COOLDOWN_DAYS == 7 ]] || pixi_cooldown 7
((status == 0)) || die "$status" "pixi global update failed"
unset status

step "Updating Go tools"
install_fzf_bibtex

step "Updating taskopen (Nim)"
tag=$(cooldown_tag https://github.com/jschlatow/taskopen.git)
if [[ -z $tag ]]; then
  warn "No taskopen release older than $COOLDOWN_DAYS days"
elif [[ $(stamp_get taskopen) == "$tag" ]]; then
  info "taskopen is current ($tag)"
else
  install_taskopen "$tag"
fi
unset tag

step "Updating tinty (cargo)"
install_tinty
tinty sync

step "Recording update time"
mkdir -p "$STATE_DIR"
touch "$STATE_DIR/last-update"

printf '%s==> Done.%s\n' "$c_bold" "$c_reset"
