# dotfiles

Personal dotfiles, managed with [GNU stow](https://www.gnu.org/software/stow/).
Everything under [`home/`](home/) is symlinked into `$HOME`.

## Quick start (fresh machine)

```bash
git clone https://github.com/TomGeorge1234/dotfiles.git ~/.dotfiles
cd ~/.dotfiles
./bootstrap.sh
```

`bootstrap.sh` is idempotent and will:

1. install [oh-my-zsh](https://ohmyz.sh/) (without overwriting `~/.zshrc`),
2. clone the zsh plugins into `~/.oh-my-zsh/custom/plugins`,
3. install `stow`,
4. symlink the contents of `home/` into `$HOME`.

Then open a new terminal (or run `exec zsh`).

## What's inside

| File | Purpose |
| --- | --- |
| `home/.zshrc` | shared zsh + oh-my-zsh config; loads one of the two files below by hostname |
| `home/.config/zsh/laptop.zsh` | laptop only (macOS): NVM lazy-load, pipx path, `mila` helpers |
| `home/.config/zsh/mila.zsh` | Mila nodes only (`login-*`, `cn-*`): Slurm aliases, bun completions |
| `home/.zprofile` | login-shell environment |
| `home/.tmux.conf` | tmux config |
| `home/.vimrc` | vim config |
| `home/.gitconfig` | git config and aliases |
| `home/.ssh/config` | SSH host config (keys are **not** tracked) |
| `home/.config/herdr-app/` | Herdr: `custom` layout, grey themes, keys, settings and own mods (sidebar, tab bar, Git and Files panels with GitHub and Edit buttons, editor, `cmd-shift-t` agent tab, ``ctrl-shift-` `` shell below the agent) |
| `home/.claude/` | Claude Code: `settings.json` and the status line (`statusline.sh`: model, folder, git branch, context used); needs `jq` |
| `home/.local/bin/mila-dev-proxy` | ssh helper behind `ssh mila-dev`: finds the persistent job's node |

### Herdr

`bootstrap.sh` installs Herdr on macOS (`brew install --cask herdr-app`) and links its config. **Quit Herdr before running it**: while open, Herdr recreates its default `keys.json` and `settings.json` the moment they're moved. Only your own files are tracked; Herdr's shipped layouts and mods, and its state (`shared.json`, `view.json`, `data/`, ...), stay local. Herdr edits `settings.json` itself (zoom, appearance), so expect small diffs there. New Herdr files you want to keep (a new mod, theme or layout) must be moved into `home/.config/herdr-app/` and restowed.

See [docs/mila.md](docs/mila.md) for the Mila setup: the persistent `mila-dev` node, `mila code`, `mila-herdr` and how they fit together.

### zsh plugins

`zsh-autosuggestions` and `zsh-syntax-highlighting` aren't bundled with
oh-my-zsh. `bootstrap.sh` clones them into `~/.oh-my-zsh/custom/plugins/`;
re-running `./bootstrap.sh` pulls the latest.

## Prerequisites

`git` and `curl` (and `zsh`). On macOS, [Homebrew](https://brew.sh/) is used to
install `stow`; on Debian/Ubuntu, `apt`. To install `stow` from source instead:

```bash
cd /tmp
wget http://ftp.gnu.org/gnu/stow/stow-2.3.1.tar.gz
tar -xzvf stow-2.3.1.tar.gz
cd stow-2.3.1
./configure --prefix="$HOME/.local"
make && make install
```

## Manual stow

If you'd rather not run the bootstrap script:

```bash
cd ~/.dotfiles
stow home          # add --restow to refresh, --delete to remove
```

stow won't overwrite existing real files — remove or back them up first if it
reports a conflict.
