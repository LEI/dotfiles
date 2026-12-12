#!/bin/sh
# Render every dotfile template against a scratch home, fails on a Tera error
set -eu

# The checkout of this script, whatever the cwd
root="$(cd "$(dirname "$0")/.." && pwd)"
scratch="$(mktemp -d)"
trap 'rm -rf "$scratch"' EXIT

# Modules whose config declares a .tera source
modules=""
for f in "$root"/conf.d/*/mise.*.toml; do
	grep -q '\.tera' "$f" || continue
	m="${f##*/mise.}"
	m="${m%.toml}"
	# Platform files load through auto_env, not by name
	case "$m" in linux | macos) continue ;; esac
	modules="${modules:+$modules,}$m"
done

# From the scratch dir, so mise finds no config in the parent dirs of the checkout
# Drift and missing targets exit 0 and the output is dropped, so only a render error fails
# The scratch home holds no host state, so the checkout is trusted by path
cd "$scratch"
HOME="$scratch" \
	XDG_CACHE_HOME="$scratch/.cache" \
	XDG_CONFIG_HOME="$scratch/.config" \
	XDG_DATA_HOME="$scratch/.local/share" \
	XDG_STATE_HOME="$scratch/.local/state" \
	MISE_CONFIG_DIR="$root" \
	MISE_DOTFILES_ROOT="$root/home" \
	MISE_ENV="$modules" \
	MISE_TRUSTED_CONFIG_PATHS="$root" \
	mise dot diff >/dev/null
