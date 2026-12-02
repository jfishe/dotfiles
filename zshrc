unsetopt BEEP

# If you come from bash you might have to change your $PATH.
# export PATH=$HOME/bin:/usr/local/bin:$PATH
# set PATH so it includes user's private bin directories
for new_path in "$HOME/.local/bin" "$HOME/bin" "$USERPROFILE/bin" "$HOME/.pixi/bin"
do
  if [[ ":$PATH:" != *":$new_path:"* ]]; then
    if [[ -d "$new_path" ]] ; then
      PATH="$new_path:$PATH"
    fi
  fi
done
for new_path in "$HOME/go/bin" "$HOME/.cargo/bin"
do
  if [[ ":$PATH:" != *":$new_path:"* ]]; then
    if [[ -d "$new_path" ]] ; then
      PATH="$PATH:$new_path"
    fi
  fi
done

# Path to your oh-my-zsh installation.
export ZSH="$HOME/.oh-my-zsh"

  # export SOLARIZED_THEME="light"

# Set name of the theme to load --- if set to "random", it will
# load a random theme each time oh-my-zsh is loaded, in which case,
# to know which specific one was loaded, run: echo $RANDOM_THEME
# See https://github.com/robbyrussell/oh-my-zsh/wiki/Themes
# ZSH_THEME="robbyrussell"
# ZSH_THEME="solarized-powerline"
# ZSH_THEME="sunrise"
# ZSH_THEME="myagnoster"

# Set list of themes to pick from when loading at random
# Setting this variable when ZSH_THEME=random will cause zsh to load
# a theme from this variable instead of looking in ~/.oh-my-zsh/themes/
# If set to an empty array, this variable will have no effect.
# ZSH_THEME_RANDOM_CANDIDATES=( "robbyrussell" "agnoster" )

# Uncomment the following line to use case-sensitive completion.
# CASE_SENSITIVE="true"

# Uncomment the following line to use hyphen-insensitive completion.
# Case-sensitive completion must be off. _ and - will be interchangeable.
# HYPHEN_INSENSITIVE="true"

# Uncomment the following line to disable bi-weekly auto-update checks.
# DISABLE_AUTO_UPDATE="true"

# Uncomment the following line to change how often to auto-update (in days).
# export UPDATE_ZSH_DAYS=13

# Uncomment the following line to disable colors in ls.
# DISABLE_LS_COLORS="true"

# Uncomment the following line to disable auto-setting terminal title.
# DISABLE_AUTO_TITLE="true"

# Uncomment the following line to enable command auto-correction.
# ENABLE_CORRECTION="true"

# Uncomment the following line to display red dots whilst waiting for completion.
# COMPLETION_WAITING_DOTS="true"

# Uncomment the following line if you want to disable marking untracked files
# under VCS as dirty. This makes repository status check for large repositories
# much, much faster.
# DISABLE_UNTRACKED_FILES_DIRTY="true"

# Uncomment the following line if you want to change the command execution time
# stamp shown in the history command output.
# You can set one of the optional three formats:
# "mm/dd/yyyy"|"dd.mm.yyyy"|"yyyy-mm-dd"
# or set a custom format using the strftime function format specifications,
# see 'man strftime' for details.
# HIST_STAMPS="mm/dd/yyyy"

# Would you like to use another custom folder than $ZSH/custom?
# ZSH_CUSTOM=/path/to/new-custom-folder

# eza plugin configuration
zstyle ':omz:plugins:eza' 'dirs-first' yes
zstyle ':omz:plugins:eza' 'git-status' yes
zstyle ':omz:plugins:eza' 'header' yes
zstyle ':omz:plugins:eza' 'icons' yes
zstyle ':omz:plugins:eza' 'time-style' iso
# https://github.com/eza-community/eza/issues/1879
# zstyle ':omz:plugins:eza' 'hyperlink' yes

# Which plugins would you like to load?
# Standard plugins can be found in ~/.oh-my-zsh/plugins/*
# Custom plugins may be added to ~/.oh-my-zsh/custom/plugins/
# Example format: plugins=(rails git textmate ruby lighthouse)
# Add wisely, as too many plugins slow down shell startup.
plugins=(
  colored-man-pages
  direnv
  eza
  git
  gitignore
  starship
  taskwarrior
  uv
  vi-mode
  vim-interaction
  zsh-syntax-highlighting
)

# tinted-dircolors: LS_COLORS from ~/.dircolors (copied there by the tinty hook)
_tinty_dircolors() {
  local f=~/.dircolors
  [[ -r $f ]] || return
  eval "$(dircolors -b "$f")"
  zstyle ':completion:*' list-colors "${(s.:.)LS_COLORS}"
}
_tinty_dircolors
tinty() {
  command tinty "$@"
  local r=$?
  [[ $1 == (apply|cycle|init) ]] && _tinty_dircolors
  return $r
}
# Vim/Neovim :terminal answers tinted-shell's OSC 10/11, which echoes as garbage.
# Source the applied tinted-shell script instead of `tinty init`, which re-renders
# extras schemes and re-runs every hook (~0.45 s). `tinty apply` rebuilds it.
[[ -n $VIM_TERMINAL || -n $NVIM ]] || {
  f=~/.local/share/tinted-theming/tinty/tinted-shell-scripts-file.sh
  [[ -r $f ]] && source $f
  unset f
}

source $ZSH/oh-my-zsh.sh

# so starts standout mode and se ends it.
# less uses standout for its status/prompt line at the bottom of the screen
# (e.g. Manual page ls(1) line 1 (press h for help...)).
# It also uses standout for search-match highlighting, unless that has been set
# elsewhere.
# $'...' is zsh's ANSI-C quoting, so \e becomes a real ESC character.
# \e[7m is SGR 7, which turns on reverse video (foreground and background
# colours swap).
# \e[27m is SGR 27, which turns off reverse video only. Any other attributes
# stay as they are.
less_termcap[so]=$'\e[7m'
less_termcap[se]=$'\e[27m'

# https://github.com/esc/conda-zsh-completion/blob/cf2046a58d3d0b8eeb18a2ef55cd0a4bac13d968/_conda#L34
# To activate the completion cache for packages, add the following to your
zstyle ':completion::complete:*' use-cache 1
# To display subcommand completion in groups, please add the following to your
zstyle ":conda_zsh_completion:*" use-groups true

fpath+=~/.zfunc; autoload -Uz compinit; compinit

# User configuration

# vi-mode configuration
VI_MODE_SET_CURSOR=true
autoload -U select-quoted
zle -N select-quoted
for m in visual viopp; do
    for c in {a,i}{\',\",\`}; do
        bindkey -M $m $c select-quoted
    done
done

# export MANPATH="/usr/local/man:$MANPATH"

# You may need to manually set your language environment
# export LANG=en_US.UTF-8

# Preferred editor for local and remote sessions
# if [[ -n $SSH_CONNECTION ]]; then
#   export EDITOR='vim'
# else
#   export EDITOR='mvim'
# fi

# Compilation flags
# export ARCHFLAGS="-arch x86_64"

# ssh
# export SSH_KEY_PATH="~/.ssh/rsa_id"

# Set personal aliases, overriding those provided by oh-my-zsh libs,
# plugins, and themes. Aliases can be placed here, though oh-my-zsh
# users are encouraged to define aliases within the ZSH_CUSTOM folder.
# For a full list of active aliases, run `alias`.
#
# Example aliases
# alias zshconfig="mate ~/.zshrc"
# alias ohmyzsh="mate ~/.oh-my-zsh"
