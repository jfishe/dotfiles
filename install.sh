#!/usr/bin/env bash

# Color xtrace
oldPS4="$PS4"
PS4=$'+\e[33m ${BASH_SOURCE[0]}:${LINENO} \e[0m+ '

TMP="$(mktemp -d)"

# Print commands and their arguments as they are executed.
set -o xtrace
# Exit immediately if a command exits with a non-zero status.
set -o errexit
# The return value of a pipeline is the status of the last command to exit with
# a non-zero status, or zero if no command exited with a non-zero status
set -o pipefail

# keep track of the last executed command
last_command='' current_command=''
trap 'last_command=$current_command; current_command=$BASH_COMMAND' DEBUG
# echo an error message before exiting
trap \
  '{ echo "\"${last_command}\" command failed with exit code $?." ;
  /usr/bin/rm -rf "${TMP}" ;
  # Reset environment
  set +x +e +o pipefail ;
  PS4="$oldPS4"
  unset oldPS4 TMP
  }' \
  SIGINT SIGTERM ERR EXIT

# Confirm that WSLENV is set correctly.
declare expected_wslenv='WT_SESSION:USERPROFILE/p:APPDATA/p:LOCALAPPDATA/p:WT_PROFILE_ID'
if [[ "$WSLENV"  != "$expected_wslenv" ]]; then
  errmsg="WSLENV not set correctly: Set WSLENV = $expected_wslenv in Windows environment variables."
  echo -e "\033[0;31m$errmsg" 1>&2
  exit 126
fi

# Configuration support for the following WSL Distros and SSH ports.
# Exit for unknown distro.
declare -A wsl_distro_port=( ['Ubuntu']=2200 ['WLinux']=2201 ['Ubuntu-24.04']=2202 )

if [[ ! ${wsl_distro_port[$WSL_DISTRO_NAME]+_} ]] ; then
  errmsg="$WSL_DISTRO_NAME does not have a port assigned.\n Edit install.sh"
  echo -e "\033[0;31m$errmsg" 1>&2
  exit 126
fi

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

function install_taskopen () {
  hash pixi || return 1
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

# Used to access Windows OpenSSH's ssh-agent.
hash socat || sudo apt install socat

# Check instllation of npiperelay to use Windows OpenSSH's ssh-agent.
if ! hash npiperelay.exe; then
  errmsg='Install npiperelay.exe in Windows. E.g., winget install jstarks.npiperelay.\nThen Re-run install.sh'
  echo -e "\033[0;31m$errmsg" 1>&2
fi

# Avoid broken symlinks for removed files when running git pull on ~/.dotfiles.
[[ -e "$HOME/.rcrc" ]] && rcdn # Remove dotfiles managed by rcm

# Install zsh and oh-my-zsh
hash zsh || sudo apt install zsh
# ~/.oh-my-zsh should not exist. Run rcdn if needed.
if [[ ! -d "$ZSH" ]]; then
  sh -c "$(curl -fsSL https://raw.githubusercontent.com/ohmyzsh/ohmyzsh/master/tools/install.sh)" --unattended
fi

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
hostrcrc="host-$(hostname)"
if [[ ! -d "$HOME/.dotfiles/$hostrcrc" ]]; then
  rcdn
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
      for i in ${mydocs[@]}; do
        rm "$i"
        ln -s "userprofile/${relpath}/${i}" "$i"
      done
  fi

  echo '*' > .gitignore
  popd
fi

env RCRC="$HOME/.dotfiles/rcrc" rcup -v # to copy/link dotfiles as specified in rcrc
env RCRC="$HOME/.dotfiles/rcrc" rcup -v # to link dotfiles symlinked to dotfiles

# Git for Windows may be installed globally or locally.
# Set credential.helper accordingly.
cred_helper="$(git config --global credential.helper)"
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

# Astral uv installation
hash uv || curl -LsSf https://astral.sh/uv/install.sh | sh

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

# pixi global installation
if command_exists pixi; then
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
  hash shfmt || go install mvdan.cc/sh/v3/cmd/shfmt@latest

  # Used by vim-zettel and Vimwiki.
  hash bibtex-ls || go install github.com/msprev/fzf-bibtex/cmd/bibtex-ls@latest
  hash bibtex-markdown || go install github.com/msprev/fzf-bibtex/cmd/bibtex-markdown@latest
  hash bibtex-cite || go install github.com/msprev/fzf-bibtex/cmd/bibtex-cite@latest
else
  curl -fsSL https://pixi.sh/install.sh | bash
  # shellcheck source=/dev/null
  source "$HOME/.profile"
  errmsg='Pixi not found; installing. Re-run install.sh for globals.'
  echo -e "\033[0;31m$errmsg" 1>&2
fi

# Astral/uv
pushd "$HOME/.vim"
if [[ ! -d .venv ]]; then
  uv venv --system-site-packages --python-preference=system
  uv sync --upgrade
fi
popd

# Tinted Theming https://github.com/tinted-theming/tinty
if command_exists cargo; then
  sudo apt install cargo
  cargo install tinty
  errmsg='Rust and cargo not installed. Re-run install.sh for globals.'
  echo -e "\033[0;31m$errmsg" 1>&2
  exit 1
fi
tinty sync
