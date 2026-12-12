# ~/.bashrc

if [ -f ~/.profile ]; then
  . ~/.profile
fi

case $- in
*i*) ;;
*) return ;;
esac

# Fedora bash leaves its system bashrc to the user one, Debian builds it in
[ -f /etc/bashrc ] && . /etc/bashrc

HISTCONTROL=ignorespace:ignoredups:erasedups
HISTSIZE=-1
HISTTIMEFORMAT='%Y-%m-%d:%H:%M '
shopt -s histappend

# Save multi-line commands as one history entry
shopt -s cmdhist

# Re-edit failed history substitutions
shopt -s histreedit

# Expand history substitution before executing
shopt -s histverify

# Autocorrect minor typos in cd
shopt -s cdspell

# Update LINES/COLUMNS after each command
shopt -s checkwinsize

# Extended pattern matching: !(x), ?(x), +(x), @(x), *(x)
shopt -s extglob

# Case-insensitive globbing
shopt -s nocaseglob

# Include dotfiles in globbing and completion
shopt -s dotglob

# Bash 4+ options, macOS ships 3.2
if ((BASH_VERSINFO[0] >= 4)); then
  # cd into directory names typed as commands
  shopt -s autocd

  # Autocorrect minor typos in directory names
  shopt -s dirspell

  # Recursive globbing with **
  shopt -s globstar
fi

# Refuse to overwrite files on redirect, use >| to force
set -o noclobber

command -v mise >/dev/null 2>&1 && eval "$(mise activate bash)"

# Opt-in direnv module, for repos that ship an .envrc
command -v direnv >/dev/null 2>&1 && eval "$(direnv hook bash)"

# Untracked per-host overrides
if [ -f "$HOME/.bashrc.local" ]; then
  # shellcheck source=/dev/null
  . "$HOME/.bashrc.local"
fi
