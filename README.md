# dotfiles

Complete the Windows setup first per instructions at [jfishe / vimfiles] and
[jfishe / dotfiles-chezmoi].

- Shared with Windows:
  - .userprofile -> `$USERPROFILE`
  - .jupyter -> userprofile/.jupyter
  - .task -> vimwiki/.task
  - .vimwiki -> userprofile/Documents/vimwiki
  - .vimwiki_home -> userprofile/Documents/vimwiki_home
  - .vimwiki_html -> userprofile/Documents/vimwiki_html
  - .zk -> userprofile/Documents/zk
  - .gitattributes_global -> userprofile/.gitattributes_global
  - .gitconfig
  - .gitmessage.txt -> userprofile/.gitmessage.txt
  - .gutctags -> userprofile/.gutctags
  - .taskrc -> vimwiki/.taskrc

## Installation

To install download and source the following or
perform the steps described below.

In Windows, set the user environment variable `WSLENV`,
for use by [install.sh].

```bash
WSLENV='WT_SESSION:WT_PROFILE_ID:USERPROFILE/p:APPDATA/p:LOCALAPPDATA/p'
```

See [Share environment variables between Windows and WSL]
for additional information.

Download and execute [install.sh].

```bash
./install.sh
```

[install.sh] sources `install-lib.sh`, which holds the helpers it shares with
[update.sh]. Downloaded alone, [install.sh] clones this repository first.
It installs with the same release cool down as [update.sh].

## Updating

[update.sh] updates everything [install.sh] installed, skipping releases
younger than 7 days: most malicious or broken releases are yanked within days.

```bash
./update.sh                  # progress headers only
DEBUG=1 ./update.sh          # also trace every command (xtrace)
COOLDOWN_DAYS=0 ./update.sh  # newest releases, e.g., for an urgent fix
```

| Source                         | Cool down                                                       |
| ------------------------------ | --------------------------------------------------------------- |
| apt                            | None: Ubuntu vets updates                                       |
| uv, pixi, rustup (self-update) | None                                                            |
| uv tools, `~/.vim` venv        | `exclude-newer` in `config/uv/uv.toml`                          |
| pixi global packages           | `exclude-newer = "7d"` in the global manifest                   |
| Go: fzf-bibtex                 | Newest commit at least 7 days old (no release tags)             |
| Nim: taskopen                  | Newest release tag at least 7 days old                          |
| cargo: tinty                   | Newest release tag at least 7 days old, built with `--locked`   |
| oh-my-zsh, git submodules      | Newest commit at least 7 days old; `jfishe/` repos take the tip |
| vim-plug plugins, `plug.vim`   | Same, pinned in `config/vim/vimfiles/plug-lock.vim`             |

- taskopen is rebuilt only when the chosen tag changes. The built tag is
  recorded in `~/.local/state/dotfiles/taskopen.rev`.

- New submodule commits are left uncommitted for review.

- `COOLDOWN_DAYS=0` does not stick: the pixi manifest goes back to 7 days.

- Narrower overrides for one package:

  ```bash
  uv tool upgrade ruff --exclude-newer-package ruff=2026-12-04
  pixi global exclude-newer exempt <package>
  ```

- Other `cargo install` crates (e.g. typst, uv-migrator) are not updated.

WSL has no reliable cron. Instead, `zlogin` prints
`dotfiles: run ~/.dotfiles/update.sh` at login when
`~/.local/state/dotfiles/last-update` is missing or older than 30 days.

The sections below explain the steps in [install.sh].

## Setup dotfiles

Link .bashrc, etc. to local directories. Run diff beforehand to see if WSL
has any new defaults.

[rc file (dotfile) management] provides rcm to manage dotfiles and installation
instructions for rcm. The man page is available at
[rcm --- dotfile management].

```bash
git clone https://github.com/jfishe/dotfiles.git ~/.dotfiles
pushd ~/.dotfiles
git submodule update --init --recursive # pinned commits
env RCRC=~/.dotfiles/rcrc lsrc # to list dotfiles that would be changed
env RCRC=~/.dotfiles/rcrc rcup # to copy/link dotfiles as specified in rcrc
```

