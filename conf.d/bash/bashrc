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

# Opt-in starship module, the prompt, after the other shell hooks
command -v starship >/dev/null 2>&1 && eval "$(starship init bash)"

# Opt-in fnox module: low-value secrets from the untracked per-host file
# A time limit keeps a locked keychain from blocking the shell start, gtimeout is GNU timeout on macOS
fnox_timeout="$(command -v timeout || command -v gtimeout)"
if [ -n "$fnox_timeout" ] && command -v fnox >/dev/null 2>&1 &&
  [ -f ~/.config/fnox/secrets.toml ]; then
  eval "$("$fnox_timeout" 3 fnox --no-color --non-interactive --config ~/.config/fnox/secrets.toml export --format shell </dev/null)"
fi
unset fnox_timeout

# Untracked per-host overrides
if [ -f "$HOME/.bashrc.local" ]; then
  # shellcheck source=/dev/null
  . "$HOME/.bashrc.local"
fi
