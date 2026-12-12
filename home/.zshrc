# ~/.zshrc

# Dedupe PATH entries on assignment
typeset -U path PATH

[ -f ~/.profile ] && emulate sh -c '. ~/.profile'

HISTFILE=~/.zsh_history
HISTSIZE=1000000
SAVEHIST=1000000
setopt hist_ignore_dups hist_ignore_space hist_verify share_history

# Refuse to overwrite files on redirect, use >| to force
setopt NO_CLOBBER

bindkey -e

# Match the whole buffer prefix, not only the first word
autoload -U up-line-or-beginning-search down-line-or-beginning-search
zle -N up-line-or-beginning-search
zle -N down-line-or-beginning-search
bindkey '^[[A' up-line-or-beginning-search
bindkey '^[[B' down-line-or-beginning-search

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

command -v mise >/dev/null 2>&1 && eval "$(mise activate zsh)"

# Opt-in atuin module, after mise activate so its tool is on PATH
command -v atuin >/dev/null 2>&1 && eval "$(atuin init zsh)"

# Opt-in direnv module, for repos that ship an .envrc
command -v direnv >/dev/null 2>&1 && eval "$(direnv hook zsh)"

# Untracked per-host overrides
if [ -f "$HOME/.zshrc.local" ]; then
  # shellcheck source=/dev/null
  . "$HOME/.zshrc.local"
fi
