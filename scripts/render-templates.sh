#!/bin/sh
#USAGE flag "--home <dir>" help="Scratch home, kept after the run"
#USAGE flag "--env <list>" help="Comma separated modules, default every module with a .tera source"
#USAGE arg "[action]" default="diff" help="diff writes nothing, apply deploys into the scratch home" {
#USAGE   choices "apply" "diff"
#USAGE }
# Render the dotfile templates against a scratch home, a Tera error fails
# Usage: render-templates.sh [--home DIR] [--env LIST] [apply|diff]
# diff (default) writes nothing, apply deploys into the scratch home
# --home DIR uses DIR as the scratch home and never deletes it
# --env LIST selects the modules, a comma separated list, else every module that
# declares a .tera source, the caller's MISE_ENV is never read
set -eu

usage() {
	echo "Usage: ${0##*/} [--home DIR] [--env LIST] [apply|diff]" >&2
	exit 2
}

home=""
env_list=""
action="diff"
while [ "$#" -gt 0 ]; do
	case "$1" in
	--home)
		[ "$#" -ge 2 ] || usage
		home="$2"
		shift 2
		;;
	--env)
		[ "$#" -ge 2 ] || usage
		env_list="$2"
		shift 2
		;;
	apply | diff)
		action="$1"
		shift
		;;
	*) usage ;;
	esac
done

# The checkout of this script, whatever the cwd
root="$(cd "$(dirname "$0")/.." && pwd)"

if [ -n "$home" ]; then
	mkdir -p "$home"
	home="$(cd "$home" && pwd)"
else
	home="$(mktemp -d)"
	trap 'rm -rf "$home"' EXIT
fi

if [ -z "$env_list" ]; then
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
	env_list="$modules"
fi

# From the scratch home, so mise finds no config in the parent dirs of the checkout
# A scratch home holds no host state, so the checkout is trusted by path
# XDG variables inherited from the caller would win over HOME
cd "$home"
unset MISE_CACHE_DIR MISE_DATA_DIR MISE_GLOBAL_CONFIG_FILE MISE_STATE_DIR
export HOME="$home"
export XDG_CACHE_HOME="$home/.cache"
export XDG_CONFIG_HOME="$home/.config"
export XDG_DATA_HOME="$home/.local/share"
export XDG_STATE_HOME="$home/.local/state"
export MISE_CONFIG_DIR="$root"
export MISE_ENV="$env_list"
export MISE_TRUSTED_CONFIG_PATHS="$root"
[ "$action" = apply ] && export MISE_YES=1
mise dot "$action"
