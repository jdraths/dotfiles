#!/usr/bin/env bash
# Set up this machine. Safe to re-run.
#
#   ./install.sh                 everything in the default list below
#   ./install.sh links node      only the sections you name
#
# Default:  links packages tools node python tailscale claude notes
# Optional: harden (Linux: firewall + key-only SSH)   docker (Linux)
set -euo pipefail
DOT="$(cd "$(dirname "$0")" && pwd)"
BIN="$HOME/.local/bin"; mkdir -p "$BIN"
OS="$(uname -s)"   # Linux | Darwin
say(){ printf '\n\033[1;34m==> %s\033[0m\n' "$*"; }
has(){ command -v "$1" >/dev/null; }

link(){ # link <file in repo> <target>
  local src="$DOT/$1" dst="$2"
  mkdir -p "$(dirname "$dst")"
  [ "$(readlink "$dst" 2>/dev/null)" = "$src" ] && return
  if [ -e "$dst" ] || [ -L "$dst" ]; then mv "$dst" "$dst.bak.$(date +%s)"; echo "  backed up old $dst"; fi
  ln -s "$src" "$dst"; echo "  linked $dst"
}

do_links(){
  say "Linking config files"
  # Files that OTHER programs write to (~/.gitconfig, ~/.zshrc, ~/.claude/settings.json)
  # are NOT symlinked — they stay local and just load the repo's version. That way
  # `git config --global`, installers, etc. can never write into this public repo.
  link shell/common.sh      "$HOME/.bash_aliases"     # Ubuntu's ~/.bashrc sources this
  link git/gitconfig        "$HOME/.config/git/config"
  link micro/settings.json  "$HOME/.config/micro/settings.json"
  link micro/bindings.json  "$HOME/.config/micro/bindings.json"
  for f in "$DOT"/bin/*; do link "bin/$(basename "$f")" "$BIN/$(basename "$f")"; done
  local_stub "$HOME/.zshrc" "source \"$DOT/zsh/zshrc\""
  if [ "$OS" = Darwin ] && ! grep -q bash_aliases "$HOME/.bash_profile" 2>/dev/null; then
    echo '[ -f ~/.bash_aliases ] && . ~/.bash_aliases' >> "$HOME/.bash_profile"
  fi
  migrate_gitconfig
  if ! git config -f "$HOME/.gitconfig" user.email >/dev/null; then
    if [ -t 0 ]; then
      say "Your default git identity (stored only on this machine, in ~/.gitconfig)"
      read -rp "  name: " n
      read -rp "  email (tip: GitHub noreply address keeps your real email private): " e
      git config -f "$HOME/.gitconfig" user.name "$n"
      git config -f "$HOME/.gitconfig" user.email "$e"
    else echo "  (no terminal: skipped git identity, re-run ./install.sh links)"; fi
  fi
  # Privacy guard for this repo: pre-commit scan + your private-words list
  git -C "$DOT" config core.hooksPath .githooks
  local words="$HOME/.config/dotfiles/private-words"
  if [ ! -s "$words" ]; then
    mkdir -p "$(dirname "$words")"
    printf '# One regex per line. Commits to ~/dotfiles containing any of these are blocked.\n# Add: real name, personal emails, other GitHub usernames, hostnames, employer...\n' > "$words"
    echo "  created $words — add your private words to it (micro $words)"
  fi
}

# Write a small local file that loads the repo version, keeping local additions.
local_stub(){ # local_stub <file> <line>
  local f="$1" line="$2"
  if [ -L "$f" ]; then rm "$f"; fi                     # replace old symlink setups
  grep -qF "$line" "$f" 2>/dev/null && return
  { echo "# Local to this machine (not in dotfiles). Installers may append below safely."; echo "$line"; cat "$f" 2>/dev/null || true; } > "$f.tmp"
  mv "$f.tmp" "$f"
  echo "  wrote $f"
}

# Older layout symlinked ~/.gitconfig and used ~/.gitconfig.local; fold into a real ~/.gitconfig.
migrate_gitconfig(){
  if [ -L "$HOME/.gitconfig" ]; then rm "$HOME/.gitconfig"; echo "  ~/.gitconfig is now a local file"; fi
  if [ -f "$HOME/.gitconfig.local" ]; then
    cat "$HOME/.gitconfig.local" >> "$HOME/.gitconfig" && rm "$HOME/.gitconfig.local"
    echo "  merged ~/.gitconfig.local into ~/.gitconfig"
  fi
}

do_packages(){
  if [ "$OS" = Darwin ]; then
    say "Homebrew packages"
    has brew || /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
    eval "$(/opt/homebrew/bin/brew shellenv 2>/dev/null || /usr/local/bin/brew shellenv)"
    # Skip anything you already have from elsewhere (Apple's git, a standalone uv, manually
    # installed apps...) — otherwise brew installs a second copy alongside it.
    local bf line name cmd app; bf="$(mktemp)"
    while IFS= read -r line; do
      if [[ "$line" =~ ^brew\ \"([^\"]+)\" ]]; then
        name="${BASH_REMATCH[1]}"; case "$name" in ripgrep) cmd=rg;; *) cmd="$name";; esac
        if has "$cmd" && ! brew list --formula "$name" >/dev/null 2>&1; then
          echo "  $name: already installed ($(command -v "$cmd")) — leaving it alone"; continue
        fi
      elif [[ "$line" =~ ^cask\ \"([^\"]+)\" ]]; then
        name="${BASH_REMATCH[1]}"
        app="$(brew info --cask --json=v2 "$name" 2>/dev/null | jq -r '.casks[0].artifacts[]?.app?[0]? // empty' | head -1)"
        if [ -n "$app" ] && [ -e "/Applications/$app" ] && ! brew list --cask "$name" >/dev/null 2>&1; then
          echo "  $app: already installed — leaving it alone"; continue
        fi
      fi
      echo "$line"
    done < "$DOT/Brewfile" > "$bf"
    # --no-upgrade: never change versions of things you already have
    brew bundle --no-upgrade --file="$bf" || echo "  some Homebrew items failed (see above) — continuing"
    rm -f "$bf"
  else
    say "apt packages (asks for your sudo password)"
    sudo apt-get update -qq
    sudo apt-get install -y build-essential git curl unzip jq ripgrep fd-find btop tmux zsh
    [ -e "$BIN/fd" ] || ln -s "$(command -v fdfind)" "$BIN/fd"
  fi
}

# Download a GitHub release asset into a temp dir and verify its sha256
# against GitHub's recorded digest. Prints the temp dir path.
gh_fetch(){ # gh_fetch <owner/repo> <asset-regex>
  local api="https://api.github.com/repos/$1/releases/latest" json url name sum tmp
  json="$(curl -fsSL "$api")"
  read -r name url sum < <(printf '%s' "$json" | python3 -c '
import json,re,sys
for a in json.load(sys.stdin)["assets"]:
    if re.fullmatch(sys.argv[1], a["name"]):
        print(a["name"], a["browser_download_url"], (a.get("digest") or "").removeprefix("sha256:")); break
' "$2")
  [ -n "${url:-}" ] || { echo "no asset matching $2 in $1" >&2; return 1; }
  tmp="$(mktemp -d)"; curl -fsSL -o "$tmp/$name" "$url"
  if [ -n "$sum" ]; then echo "$sum  $tmp/$name" | sha256sum -c --quiet - >&2 || return 1
  else echo "  warning: no checksum published for $name" >&2; fi
  echo "$tmp/$name"
}

latest_tag(){ curl -fsSL "https://api.github.com/repos/$1/releases/latest" | jq -r .tag_name | sed 's/^v//'; }
# up_to_date <cmd> <owner/repo>: true if <cmd> exists and its --version mentions the latest release
up_to_date(){ has "$1" && "$1" --version 2>/dev/null | grep -qF "$(latest_tag "$2")"; }

do_tools(){
  say "gh, lazygit, yazi, micro (installs or updates to latest)"
  if [ "$OS" = Darwin ]; then
    local p; for p in gh lazygit yazi micro; do has "$p" || brew install "$p"; done
    return
  fi
  local a64 f d
  case "$(uname -m)" in x86_64) a64=0;; aarch64|arm64) a64=1;; *) echo "unsupported arch"; return 1;; esac
  if up_to_date gh cli/cli; then echo "  gh: up to date"; else
    f="$(gh_fetch cli/cli "gh_.*_linux_$([ $a64 = 1 ] && echo arm64 || echo amd64)\\.tar\\.gz")"; d="$(dirname "$f")"
    tar -xzf "$f" -C "$d" && install -m755 "$d"/gh_*/bin/gh "$BIN/gh"; fi
  if up_to_date lazygit jesseduffield/lazygit; then echo "  lazygit: up to date"; else
    f="$(gh_fetch jesseduffield/lazygit "lazygit_.*_linux_$([ $a64 = 1 ] && echo arm64 || echo x86_64)\\.tar\\.gz")"
    tar -xzf "$f" -C "$(dirname "$f")" lazygit && install -m755 "$(dirname "$f")/lazygit" "$BIN/lazygit"; fi
  if up_to_date yazi sxyazi/yazi; then echo "  yazi: up to date"; else
    f="$(gh_fetch sxyazi/yazi "yazi-$([ $a64 = 1 ] && echo aarch64 || echo x86_64)-unknown-linux-gnu\\.zip")"; d="$(dirname "$f")"
    python3 -m zipfile -e "$f" "$d" && install -m755 "$d"/yazi-*/yazi "$d"/yazi-*/ya "$BIN/"; fi
  if up_to_date micro zyedidia/micro; then echo "  micro: up to date"; else
    (cd "$BIN" && curl -fsSL https://getmic.ro | bash >/dev/null); fi
  echo "  installed: gh $(gh --version | awk 'NR==1{print $3}'), lazygit $(lazygit --version | grep -oE '(^|, )version=[^,]+' | head -1 | cut -d= -f2), yazi $(yazi --version | awk '/Version/{print $2}'), micro $(micro --version | awk 'NR==1{print $2}')"
}
do_tui(){ do_tools; }   # old name

do_node(){
  say "Node LTS via fnm"
  if ! has fnm && [ ! -x "$HOME/.local/share/fnm/fnm" ]; then
    curl -fsSL https://fnm.vercel.app/install | bash -s -- --skip-shell
  fi
  export PATH="$HOME/.local/share/fnm:$PATH"; eval "$(fnm env --shell bash)"
  # An old shell config may set this; Node 25+ has no bundled corepack, so it makes installs fail
  export FNM_COREPACK_ENABLED=false
  fnm install --lts
  # Only set a default if you don't have one — never switch an existing setup's Node
  if fnm list | grep -q 'default'; then echo "  keeping your existing default: $(fnm list | grep default | awk '{print $2}')"
  else fnm default lts-latest; fi
  # Node 25+ no longer bundles corepack (pnpm/yarn shims) — install it explicitly
  eval "$(fnm env --shell bash)"
  if has pnpm || has yarn; then echo "  pnpm/yarn already installed — leaving them alone"
  else has corepack || npm install -g --silent corepack; corepack enable || true; fi
}

do_python(){
  say "Python tooling (uv)"
  has uv || curl -LsSf https://astral.sh/uv/install.sh | env UV_NO_MODIFY_PATH=1 sh
}

do_claude(){
  # Merged as a copy, not symlinked: Claude Code writes to this file, and those
  # writes (env vars, project paths) must never land in the public repo.
  say "Claude Code settings (pre-approved read-only commands)"
  local f="$HOME/.claude/settings.json" cur; mkdir -p "$HOME/.claude"
  cur="$(cat "$f" 2>/dev/null || echo '{}')"          # also reads through an old symlink
  printf '%s' "$cur" | jq -s '.[0] as $mine | .[1] as $repo | $repo * $mine
      | .permissions.allow = ((($mine.permissions.allow // []) + ($repo.permissions.allow // [])) | unique)' \
      - "$DOT/claude/settings.json" > "$f.tmp"
  rm -f "$f" && mv "$f.tmp" "$f"                       # replaces a symlink with a real file
  echo "  merged into $f"
}

do_tailscale(){
  say "Tailscale (private network between your machines)"
  if [ "$OS" = Darwin ]; then
    if [ -e /Applications/Tailscale.app ] || has tailscale; then echo "  already installed"
    else brew install --cask tailscale-app; echo "  Open the Tailscale app from Applications and log in."; fi
    return
  fi
  has tailscale || curl -fsSL https://tailscale.com/install.sh | sh   # official script; uses sudo
  if tailscale status >/dev/null 2>&1; then
    echo "  already connected as $(tailscale status --self --peers=false | awk '{print $2}')"
  else
    echo "  Open the URL below to add this machine to your tailnet:"
    sudo tailscale up
  fi
  echo "  This machine: $(tailscale ip -4 2>/dev/null | head -1)   (ssh $USER@$(hostname) works from your other tailnet devices)"
}

do_notes(){
  # Clones your private <github-user>/notes repo into ~/notes (override: NOTES_REPO=owner/repo)
  say "Notes (private GitHub repo)"
  local d="${NOTES_DIR:-$HOME/notes}" repo
  if [ -d "$d/.git" ]; then echo "  $d already set up"; return; fi
  has gh && gh auth status >/dev/null 2>&1 || { echo "  skipped: log in first (gh auth login), then ./install.sh notes"; return; }
  repo="${NOTES_REPO:-$(gh api user -q .login)/notes}"
  gh repo view "$repo" >/dev/null 2>&1 || { echo "  skipped: no repo $repo"; return; }
  if [ -d "$d" ] && [ -n "$(ls -A "$d")" ]; then
    # Merge: GitHub copy + local-only files. Same name, different content -> keep both.
    local tmp f rel; tmp="$(mktemp -d)"; gh repo clone "$repo" "$tmp/notes" -- -q
    (cd "$d" && find . -type f ! -path './.git/*') | while read -r rel; do
      f="$tmp/notes/$rel"; mkdir -p "$(dirname "$f")"
      if [ ! -e "$f" ]; then cp -p "$d/$rel" "$f"
      elif ! cmp -s "$d/$rel" "$f"; then cp -p "$d/$rel" "${f%.*}.from-$(hostname -s).${f##*.}"; fi
    done
    mv "$d" "$d.bak.$(date +%s)" && mv "$tmp/notes" "$d"
    (cd "$d" && git add -A && { git diff --cached --quiet || git commit -q -m "notes: merge from $(hostname -s)"; })
    echo "  merged your existing notes with $repo (old folder kept as $d.bak.*). Run 'note -p' to upload."
  else
    gh repo clone "$repo" "$d" -- -q && echo "  cloned $repo into $d"
  fi
}

do_harden(){
  [ "$OS" = Linux ] || { echo "harden is Linux-only"; return; }
  say "Firewall (SSH only) + key-only SSH login"
  [ -s "$HOME/.ssh/authorized_keys" ] || { echo "No ~/.ssh/authorized_keys — refusing (would lock you out)."; return 1; }
  sudo apt-get install -y ufw
  sudo ufw allow OpenSSH && sudo ufw --force enable
  printf 'PasswordAuthentication no\nKbdInteractiveAuthentication no\n' | sudo tee /etc/ssh/sshd_config.d/10-hardening.conf >/dev/null
  sudo systemctl reload ssh
}

do_docker(){
  [ "$OS" = Linux ] || { echo "On Mac, install Docker Desktop or OrbStack."; return; }
  say "Docker"
  has docker || curl -fsSL https://get.docker.com | sudo sh
  sudo usermod -aG docker "$USER"; echo "  log out and back in for docker group to apply"
}

[ $# -eq 0 ] && set -- links packages tools node python tailscale claude notes
for s in "$@"; do
  declare -F "do_$s" >/dev/null || { echo "Unknown section: $s"; sed -n '2,8p' "$0"; exit 1; }
  "do_$s"
done
say "All set. Open a new terminal (or: exec \$SHELL)."
