#!/usr/bin/env bash
#
# Usage: ./install.sh          # progress headers only
#        DEBUG=1 ./install.sh  # also trace every command (xtrace)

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
STEPS=14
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
    "$c_red" "${BASH_SOURCE[0]}" "$2" "'$3'" "$1" "$c_reset" >&2
}
cleanup() { /usr/bin/rm -rf "${TMP}"; }
trap 'on_error $? $LINENO "$BASH_COMMAND"' ERR
trap cleanup EXIT
trap 'exit 130' INT TERM

# Run rcm commands with the repository rcrc. Without it (e.g. on a clean
# install where ~/.rcrc is not linked yet) rcm ignores EXCLUDES/SYMLINK_DIRS,
# descends into the vim/ submodules and chokes on file names containing regex
# characters ("grep: Unmatched [", "sed: ... Invalid range end").
rc() { env RCRC="$HOME/.dotfiles/rcrc" "$@"; }

# uv, pixi, go and cargo install into these directories. Add them to PATH now:
# ~/.profile and ~/.zshrc only add the ones that existed when the shell
# started, so on a clean install tools would not be found right after install.
export PATH="$HOME/.local/bin:$HOME/.pixi/bin:$PATH:$HOME/go/bin:$HOME/.cargo/bin"
# profile and zshrc already set PATH: stop the uv and pixi installers from
# appending to the shell rc files, which are symlinks into ~/.dotfiles.
export UV_NO_MODIFY_PATH=1 PIXI_NO_PATH_UPDATE=1

step "Checking WSL environment"

# Confirm that WSLENV is set correctly.
declare expected_wslenv='WT_SESSION:WT_PROFILE_ID:USERPROFILE/p:APPDATA/p:LOCALAPPDATA/p'
if [[ "$WSLENV" != "$expected_wslenv" ]]; then
  die 126 "WSLENV not set correctly: Set WSLENV = $expected_wslenv in Windows environment variables."
fi

# Configuration support for the following WSL Distros and SSH ports.
# Exit for unknown distro.
declare -A wsl_distro_port=( ['Ubuntu']=2200 ['WLinux']=2201 ['Ubuntu-24.04']=2202 )

if [[ ! ${wsl_distro_port[$WSL_DISTRO_NAME]+_} ]] ; then
  die 126 "$WSL_DISTRO_NAME does not have a port assigned.\n    Edit install.sh"
fi

step "Installing apt packages"
sudo apt update         # Update package database

function command_exists() {
    # 'command -v' returns 0 if found, non-zero otherwise
    command -v "$1" >/dev/null 2>&1
}

hash git || sudo apt install git
hash git-lfs || sudo apt install git-lfs
hash make || sudo apt install build-essential

# Msysgit /etc/gitattributes sets astextplain as an executable.
# .dotfiles/.gitconfig includes [diff "astextplain"]
# run-mailcap --action=cat <file>
# https://github.com/msysgit/msysgit/blob/master/bin/astextplain
hash docx2txt || sudo apt install docx2txt
hash antiword || sudo apt install antiword
hash pdftotext || sudo apt install poppler-utils

# rc (dotfiles) management
hash rcup || sudo apt install rcm

# Used by Vim
hash ctags || sudo apt install universal-ctags # Used by Gutentags in Vim
# hash rg || sudo apt install ripgrep
# hash pandoc || sudo apt install pandoc
hash gvim || sudo apt install vim-gtk3 # GUI Vim with python3
# hash node || sudo apt install nodejs # Used by Coc.nvim
# hash npm || sudo apt install npm # Used by Coc.nvim

# Used by Vimwiki
# https://github.com/tools-life/taskwiki
# PEP 668 /usr/share/doc/python3.11/README.venv EXTERNALLY-MANAGED
# python3-full avoids conflict with miniforge3 vim-python environment.
hash task || sudo apt install taskwarrior python3-tasklib python3-six tasksh python3-full python3-packaging

step "Installing uv and pixi"
# Astral uv installation
command_exists uv || curl -LsSf https://astral.sh/uv/install.sh | sh
command_exists pixi || curl -fsSL https://pixi.sh/install.sh | bash

