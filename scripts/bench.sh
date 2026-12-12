#!/bin/sh
#MISE description="Time shell startup and mise activate with hyperfine"
#USAGE flag "--baseline" help="Add an empty scratch home to the same table"
# Time shell startup and `mise activate` with hyperfine, runs as plain sh without the flag
set -eu

out="${XDG_STATE_HOME:-$HOME/.local/state}/dotfiles/bench"
homes="$HOME"
if [ "${usage_baseline:-false}" = "true" ]; then
	scratch="$(mktemp -d)"
	trap 'rm -rf "$scratch"' EXIT
	# An absent .zshrc starts the zsh new user wizard, which exits non-zero
	touch "$scratch/.zshrc"
	homes="$HOME,$scratch"
fi

set --
for shell in sh bash zsh; do
	if ! command -v "$shell" >/dev/null 2>&1; then
		echo "skipping $shell: not installed" >&2
		continue
	fi
	# Interactive shells, but sh has no rc file under -i, so it runs as a login shell
	flags=-ic
	[ "$shell" = sh ] && flags=-lc
	set -- "$@" "env HOME={home} $shell $flags exit"
done
set -- "$@" "env HOME={home} mise activate bash"

mkdir -p "$out"
hyperfine -N --warmup 3 --runs 20 --parameter-list home "$homes" \
	--export-json "$out/$(date +%Y-%m-%d-%H%M%S).json" "$@"
