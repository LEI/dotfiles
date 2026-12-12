# ~/.zshrc

# Dedupe PATH entries on assignment
typeset -U path PATH

[ -f ~/.profile ] && emulate sh -c '. ~/.profile'

HISTFILE=~/.zsh_history
HISTSIZE=10000
SAVEHIST=10000
setopt hist_ignore_dups share_history

command -v mise >/dev/null 2>&1 && eval "$(mise activate zsh)"