function install_taskopen () {
  pushd "$TMP"
  git clone https://github.com/jschlatow/taskopen.git
  pixi global install nim pandoc
  sudo apt install xdg-utils
  cd taskopen
  if [ -z "${XDG_DATA_HOME}" ]; then
    export XDG_DATA_HOME="${HOME}/.local/share"
  fi
  mkdir -p "${XDG_DATA_HOME}"
  if [ -z "${XDG_CONFIG_HOME}" ]; then
    export XDG_CONFIG_HOME="${HOME}/.config"
  fi
  mkdir -p "${XDG_CONFIG_HOME}"
  make OPEN='xdg-open-cli' PREFIX="$XDG_DATA_HOME/taskopen/scripts:/usr/local" all manpages
  sudo make install
  popd
}

step "Installing taskopen"
hash taskopen || install_taskopen

# https://wslutiliti.es/wslu/install.html
# hash wslview || sudo apt install wslu

# Try Ubuntu first and then Debian
# https://wiki.debian.org/Latex
# https://tug.org/texlive/debian.html
# Required by Jupyter-Book
# https://jupyterbook.org/en/stable/advanced/pdf.html#installation-and-setup
# Bibtool required by fzf-bibtex
hash tex || sudo apt install texlive-latex-extra \
  texlive-fonts-extra \
  texlive-xetex \
  latexmk \
  bibtool

[[ -f /usr/share/dict/american-english-huge ]] || sudo apt install wamerican-huge

# Used by fzf-vim
# https://github.com/junegunn/fzf
# https://github.com/sharkdp/bat
# https://github.com/dandavison/delta
# https://github.com/BurntSushi/ripgrep
# https://ctags.io/
hash fdfind || sudo apt install fd-find
hash batcat || sudo apt install bat

step "Checking ssh-agent relay"
# Used to access Windows OpenSSH's ssh-agent.
hash socat || sudo apt install socat

# Check instllation of npiperelay to use Windows OpenSSH's ssh-agent.
if ! hash npiperelay.exe 2>/dev/null; then
  warn 'Install npiperelay.exe in Windows. E.g., winget install jstarks.npiperelay.\n    Then re-run install.sh'
fi

# Avoid broken symlinks for removed files when running git pull on ~/.dotfiles.
if [[ -e "$HOME/.rcrc" ]]; then
  info "Removing rcm-managed dotfile links (rcdn)"
  rc rcdn
fi

step "Installing zsh and oh-my-zsh"
hash zsh || sudo apt install zsh
# ~/.oh-my-zsh should not exist. Run rcdn if needed.
if [[ ! -d "${ZSH:-$HOME/.oh-my-zsh}" ]]; then
  sh -c "$(curl -fsSL https://raw.githubusercontent.com/ohmyzsh/ohmyzsh/master/tools/install.sh)" --unattended
fi

step "Updating ~/.dotfiles and submodules"
# Setup .dotfiles and run rcup to link configuration files.
[[ -d "$HOME/.dotfiles/" ]] || git clone https://github.com/jfishe/dotfiles.git \
  "$HOME/.dotfiles"

pushd "$HOME/.dotfiles"

# env RCRC="$HOME/.dotfiles/rcrc" rcup -v # to copy/link dotfiles as specified in rcrc

git pull
git submodule update --init --recursive --remote
popd

# Setup symlink to $USERPROFILE for a new hostname.
# Most symlinks point to $USERPROFILE but some point to userprofile/Documents,
# which may break when Documents is not located on the Windows C:\ drive. Rcm
# ignores broken symlinks.
step "Configuring host directory"
hostrcrc="host-$(hostname)"
if [[ ! -d "$HOME/.dotfiles/$hostrcrc" ]]; then
  info "Creating $hostrcrc from host-DEFAULT"
  pushd "$HOME/.dotfiles"
  cp -r host-DEFAULT "$hostrcrc"
  # cp bashrc zshrc "$hostrcrc"
  cd "$hostrcrc"
  rm userprofile
  ln -s "$USERPROFILE" userprofile

  if command_exists powershell.exe; then
    winpath=$(
      powershell.exe -NoProfile -NonInteractive -Command \
        '[Environment]::GetFolderPath([Environment+SpecialFolder]::MyDocuments)' |
        tr -d '\r'
      )

      relpath=$(realpath --relative-to=userprofile "$(wslpath -u "$winpath")")
      mydocs=(
        "vimwiki"
        "vimwiki_home"
        "vimwiki_html"
        "zk"
      )
      for i in "${mydocs[@]}"; do
        rm "$i"
        ln -s "userprofile/${relpath}/${i}" "$i"
      done
  fi

  echo '*' > .gitignore
  popd
else
  info "$hostrcrc exists"
fi

step "Linking dotfiles (rcup)"
rc rcup -v # to copy/link dotfiles as specified in rcrc
rc rcup -v # to link dotfiles symlinked to dotfiles

