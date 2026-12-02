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

# ---- machine-specific, untracked overrides
[ -f "$HOME/.shell.local" ] && . "$HOME/.shell.local"
