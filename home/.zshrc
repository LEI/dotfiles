# ~/.zshrc

# Dedupe PATH entries on assignment
typeset -U path PATH

[ -f ~/.profile ] && emulate sh -c '. ~/.profile'

HISTFILE=~/.zsh_history
HISTSIZE=1000000
SAVEHIST=1000000
setopt hist_ignore_dups hist_ignore_space hist_verify

# Refuse to overwrite files on redirect, use >| to force
setopt NO_CLOBBER

# Allow # for comments in interactive shells
setopt INTERACTIVE_COMMENTS

# Case-insensitive globbing
setopt NO_CASE_GLOB

# Include dotfiles in globbing and completion
setopt GLOB_DOTS

# Pass unmatched globs as literal strings instead of erroring
setopt NO_NOMATCH

# Move cursor into the word on completion, not just the end
setopt COMPLETE_IN_WORD

# Zsh 5.2+ options
autoload -Uz is-at-least
if is-at-least 5.2; then
  # Recursive globbing with ** (e.g. **/*.txt)
  setopt GLOB_STAR_SHORT
fi

bindkey -e

# Match the whole buffer prefix, not only the first word
autoload -U up-line-or-beginning-search down-line-or-beginning-search
zle -N up-line-or-beginning-search
zle -N down-line-or-beginning-search
bindkey '^[[A' up-line-or-beginning-search
bindkey '^[[B' down-line-or-beginning-search

# Word navigation: option or ctrl+option + arrow, varies by terminal
bindkey '^[[1;3D' backward-word
bindkey '^[[1;3C' forward-word
bindkey '^[^[[D' backward-word
bindkey '^[^[[C' forward-word
bindkey '^[[1;7D' backward-word
bindkey '^[[1;7C' forward-word

[ -n "$HOMEBREW_PREFIX" ] && fpath=("$HOMEBREW_PREFIX/share/zsh/site-functions" $fpath)

autoload -U +X compinit
zcompdump="${XDG_CACHE_HOME:-$HOME/.cache}/zsh/zcompdump"
[ -d "${zcompdump%/*}" ] || mkdir -p "${zcompdump%/*}"
compinit_flags=(-d "$zcompdump")
mtime=$(stat -f%m "$zcompdump" 2>/dev/null || stat -c%Y "$zcompdump" 2>/dev/null || echo 0)
# -C skips the security check and reuses the dump when it is under a day old
[ "$(($(date +%s) - mtime))" -lt 86400 ] && compinit_flags+=(-C)
compinit "${compinit_flags[@]}"
unset compinit_flags mtime zcompdump

# Selection mode on second tab, first tab shows the list
zstyle ':completion:*' menu select

# Case-insensitive, partial-word, then substring matching
zstyle ':completion:*' matcher-list 'm:{a-zA-Z}={A-Za-z}' 'r:|=*' 'l:|=* r:|=*'

# Color completion lists like ls
zstyle ':completion:*' list-colors "${(s.:.)LS_COLORS}"

command -v mise >/dev/null 2>&1 && eval "$(mise activate zsh)"

# Opt-in atuin module, after mise activate so its tool is on PATH
# Without atuin, share history across sessions via the file, which re-reads it at every prompt
if command -v atuin >/dev/null 2>&1; then
  eval "$(atuin init zsh)"
else
  setopt share_history
fi

# Opt-in direnv module, for repos that ship an .envrc
command -v direnv >/dev/null 2>&1 && eval "$(direnv hook zsh)"

# Opt-in starship module, the prompt, after the other shell hooks
command -v starship >/dev/null 2>&1 && eval "$(starship init zsh)"

# Opt-in fnox module: low-value secrets from the untracked per-host file
# A time limit keeps a locked keychain from blocking the shell start, gtimeout is GNU timeout on macOS
fnox_timeout="$(command -v timeout || command -v gtimeout)"
if [ -n "$fnox_timeout" ] && command -v fnox >/dev/null 2>&1 &&
  [ -f ~/.config/fnox/secrets.toml ]; then
  eval "$("$fnox_timeout" 3 fnox --no-color --non-interactive --config ~/.config/fnox/secrets.toml export --format shell </dev/null)"
fi
unset fnox_timeout

# Opt-in sheldon module: autosuggestions and syntax highlighting, after the other hooks
command -v sheldon >/dev/null 2>&1 && eval "$(sheldon source)"

# Untracked per-host overrides
if [ -f "$HOME/.zshrc.local" ]; then
  # shellcheck source=/dev/null
  . "$HOME/.zshrc.local"
fi
