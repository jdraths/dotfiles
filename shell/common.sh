# Shared shell config for bash and zsh. Managed in ~/dotfiles — edit there.
# Loaded via ~/.bash_aliases (bash) or ~/.zshrc (zsh).

# ---- PATH / env
[ -x /opt/homebrew/bin/brew ] && eval "$(/opt/homebrew/bin/brew shellenv)"
export PATH="$HOME/.local/bin:$HOME/.local/share/fnm:$PATH"
export EDITOR=micro VISUAL=micro
export NOTES_DIR="$HOME/notes"
_shell="${ZSH_VERSION:+zsh}${BASH_VERSION:+bash}"

# ---- node via fnm (auto-switches version per project)
command -v fnm >/dev/null && eval "$(fnm env --use-on-cd --version-file-strategy=recursive --shell "$_shell")"

# ---- general
alias ll='ls -alF' la='ls -A'
alias dot='cd ~/dotfiles'
alias c='claude'

# ---- Claude session limit: unlimited by default. On memory-constrained machines,
# cap concurrent sessions per machine in ~/.shell.local, e.g.  export CLAUDE_MAX_SESSIONS=5
# Bypass once with:  claude --force
claude() {
  local max="${CLAUDE_MAX_SESSIONS:-0}" pids n force=0 avail
  [ "${1:-}" = "--force" ] && { force=1; shift; }
  case "${1:-}" in -p|--print|-v|--version|-h|--help|update|doctor|mcp|config) command claude "$@"; return ;; esac
  pids="$(pgrep -x -u "$(id -u)" claude)"; n=$(printf '%s' "$pids" | grep -c .)
  if [ "$max" -gt 0 ] && [ "$n" -ge "$max" ] && [ $force -eq 0 ]; then
    printf '\033[33m✋ %s Claude sessions already running (limit %s):\033[0m\n' "$n" "$max"
    for p in $pids; do
      printf '   pid %-7s %5s MB  %s\n' "$p" "$(( $(ps -o rss= -p "$p") / 1024 ))" \
        "$(readlink "/proc/$p/cwd" 2>/dev/null || lsof -a -p "$p" -d cwd -Fn 2>/dev/null | sed -n 's/^n//p')"
    done
    echo "   Finish or close one first, or run: claude --force"
    return 1
  fi
  if [ -r /proc/meminfo ]; then
    avail=$(awk '/MemAvailable/{print int($2/1024)}' /proc/meminfo)
    [ "$avail" -lt 1024 ] && printf '\033[33m⚠ Only %s MB RAM free — this session may slow everything down.\033[0m\n' "$avail"
  fi
  command claude "$@"
}

# ---- TUI tools
alias lg='lazygit'
# y: browse files with yazi; when you quit, your shell cd's to where you ended up
y() {
  local tmp cwd; tmp="$(mktemp -t yazi-cwd.XXXXXX)"
  yazi "$@" --cwd-file="$tmp"
  cwd="$(cat -- "$tmp")"; [ -n "$cwd" ] && [ "$cwd" != "$PWD" ] && cd -- "$cwd"
  rm -f -- "$tmp"
}

# ---- notes (see `note -h`)
alias n='note'          # today's note
alias nn='note inbox'   # scratch inbox

# ---- git
alias gs='git status -sb'
alias gl='git log --oneline --graph -20'
alias gd='git diff'
alias gaa='git add .'
alias gco='git checkout'

# Delete local branches already merged (keeps main/master/develop/alpha and current).
# Pass -a to delete ALL other local branches, merged or not (force).
gclean() {
  local keep='(^\*|^\+|^ *(main|master|develop|alpha)$)'
  if [ "${1:-}" = "-a" ]; then
    git branch | grep -Ev "$keep" | xargs -r git branch -D
  else
    git branch --merged | grep -Ev "$keep" | xargs -r git branch -d
  fi
}

# ---- python venvs
alias mvenv='python3 -m venv .venv'
alias avenv='source .venv/bin/activate'
alias dvenv='deactivate'

# ---- per-OS
case "$(uname -s)" in
  Darwin) alias brave='open -a "Brave Browser"' ;;
esac

# ---- upkeep reminders (interactive shells only, silent unless something is due)
_upkeep_nag() {
  [ -f /var/run/reboot-required ] && printf '\033[33m⚠ Restart needed for updates — run "sudo reboot" when agents are idle.\033[0m\n'
  local f="$HOME/.local/state/dotfiles/last-maint" now; now="$(date +%s)"
  [ -f "$f" ] || { mkdir -p "${f%/*}"; echo "$now" > "$f"; }   # start the clock on first run
  [ $(( (now - $(cat "$f")) / 86400 )) -ge 90 ] && printf '\033[33m🔧 90 days since last upkeep — run "maint".\033[0m\n'
  return 0
}
case $- in *i*) _upkeep_nag ;; esac

# ---- machine-specific, untracked overrides
[ -f "$HOME/.shell.local" ] && . "$HOME/.shell.local"
