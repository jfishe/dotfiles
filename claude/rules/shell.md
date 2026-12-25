---
paths:
  - "**/*.{sh,bash,zsh}"
  - "**/{bashrc,zshrc,zshenv,zprofile,profile,bash_aliases}"
  - "**/.{bashrc,zshrc,zshenv,zprofile,profile,bash_aliases}"
---

# Shell

- Format sh and bash with `shfmt -i 2 -ci -bn` and keep them `shellcheck`
  clean. Neither applies to zsh.
- Bash scripts start with `set -o errexit -o nounset -o pipefail`. Do not add it
  to files that are sourced. For messages, follow the `info`/`warn`/`die`
  helpers in `~/.dotfiles/config/vim/update.sh`.
- The machine is WSL2. Guard Windows-only paths and use `$USERPROFILE` rather
  than a hard-coded `/mnt/c/Users/...` or `/c/Users/...`.
