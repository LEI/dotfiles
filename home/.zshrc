# ~/.zshrc

# Dedupe PATH entries on assignment
typeset -U path PATH

[ -f ~/.profile ] && emulate sh -c '. ~/.profile'

HISTFILE=~/.zsh_history
HISTSIZE=1000000
SAVEHIST=1000000
setopt hist_ignore_dups hist_ignore_space hist_verify share_history

command -v mise >/dev/null 2>&1 && eval "$(mise activate zsh)"

# Opt-in atuin module, after mise activate so its tool is on PATH
command -v atuin >/dev/null 2>&1 && eval "$(atuin init --disable-up-arrow zsh)"

# Opt-in direnv module, for repos that ship an .envrc
command -v direnv >/dev/null 2>&1 && eval "$(direnv hook zsh)"