step "Configuring git credential helper"
# Git for Windows may be installed globally or locally.
# Set credential.helper accordingly.
cred_helper="$(git config --global credential.helper || true)"
if [[ ! -f "$cred_helper" ]]; then
  cred_helper="$LOCALAPPDATA/Programs/Git/ucrt64/bin/git-credential-manager.exe"
  if [[ -f "$cred_helper" ]]; then
    git config --global credential.helper "$cred_helper"
  fi
fi

# Start sshd automatically using scripts developed by Pengwin.
# pushd "$HOME/.dotfiles"

# function cp_mod_own () {
#   # $1: full path to destination, e.g. /etc/profile.d/start-ssh.sh
#   # ${1:1}: relative path to source, e.g., etc/profile.d/start-ssh.sh
#   # $2: permissions for $1
#   sudo cp "${1:1}" "$1"
#   sudo chmod "$2" "$1"
#   sudo chown root:root "$1"
# }

# profile_d_start_ssh='/etc/profile.d/start-ssh.sh'
# if [[ ! -f "${profile_d_start_ssh}" ]] ; then
#   cp_mod_own "${profile_d_start_ssh}" 644
# fi

# bin_start_ssh='/usr/bin/start-ssh'
# if [[ ! -f "${bin_start_ssh}" ]] ; then
#   cp_mod_own "${bin_start_ssh}" 700
# fi

# sudoer_start_ssh='/etc/sudoers.d/start-ssh'
# if [[ ! -f "${sudoer_start_ssh}" ]] ; then
#   visudo -c -q -f "${sudoer_start_ssh:1}" && cp_mod_own "${sudoer_start_ssh}" 0440
# fi

# hash sshd || sudo apt install openssh-server
# ssh_config_d="/etc/ssh/sshd_config.d/${USER}.conf"
# if [[ ! -f "${ssh_config_d}" ]] ; then
#   sed -e "s/AllowUsers fishe/AllowUsers ${USER}/g" \
#     -e "s/Port 2200/Port  ${wsl_distro_port[$WSL_DISTRO_NAME]}/g" \
#     etc/ssh/sshd_config.d/fishe.conf | sudo tee -a "${ssh_config_d}"
#   sudo chmod 644 "${ssh_config_d}"
#   sudo chown root:root "${ssh_config_d}"
#   sudo service ssh --full-restart
# fi
# popd

# Update font cache
# fc-cache -vf "$HOME/.local/share/fonts"

step "Installing uv tools"
# uv tool install 'ini2toml[full]'
# uv tool install 'pyscaffold[all]' --with pyscaffoldext-pre-commit-ruff
# uv tool install dvc
# uv tool install ghp-import
# uv tool install jupyter-book
# uv tool install mypy
uv tool install prek
# uv tool install rich-cli
uv tool install ruff
uv tool install tox --with tox-uv # use uv to install
uv tool install vimwiki-cli

step "Installing pixi global packages"
# pixi global installation
# To work behind a proxy/firewall:
#   pixi global install --tls-root-certs=native
pixi_packages=(
  "direnv"
  "eza"
  "fzf"
  "git-delta"
  "nodejs"
  "pandoc"
  "ripgrep"
  "starship"
  "universal-ctags"
)
pixi global install "${pixi_packages[@]}"
unset pixi_packages

# https://github.com/checkmake/checkmake requires a C compiler.
pixi global install go --with gcc_linux-64 --with gxx_linux-64 \
  --with sysroot_linux-64

# Used by ALE fixer for bash
command_exists shfmt || go install mvdan.cc/sh/v3/cmd/shfmt@latest

# Used by vim-zettel and Vimwiki.
command_exists bibtex-ls || go install github.com/msprev/fzf-bibtex/cmd/bibtex-ls@latest
command_exists bibtex-markdown || go install github.com/msprev/fzf-bibtex/cmd/bibtex-markdown@latest
command_exists bibtex-cite || go install github.com/msprev/fzf-bibtex/cmd/bibtex-cite@latest

step "Creating Vim Python environment"
# Astral/uv
pushd "$HOME/.vim"
if [[ ! -d .venv ]]; then
  uv venv --system-site-packages --python-preference=system
  uv sync --upgrade
fi
popd

# Tinted Theming https://github.com/tinted-theming/tinty
step "Installing and syncing tinty"
if ! command_exists tinty; then
  command_exists cargo || sudo apt install -y cargo
  cargo install tinty
fi
tinty sync

printf '%s==> Done.%s\n' "$c_bold" "$c_reset"
