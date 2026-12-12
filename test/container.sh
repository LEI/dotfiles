#!/bin/sh
#USAGE flag "-e --engine <engine>" env="CONTAINER_ENGINE" default="docker" help="Container engine" {
#USAGE   choices "docker" "podman"
#USAGE }
#USAGE flag "--all-modules" env="ALL_MODULES" help="Enable every opt-in module except ostree and secrets, needs network"
#USAGE arg "[image]" default="docker.io/library/ubuntu:latest" help="Container image, ubuntu, fedora, archlinux or debian"
# Apply the repo in a throwaway container as a non-root user
# Usage: test/container.sh [-e|--engine docker|podman] [--all-modules] [image]
# Env: CONTAINER_ENGINE (default docker), ALL_MODULES (true or 1 enables every opt-in module)
# Runs as plain sh or as a mise task, the flags then come from the #USAGE headers
# Stdout carries only the final OK, everything else goes to stderr
# Exit codes: 0 success, 1 a test failed, 2 a usage error
# Platform modules (mise.linux.toml) load automatically through auto_env, macOS ones never
set -eu

fail() {
	echo "FAIL: $*" >&2
	exit 1
}

usage() {
	echo "Usage: ${0##*/} [-e|--engine docker|podman] [--all-modules] [image]" >&2
	exit 2
}

if [ "${1:-}" = "--inner" ]; then
	mode=inner
	all_modules="${ALL_MODULES:-false}"
else
	mode=outer
	engine="${usage_engine:-${CONTAINER_ENGINE:-docker}}"
	all_modules="${usage_all_modules:-${ALL_MODULES:-false}}"
	image="${usage_image:-}"
	given=""
	while [ "$#" -gt 0 ]; do
		case "$1" in
		-e | --engine)
			[ "$#" -ge 2 ] || usage
			engine="$2"
			shift 2
			;;
		--all-modules)
			all_modules=true
			shift
			;;
		-*) usage ;;
		*)
			[ -z "$given" ] || usage
			given=1
			image="$1"
			shift
			;;
		esac
	done
	image="${image:-docker.io/library/ubuntu:latest}"
	case "$engine" in docker | podman) ;; *) usage ;; esac
	case "$all_modules" in true | 1) all_modules=true ;; *) all_modules=false ;; esac
fi

if [ "$mode" = outer ]; then
	command -v "$engine" >/dev/null 2>&1 || usage
	repo="$(cd "$(dirname "$0")/.." && pwd)"
	# The committed HEAD travels as a bundle, a worktree checkout has no usable .git in the container
	bundles="$(mktemp -d)"
	trap 'rm -rf "$bundles"' EXIT
	branch="$(git -C "$repo" branch --show-current)"
	echo "bundling HEAD" >&2
	git -C "$repo" bundle create "$bundles/dotfiles.bundle" HEAD ${branch:+"$branch"} >&2 ||
		fail "git bundle"
	# mktemp makes the dir private to the host user, the container user has another uid on Linux engines
	chmod a+rX "$bundles"
	echo "running $image with $engine" >&2
	# Only the container is removed, images and volumes are never touched
	# No tty and no stdin, the engine output goes to stderr
	"$engine" run --rm \
		--volume "$repo:/repo:ro" \
		--volume "$bundles:/bundles:ro" \
		--env ALL_MODULES="$all_modules" \
		--user root \
		"$image" \
		sh /repo/test/container.sh --inner </dev/null >&2 || fail "container run in $image"
	echo "OK"
	exit
fi

if [ "$(id -u)" = 0 ]; then
	# Only what the mise installer and bootstrap need before mise runs
	# Packages the dotfiles declare (vim, zsh, jq) are left to bootstrap, so they are really tested
	# sudo lets bootstrap install the declared system packages as a regular user does
	# shellcheck source=/dev/null
	. /etc/os-release
	case "$ID" in
	fedora)
		dnf install --assumeyes --quiet ca-certificates curl git libatomic sudo util-linux
		;;
	arch)
		pacman --sync --refresh --noconfirm --quiet ca-certificates curl git sudo
		;;
	*)
		apt-get update --quiet
		apt-get install --yes --quiet ca-certificates curl git libatomic1 sudo
		;;
	esac
	# The distro skel, as a regular new user home
	useradd --create-home --shell /bin/sh tester
	echo 'tester ALL=(ALL) NOPASSWD:ALL' >/etc/sudoers.d/tester
	exec su tester -c "ALL_MODULES=$all_modules sh /repo/test/container.sh --inner"
