# dotfiles

My setup for Ubuntu and macOS: shell, git, editor, notes, and dev tools.

## Install

```sh
git clone https://github.com/jdraths/dotfiles ~/dotfiles
~/dotfiles/install.sh
```

It asks for your git name/email, then links configs and installs tools. Existing files are
backed up as `*.bak.<timestamp>`, never deleted. Re-running is safe.

Run just one part: `./install.sh links` · `./install.sh node python` · etc.

| Section    | What it does |
|------------|--------------|
| `links`    | Symlinks shell, git, micro configs and `bin/` scripts into place |
| `packages` | Ubuntu: apt (gh, ripgrep, fd, btop, tmux, zsh, micro) · Mac: Homebrew + `Brewfile` (incl. Rectangle) |
| `tui`      | [lazygit](https://github.com/jesseduffield/lazygit) and [yazi](https://yazi-rs.github.io) (Linux: verified GitHub release binaries, no sudo) |
| `node`     | Node LTS via [fnm](https://github.com/Schniz/fnm) — auto-switches per project `.nvmrc` |
| `python`   | [uv](https://docs.astral.sh/uv/) |
| `tailscale`| [Tailscale](https://tailscale.com): reach this machine from your laptop/phone anywhere, no open ports. Prompts a login URL |
| `claude`   | Merges pre-approved read-only commands into your Claude Code settings — review `claude/settings.json` first |
| `harden`   | *(optional, Linux)* firewall allowing only SSH, disables SSH passwords |
| `docker`   | *(optional, Linux)* Docker + docker group |

## Daily use

**Notes** (in [micro](https://micro-editor.github.io): Ctrl-S save, Ctrl-Q quit, autosaves)

| Command | |
|---|---|
| `n` | today's note |
| `nn` | scratch inbox |
| `note ideas` | `~/notes/ideas.md` (any name, subfolders ok) |
| `note -a call bob` | append a timestamped line without opening the editor |
| `note -s term` / `note -l` | search / list |

**Git**

| Command | |
|---|---|
| `gs` `gl` `gd` `gaa` `gco` | status, log graph, diff, add all, checkout |
| `gclean` | delete merged local branches (`gclean -a`: all non-main branches) |

**Browsing repos** (great in a pane next to your agents)

| Command | |
|---|---|
| `lg` | lazygit — changed files, diffs, stage, commit, branches. `?` shows keys |
| `y` | yazi file browser with previews; quitting leaves your shell in that folder |

**Python**: `mvenv` create `.venv` · `avenv` activate · `dvenv` deactivate

## Multiple git identities

Have a work and a personal GitHub account? Give each a folder:

```sh
git identity add work ~/code/work     # prompts for name/email, creates an SSH key
git identity clone work org/repo      # clones into ~/code/work as that identity
git identity which                    # check who you are in the current repo
```

Every repo under `~/code/work/` then commits and pushes as that account automatically.
Identity details stay on the machine (`~/.gitconfig`, `~/.gitconfig.d/`), not in this repo.

## Privacy (this repo is public)

Nothing machine-specific or private is ever stored here:

- **Local files, not symlinks**, for anything other programs write to: `~/.gitconfig` (your identity,
  `git config --global`), `~/.zshrc` (installers append here), `~/.claude/settings.json`.
  They load the shared config from this repo, so writes stay on the machine.
- **Allowlist `.gitignore`**: new files aren't committed unless you add them to `.gitignore` explicitly.
- **Pre-commit scan** (`bin/dotfiles-scan`) blocks secrets, tokens, keys, non-noreply emails, private IPs,
  home paths, and anything in `~/.config/dotfiles/private-words` (your own list, kept off GitHub).
  Run `dotfiles-scan --all` to audit everything including history.
- GitHub secret scanning + push protection are on for the repo.

## Customizing

- Machine-only shell tweaks and secrets/API keys: `~/.shell.local` (never in the repo)
- Shared aliases/functions: `shell/common.sh`
- Mac apps: `Brewfile`
