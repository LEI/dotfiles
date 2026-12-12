# ~/.profile: POSIX login shell setup

export EDITOR="${EDITOR:-vi}"

case ":$PATH:" in
*":$HOME/.local/bin:"*) ;;
*) PATH="$HOME/.local/bin:$PATH" ;;
esac
export PATH

# Run last so brew leads: no HOMEBREW_PREFIX guard, shellenv is a no-op once
# brew leads PATH, so nested shells stay stable and path_helper is undone
# mise tools still lead after activate
for brew in /opt/homebrew/bin/brew /usr/local/bin/brew /home/linuxbrew/.linuxbrew/bin/brew; do
  if [ -x "$brew" ]; then
    eval "$("$brew" shellenv)"
    break
  fi
done
unset brew

# Keep secrets in memory out of core dumps
ulimit -c 0

# File type colors for completions, fd, tree, etc, g prefix is GNU coreutils on macOS
if command -v dircolors >/dev/null 2>&1; then
  eval "$(dircolors -b)"
elif command -v gdircolors >/dev/null 2>&1; then
  eval "$(gdircolors -b)"
fi

# ripgrep reads no config unless told; skip when the module is absent
if [ -r "${XDG_CONFIG_HOME:-$HOME/.config}/ripgrep/config" ]; then
  export RIPGREP_CONFIG_PATH="${XDG_CONFIG_HOME:-$HOME/.config}/ripgrep/config"
fi
