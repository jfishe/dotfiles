# ~/.profile: executed by the command interpreter for login shells.
# This file is not read by bash(1), if ~/.bash_profile or ~/.bash_login
# exists.
# see /usr/share/doc/bash/examples/startup-files for examples.
# the files are located in the bash-doc package.

# the default umask is set in /etc/profile; for setting the umask
# for ssh logins, install and configure the libpam-umask package.
umask 022

# if running bash
if [ -n "$BASH_VERSION" ]; then
  # include .bashrc if it exists
  if [ -f "$HOME/.bashrc" ]; then
    # shellcheck source=/dev/null
    . "$HOME/.bashrc"
  fi
fi

# set PATH so it includes user's private bin directories
for new_path in "$HOME/.local/bin" "$HOME/bin" "${USERPROFILE:+$USERPROFILE/bin}" "$HOME/.pixi/bin"; do
  case ":$PATH:" in
  *":$new_path:"*) : ;; # already in PATH
  *)
    if [ -d "$new_path" ]; then
      PATH="$new_path:$PATH"
    fi
    ;;
  esac
done
for new_path in "$HOME/go/bin" "$HOME/.cargo/bin"; do
  case ":$PATH:" in
  *":$new_path:"*) : ;;
  *)
    if [ -d "$new_path" ]; then
      PATH="$PATH:$new_path"
    fi
    ;;
  esac
done

# Node.js and Astral-uv behind GlobalProtect proxy
# export SSL_CERT_DIR=/etc/ssl/certs
# export NODE_USE_SYSTEM_CA=1

export LESS="$LESS --ignore-case"
export EDITOR=vim
# export VIMWIKI_EDITOR=gvim
# export VIMWIKI_COUNT=2

# Enable ssh authentication using Windows OpenSSH ssh-agent.
# Requires enabling Windows OpenSSH in KeeAgent.
if [ ! -S /tmp/ssh-agent-pipe ]; then
  (socat UNIX-LISTEN:/tmp/ssh-agent-pipe,fork,group="$USER",umask=007 \
    EXEC:"npiperelay.exe -ep -s //./pipe/openssh-ssh-agent",nofork &)
fi
export SSH_AUTH_SOCK=/tmp/ssh-agent-pipe

# True if $1 is an executable in $PATH
# Works in both {ba,z}sh
is_bin_in_path() {
  if [ -n "$ZSH_VERSION" ]; then
    builtin whence -p "$1" >/dev/null 2>&1
  else # bash:
    builtin type -P "$1" >/dev/null 2>&1
  fi
}

__wt_osc9_9() {
  _win_path="$(wslpath -m "$(pwd)")"
  printf "\033]9;9;%s\033\\" "$_win_path"
}
# Windows Terminal shell integration (FTCS marks), see
# https://learn.microsoft.com/en-us/windows/terminal/tutorials/shell-integration
if [ -n "$BASH_VERSION" ] && [ -n "$WT_SESSION" ]; then
  __wt_prompt_command() {
    __wt_status=$?
    # Skip D before the first prompt (no command has run yet)
    if [ -n "$__wt_started" ]; then
      # shellcheck disable=SC1003
      printf '\033]133;D;%s\033\\' "$__wt_status"
    fi
    __wt_started=1
    __wt_osc9_9
  }
  PROMPT_COMMAND="__wt_prompt_command"
  PS1='\[\033]133;A\033\\\]'"$PS1"'\[\033]133;B\033\\\]'
  # shellcheck disable=SC1003
  PS0='\033]133;C\033\\'
fi
