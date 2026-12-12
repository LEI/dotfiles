#!/bin/sh
# Fail when an enabled env name matches no module, set or reserved platform name
# Usage: check-env.sh <config dir>
set -eu
dir="$1"

# The untracked miserc.local.toml, when present, overrides miserc.toml
rcs="$dir/miserc.toml"
[ ! -f "$dir/miserc.local.toml" ] || rcs="$dir/miserc.local.toml $rcs"

# Names of a mise array, one per line
names() {
	tr -d '[]" ' | tr ',' '\n'
}

# Print a key of the first miserc file that defines it
rc_get() {
	for rc in $rcs; do
		value="$(mise config get --file "$rc" "$1" 2>/dev/null)" || continue
		[ -z "$value" ] || {
			printf '%s\n' "$value"
			return 0
		}
	done
	return 1
}

env="$(mise settings get env | names)"
# Only the miserc default applies when env is unset
[ -n "$env" ] || env="$(rc_get env | names)"
sets="$(for rc in $rcs; do mise config get --file "$rc" env_sets 2>/dev/null || :; done | cut -d' ' -f1)"
packages="$(mise config get --file "$dir/config.toml" bootstrap.packages)"

is_set() {
	printf '%s\n' "$sets" | grep -qxF "$1"
}

is_module() {
	case "$1" in
	unix | windows | macos | linux | macos-arm64 | macos-x64 | linux-arm64 | linux-x64 | windows-arm64 | windows-x64) return 0 ;;
	esac
	[ -d "$dir/conf.d/$1" ] || [ -d "$dir/conf.d/$1.local" ] && return 0
	printf '%s\n' "$packages" | grep -qF "\"$1\""
}

status=0
unknown() {
	echo "check:env: no module, set or platform named '$1'" >&2
	status=1
}

# A set expands one level, so its members must be modules
for set in $sets; do
	for member in $(rc_get "env_sets.$set" | names); do
		if is_set "$member"; then
			echo "check:env: '$member' in set '$set' is a set, sets do not nest" >&2
			status=1
		elif ! is_module "$member"; then
			unknown "$member"
		fi
	done
done

for name in $env; do
	is_set "$name" || is_module "$name" || unknown "$name"
done
exit "$status"
