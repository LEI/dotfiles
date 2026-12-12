# ~/.bashrc

[ -f ~/.profile ] && . ~/.profile

case $- in
*i*) ;;
*) return ;;
esac

# Fedora bash leaves its system bashrc to the user one, Debian builds it in
[ -f /etc/bashrc ] && . /etc/bashrc

HISTCONTROL=ignorespace:ignoredups:erasedups
HISTSIZE=-1
shopt -s histappend

command -v mise >/dev/null 2>&1 && eval "$(mise activate bash)"

# Opt-in direnv module, for repos that ship an .envrc
command -v direnv >/dev/null 2>&1 && eval "$(direnv hook bash)"
