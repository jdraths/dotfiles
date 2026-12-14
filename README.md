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
| `packages` | Ubuntu: apt (ripgrep, fd, btop, tmux, zsh, build tools) · Mac: Homebrew + `Brewfile` (incl. Rectangle) |
| `tools`    | Latest gh, [lazygit](https://github.com/jesseduffield/lazygit), [yazi](https://yazi-rs.github.io), [micro](https://micro-editor.github.io) (Linux: checksum-verified GitHub releases, no sudo; re-run to update) |
| `node`     | Node LTS via [fnm](https://github.com/Schniz/fnm) — auto-switches per project `.nvmrc` |
| `python`   | [uv](https://docs.astral.sh/uv/) |
| `tailscale`| [Tailscale](https://tailscale.com): reach this machine from your laptop/phone anywhere, no open ports. Prompts a login URL |
| `claude`   | Merges pre-approved read-only commands into your Claude Code settings — review `claude/settings.json` first |
| `notes`    | Clones your private `<you>/notes` GitHub repo into `~/notes` (needs `gh auth login` first) |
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
| `note -p` | sync notes with your private GitHub repo (also runs during `maint`) |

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

**Claude sessions**: unlimited concurrent sessions by default. On a memory-constrained machine, cap it with
`export CLAUDE_MAX_SESSIONS=5` in `~/.shell.local` — once set, `claude` refuses to start past the cap and lists
the running ones by project. Bypass once with `claude --force`.

**Python**: `mvenv` create `.venv` · `avenv` activate · `dvenv` deactivate

## Upkeep

Security updates install automatically. For everything else, run **`maint`** when your terminal
reminds you (every 90 days, or when a restart is needed). It updates system packages, gh/lazygit/yazi/micro,
uv, Node LTS, pulls the latest dotfiles, and syncs your notes.

## Multiple git identities

Have a work and a personal GitHub account? Give each a folder:

```sh
git identity add work ~/code/work     # prompts for name/email, creates an SSH key
git identity clone work org/repo      # clones into ~/code/work as that identity
git identity which                    # check who you are in the current repo
git identity add work ~/old-projects  # add another folder to an existing identity
git identity check ~/old-projects     # see who each existing repo commits as (--fix removes per-repo overrides)
```

Already have an SSH key registered on that account? `git identity add` lets you reuse it instead of making a new one.

Every repo under `~/code/work/` then commits and pushes as that account automatically.
Identity details stay on the machine (`~/.gitconfig`, `~/.gitconfig.d/`), not in this repo.

## Git worktrees

`git worktree` only checks out tracked files, so a new worktree never gets your `.env`. `wt` wraps
worktree create/remove and copies any untracked `.env`-style file (wherever it lives in the repo)
into the new one, so local secrets/DB creds work immediately:

```sh
wt new feature-x        # branches off main into ../<repo>-worktrees/feature-x, copies .env in
wt new feature-x dev    # branch off dev instead of main
wt env                  # copy .env into the current dir (e.g. a worktree opened some other way)
wt ls                   # list worktrees
wt rm feature-x         # remove the worktree, offers to delete the branch too
```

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