`env RCRC=~/.dotfiles/rcrc` is not needed after `rcup` above because it will be
linked to `~/.rcrc`.

[install.sh] and [update.sh] then move each submodule forward to the newest
commit past the cool down (see [Updating](#updating)), instead of the tip
that `--remote` takes.

## SSL Error

- [github: server certificate verification failed]
  - `server certificate verification failed. CAfile: none CRLfile: none`
  - `SSL certificate problem: unable to get local issuer certificate`
- [How to fix ssl certificate problem unable to get local issuer certificate Git error]

```bash
openssl s_client -showcerts -servername github.com -connect github.com:443 \
  </dev/null 2>/dev/null |
  sed -n -e '/BEGIN\ CERTIFICATE/,/END\ CERTIFICATE/ p' >github-com.pem
# On Linux
cat github-com.pem | sudo tee -a /etc/ssl/certs/ca-certificates.crt
# On windows C:\Program Files\Git\mingw64\ssl\certs\ or some variant.
cat github-com.pem | tee -a /mingw64/ssl/certs/ca-bundle.crt
```

## User Bash Completion

Put bash completion files in `~/.bash_completion.d`, which is linked to
`~/.dotfiles`. `/usr/share/bash_completion/bash_completion` sources
`~/.bash_completion` which sources all files in the `.d` directory.

Refer to [Oh My Zsh Custom] for `zsh` completions.

## Setup gitconfig

To eliminate entering user and password with every push, create a
`~/.gitconfig` with path to `git-credential-wincred.exe`, for example:

```{.ini contenteditable="true" spellcheck="false" caption="~/.gitconfig"}
[include]
  path = ~/userprofile/.gitconfig
[credential]
  helper = /mnt/c/Program\\ Files/Git/mingw64/libexec/git-core/git-credential-wincred.exe
```

```bash
ln -s $USERPROFILE/ ~/userprofile
```

```text
~/.gitconfig
~/.gitattributes_global -> userprofile/.gitattributes_global
~/.gitmessage.txt -> userprofile/.gitmessage.txt
```

## Claude Code Configuration

- `claude/CLAUDE.md` loads in every session, so keep it short.

- `claude/rules/*.md` load only when Claude reads or edits a file matching the
  `paths:` in their front matter. List new rules in `claude/CLAUDE.md`.

- `claude/rules/python.md` is the [Python Developer Tooling Handbook] template
  plus front matter and local edits. Compare it with upstream, then merge by
  hand:

  ```bash
  curl -s https://pydevtools.com/configs/CLAUDE.md |
    diff -B <(sed '1,/^---$/d' claude/rules/python.md) -
  ```

- Windows gets copies of `CLAUDE.md` and `rules/` through
  [jfishe / dotfiles-chezmoi]. Edit them here, then copy from WSL:

  ```bash
  src="$USERPROFILE/.local/share/chezmoi/dot_claude"
  mkdir -p "$src/rules"
  cp claude/CLAUDE.md "$src/" && cp claude/rules/*.md "$src/rules/"
  ```

  Then run `chezmoi diff` and `chezmoi apply` in PowerShell.

## Linting

[prek] runs the hooks in `.pre-commit-config.yaml` on every commit.

```bash
prek install            # once per clone
prek run --all-files    # check everything
```

| Files                  | Tool                                                        |
| ---------------------- | ----------------------------------------------------------- |
| All files              | Builtin hooks: whitespace, EOF, YAML/TOML/JSON, keys, modes |
| Shell scripts          | shellcheck                                                  |
| Markdown               | rumdl (`.rumdl.toml`; `README.md` uses the `pandoc` flavor) |
| `claude-selection.mjs` | biome (`biome.json` follows `.editorconfig`)                |
| TOML                   | taplo (syntax only)                                         |
| tinty `config.toml`    | Local check: no single quotes in tinty hooks                |

The single-quote check exists because tinty runs each hook as
`zsh -c '{}'`, so a `'` in a hook breaks it silently.

Update the hooks, skipping releases younger than a week:

```bash
prek autoupdate --cooldown-days 7 --freeze
```

The cool down matches [Updating](#updating). Then set
`@biomejs/biome@<version>` in `additional_dependencies` to the new
`biome` rev by hand.

Excluded: the submodules, the generated `claude/themes/tinty.json`, the
Windows binaries in `local/bin`.

The tinty item `tinted-claude-code` is pinned with `revision =` in
`config/tinted-theming/tinty/config.toml`, because its hook runs the
upstream scripts with `node`. Before bumping the pin, check that
`scripts/*.js` only call `process.stdout.write`.

## Astral-uv, System Python 3 and Vim GTK-3

```bash
pushd $HOME/.vim
uv venv --system-site-packages --python-preference=system
uv sync
```

[Python Developer Tooling Handbook] recommends letting updates cool
for a week by setting `$XDG_CONFIG_HOME/uv/uv.toml`.
[update.sh] runs `uv sync --upgrade` here.

## Running GUI Vim with X11

To install `gvim` with clipboard support,
use `WLS2` with Wayland `WSLg` or
run an X11 server, e.g., X410, and
install `vim-gtk3`.
If the clipboard does not appear to be sharing,
copy from an X client and paste into a Windows application.
Then it should work both ways.

```{.bash contenteditable="true" spellcheck="false" caption="bash"}
sudo apt install vim-gtk3
```

### `X410` Configuration

- If not disabled, `WSLg` reserves `DISPLAY=:0.0`.

- If you've configured your DISPLAY environment variable with the TCP
  connection method for WSL2 or Hyper-V virtual machines, you may experience
  [this problem after waking up from Windows sleep mode].
  - Use `VSOCK` per [X410 Known Issues and Workarounds].

- [Using X410 with WSL2]
  may require adding your Windows user account to `Hyper-V Administrators`
  and may not support the nameserver address in `/etc/resolv.conf` or default
  IP route, without `VSOCK`. After updating `Hyper-V Administrators`, use the
  IP route:

  ```bash
  export DISPLAY=$(ip route | grep default | awk '{print $3; exit;}'):0.0
  ```

  In `X410`, under `VSOCK`, check `WSL2`.

  If `Hyper-V Administrators` is not desired, clear `VSOCK` and, under
  `TCP (IPv4)`, select `WSL2`. `$DISPLAY` should match the IP address in
  `X410`.

- If `WSL2` `networkingMode` is mirrored, `DISPLAY=localhost:0` works with
  `X410` and `DISPLAY=:0` works with `WSLg`.

  `$env:USERPROFILE\.wslconfig`:

  ```ini
  [wsl2]
  networkingMode=mirrored
  ```

  ```bash
  export DISPLAY=localhost:0.0
  ```

  Remote Desktop should connect to `localhost:3395`.

## Windows Terminal Shell Integration

`profile` (bash) and `zlogin` (zsh) emit the escape sequences for
[Windows Terminal shell integration] when `$WT_SESSION` is set,
which requires `WT_SESSION` in `WSLENV` (see [Installation](#installation)):

- `OSC 9;9` reports the working directory, so new tabs and panes open there.
- `OSC 133;A`/`B` wrap the prompt, `OSC 133;C` marks command output, and
  `OSC 133;D;<exit status>` marks command completion.

In zsh, `zlogin` wraps the Starship `PROMPT` after `zshrc` has initialized it.
Enable the marks in the Windows Terminal profile (`settings.json`):

```json
"autoMarkPrompts": true,
"showMarksOnScrollbar": true
```

## SSH Configuration

[SSH on WSL]

## Fonts for Gvim

### Nerd Fonts

[Nerd Fonts] is a project that attempts to patch as many developer targeted
fonts as possible with a high number of additional glyphs (icons). The main
goal is to specifically add a high number of additional glyphs from popular
'iconic fonts' such as Font Awesome, Devicons, Octicons, and others.

### Cascadia-Code Fonts

[Microsoft Cascadia Code Powerline font] works well in WSL and Windows.

### Caskaydia Cove Regular Nerd Font

[Caskaydia Cove] patches Cascadia-Code with powerline and nerd font glyphs. It
is the default for gVim in <https://github.com/jfishe/vimfiles>.

### Font Installation

Download selected fonts to the directory below and update the font cache. WSL
should use Windows Compatible fonts.

```{.bash contenteditable="true" spellcheck="false" caption="bash"}
fc-cache -vf ~/.local/share/fonts
```

Otherwise, install the fonts in Windows and share with WSL. Copy
[`etc/fonts/local.conf`] to `/etc/fonts/local.conf`.
[Sharing Windows fonts with WSL] provides details.

```{.bash contenteditable="true" spellcheck="false" caption="bash"}
# To download only the CaskaydiaCove fonts, shallow clone Nerd Fonts.
git clone -n --depth=1 --filter=tree:0 https://github.com/ryanoasis/nerd-fonts.git
cd nerd-fonts
git sparse-checkout set --no-cone patched-fonts/CascadiaCode
git checkout

# Install in Windows
cd patched-fonts/CascadiaCode
wslview .
# Virus scan, select ttf files and right-click install.

# Update the font cache
fc-cache -v
```

## Taskwarrior

Vimwiki and taskwiki are configured to use the `$TASKRC` and `$TASKDATA`
located in the Vimwiki root.
Either set the environment or link to the appropriate
locations to use `task` from the shell.

```text
.task -> vimwiki/.task
.taskrc -> vimwiki/.taskrc
$XDG_CONFIG_HOME/taskopen/taskopenrc -> vimwiki/.taskopenrc
```

## Oh My Zsh Configuration

[Oh My Zsh Custom] summarizes custom plugins and aliases.

[caskaydia cove]: https://github.com/ryanoasis/nerd-fonts/tree/master/patched-fonts/CascadiaCode/Regular
[github: server certificate verification failed]: https://stackoverflow.com/questions/35821245/github-server-certificate-verification-failed
[how to fix ssl certificate problem unable to get local issuer certificate git error]: https://komodor.com/learn/how-to-fix-ssl-certificate-problem-unable-to-get-local-issuer-certificate-git-error/
[install.sh]: install.sh
[update.sh]: update.sh
[jfishe / dotfiles-chezmoi]: https://github.com/jfishe/dotfiles-chezmoi
[jfishe / vimfiles]: https://github.com/jfishe/vimfiles
[microsoft cascadia code powerline font]: https://github.com/microsoft/cascadia-code/releases
[nerd fonts]: https://github.com/buzzkillhardball/nerdfonts
[oh my zsh custom]: oh-my-zsh/custom/README.md
[rc file (dotfile) management]: https://github.com/thoughtbot/rcm
[rcm --- dotfile management]: http://thoughtbot.github.io/rcm/rcm.7.html
[share environment variables between windows and wsl]: https://docs.microsoft.com/en-us/windows/wsl/interop#share-environment-variables-between-windows-and-wsl
[sharing windows fonts with wsl]: https://x410.dev/cookbook/wsl/sharing-windows-fonts-with-wsl/
[ssh on wsl]: https://www.illuminiastudios.com/dev-diaries/ssh-on-windows-subsystem-for-linux/
[this problem after waking up from windows sleep mode]: https://github.com/microsoft/WSL/issues/4992
[using x410 with wsl2]: https://x410.dev/cookbook/wsl/using-x410-with-wsl2
[windows terminal shell integration]: https://learn.microsoft.com/en-us/windows/terminal/tutorials/shell-integration
[x410 known issues and workarounds]: https://x410.dev/cookbook/x410-known-issues-and-workarounds/
[`etc/fonts/local.conf`]: etc/fonts/local.conf
[prek]: https://prek.j178.dev
[python developer tooling handbook]: https://pydevtools.com/handbook/how-to/how-to-protect-against-python-supply-chain-attacks-with-uv/
