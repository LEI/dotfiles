#!/bin/sh
# Fail when an enabled env name matches no module, config or platform name
# Usage: check-env.sh <config dir> [env name...]
# The task passes the resolved env list, sets are already expanded
set -eu
dir="$1"
shift
packages="$(mise config get --file "$dir/config.toml" bootstrap.packages)"

# Host traits come from the Tera block of miserc.toml and need no file
is_known() {
	case "$1" in
	unix | windows | macos | linux | macos-arm64 | macos-x64 | linux-arm64 | linux-x64 | windows-arm64 | windows-x64) return 0 ;;
	ci | container | ostree | wsl) return 0 ;;
	esac
	[ ! -d "$dir/conf.d/$1" ] || return 0
	[ ! -d "$dir/conf.d/$1.local" ] || return 0
	for file in "$dir"/conf.d/*/mise."$1".toml; do
		[ ! -e "$file" ] || return 0
	done
	printf '%s\n' "$packages" | grep -qF "\"$1\""
}

status=0
for name in "$@"; do
	is_known "$name" || {
		echo "check:env: no module, config or platform named '$name'" >&2
		status=1
	}
done
exit "$status"
