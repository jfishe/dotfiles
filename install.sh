#!/usr/bin/env bash
#
# Usage: ./install.sh                  # progress headers only
#        DEBUG=1 ./install.sh          # also trace every command (xtrace)
#        COOLDOWN_DAYS=0 ./install.sh  # newest releases, no 7-day cooldown
#
# Run ./update.sh afterwards to keep everything current.

STEPS=14
lib="$(dirname "${BASH_SOURCE[0]}")/install-lib.sh"
if [[ ! -f "$lib" ]]; then
  # Run outside the repository (e.g. downloaded alone): fetch it first.
  [[ -d "$HOME/.dotfiles/" ]] || git clone https://github.com/jfishe/dotfiles.git \
    "$HOME/.dotfiles"
  lib="$HOME/.dotfiles/install-lib.sh"
fi
# shellcheck source=install-lib.sh
source "$lib"
unset lib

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
command_exists uv || curl -LsSf https://astral.sh/uv/install.sh | sh
command_exists pixi || curl -fsSL https://pixi.sh/install.sh | bash
# Cooldown for every pixi global environment (stored in its manifest).
pixi_cooldown

step "Installing taskopen"
hash taskopen || install_taskopen "$(cooldown_tag https://github.com/jschlatow/taskopen.git)"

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
# https://github.com/sharkdp/fd
# https://github.com/dandavison/delta
# https://github.com/BurntSushi/ripgrep
# https://ctags.io/
hash batcat || sudo apt install bat
hash fdfind || sudo apt install fd-find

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
popd
# Newest commits past the cooldown, not the tips (--remote).
update_submodules "$HOME/.dotfiles"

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
# prek global config: renamed in ~/.dotfiles so prek's workspace discovery
# doesn't parse it as a project config; excluded from rcm in rcrc.
mkdir -p "$HOME/.config/prek"
ln -sfn "$HOME/.dotfiles/config/prek/global.toml" "$HOME/.config/prek/prek.toml"
# rcrc excludes *.md, and rcm cannot include a single path. rcup links
# claude/rules as a directory.
mkdir -p "$HOME/.claude"
ln -sfn "$HOME/.dotfiles/claude/CLAUDE.md" "$HOME/.claude/CLAUDE.md"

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
tools=(
    "codespell"
    "cookiecutter --with jupyter-book"
    "doq" # Used by vim-pydocstring.
    "dvc"
    "ghp-import" # Used by Vimwiki prek local hooks.
    "gitlint-core --with gitlint"
    "jupyter-book"
    "mdformat mdformat-myst --with=mdformat-pyproject --with=mdformat-ruff --with=mdformat-shfmt --with=mdformat-simple-breaks --with=mdformat-wikilink"
    "panvimwiki"
    "prek"
    "ruff"
    "rumdl"
    "tox --with tox-uv"
    "vimwiki-cli"
)

for tool in "${tools[@]}"; do
    read -r -a args <<< "$tool"
    uv tool install "${args[@]}"
done
uv tool install ghp-import
uv tool install prek
uv tool install ruff
uv tool install tox --with tox-uv # use uv to install
uv tool install vimwiki-cli
uv tool install codespell
uv tool install doq
uv tool install cookiecutter --with jupyter-book

step "Installing pixi global packages"
# pixi global installation
# To work behind a proxy/firewall:
#   pixi global install --tls-root-certs=native
pixi_packages=(
  "direnv"
  "eza"
  "fzf"
  "git-delta"
  "go-shfmt"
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

# Used by vim-zettel and Vimwiki.
install_fzf_bibtex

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
# The Rust toolchain comes from rustup, not apt's cargo.
if ! command_exists rustup; then
  curl --proto '=https' --tlsv1.2 -sSf https://sh.rustup.rs |
    sh -s -- -y --no-modify-path
fi
command_exists tinty || install_tinty
tinty sync

printf '%s==> Done.%s\n' "$c_bold" "$c_reset"