fi

export HOME="${HOME:-/home/tester}"
export PATH="$HOME/.local/bin:$PATH"

# Ephemeral container, so the unverified curl installer is acceptable
curl --fail --silent --show-error --location https://mise.run | sh

# Modules come from the env list, a set from miserc.toml expands in it
export MISE_ENV=workstation,go,node,python,vim
if [ "$all_modules" = true ]; then
	MISE_ENV=
	for f in /repo/conf.d/*/mise.*.toml; do
		name="${f##*/mise.}"
		name="${name%.toml}"
		case "$name" in linux | macos | ostree | secrets | *.local) continue ;; esac
		MISE_ENV="${MISE_ENV:+$MISE_ENV,}$name"
	done
fi
export MISE_YES=1

# Adopt the bundle as a real host adopts the repo: the clone becomes the global
# config dir, ~/.config/mise, dotfiles only
mise bootstrap --adopt /bundles/dotfiles.bundle --only dotfiles

# Unprefixed packages come from apt, as on a real Debian host
mise bootstrap packages apply

# The targets of every enabled dotfiles entry, relative to the home
targets="$(mise dot status --json | jq --raw-output '.files[].target | ltrimstr("~/")')"
[ -n "$targets" ] || fail "no dotfiles entry is enabled"

snapshot() {
	for f in $targets; do
		stat --format '%n %i %Y %N' "$HOME/$f" || fail "missing $f"
	done
}

mise dot apply
first="$(snapshot)"

mise dot apply
second="$(snapshot)"
[ "$first" = "$second" ] || fail "second apply changed targets"
mise dot apply --dry-run

mise dot status --json |
	jq --raw-output --arg home "$HOME" '.files[] | select(.mode == "symlink") | "\(.target | ltrimstr("~/")) \(.source | sub("^~"; $home))"' |
	while read -r f source; do
		[ "$(readlink "$HOME/$f")" = "$source" ] || fail "$f does not point to $source"
	done
[ -d "$HOME/.config/mise/.git" ] || fail ".config/mise is not the adopted checkout"
# The linked curlrc must parse, an unknown option would make curl fail
curl --silent --show-error file:///etc/hostname >/dev/null || fail "curl rejects ~/.curlrc"

# Every enabled module's colocated smoke check must pass
mise install
mise run 'check:*' || fail "a module check failed"

# The platform file conf.d/sh/mise.linux.toml reaches both interactive shells
for shell in bash zsh; do
	"$shell" -i -c alias | grep -q 'xdg-open' || fail "$shell lacks the linux open alias"
done

# A login bash and an interactive zsh start without recursion and see the profile
command -v timeout >/dev/null 2>&1 || fail "timeout is missing"
timeout 20 bash -lic 'echo ok' | grep -q ok || fail "login bash did not start"
timeout 20 zsh -lic 'echo ok' | grep -q ok || fail "login zsh did not start"
timeout 20 bash -lic 'printenv PATH' | grep -q "$HOME/.local/bin" || fail "login bash lacks ~/.local/bin"

# Shell options and ls colors reach the interactive shells
bash -i -c 'shopt globstar' | grep -q 'on$' || fail "bash lacks globstar"
zsh -i -c 'setopt' | grep -q interactivecomments || fail "zsh lacks interactivecomments"
for shell in bash zsh; do
	# dircolors prints nothing for an unset or unknown TERM
	TERM=xterm "$shell" -i -c 'printenv LS_COLORS' | grep -q 'di=' || fail "$shell lacks LS_COLORS"
done

mise bootstrap unapply sh bash zsh --dry-run
# Dry run must leave links in place
[ -L "$HOME/.config/sh/profile" ] || fail "dry-run unapply removed the sh profile"

# The outer run prints the final OK on stdout
echo "inner checks passed" >&2
