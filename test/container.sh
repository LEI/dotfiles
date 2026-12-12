#!/bin/sh
# Apply the repo in a throwaway container as a non-root user
# Usage: test/container.sh [image]
# Env: CONTAINER_ENGINE (default docker, podman works too)
# MODULES_TEST=all enables every opt-in module except ostree, dev and secrets, needs network
# Platform modules (mise.linux.toml) load automatically through auto_env, macOS ones never
set -eu
modules="${MODULES_TEST:-0}"

if [ "${1:-}" = "--inner" ]; then
	shift
	mode=inner
else
	mode=outer
fi

if [ "$mode" = outer ]; then
	engine="${CONTAINER_ENGINE:-docker}"
	image="${1:-docker.io/library/debian:stable-slim}"
	repo="$(cd "$(dirname "$0")/.." && pwd)"
	# The committed HEAD travels as a bundle, a worktree checkout has no usable .git in the container
	bundles="$(mktemp -d)"
	trap 'rm -rf "$bundles"' EXIT
	branch="$(git -C "$repo" branch --show-current)"
	git -C "$repo" bundle create "$bundles/dotfiles.bundle" HEAD ${branch:+"$branch"}
	# Only the container is removed, images and volumes are never touched
	"$engine" run --rm \
		--volume "$repo:/repo:ro" \
		--volume "$bundles:/bundles:ro" \
		--env MODULES_TEST="$modules" \
		--user root \
		"$image" \
		sh /repo/test/container.sh --inner
	exit
fi

fail() {
	echo "FAIL: $*" >&2
	exit 1
}

if [ "$(id -u)" = 0 ]; then
	apt-get update --quiet
	# No bat, jq or ripgrep: bootstrap installs them, bat as a mise tool and the others with apt
	# sudo lets bootstrap install the declared system packages as a regular user does
	apt-get install --yes --quiet ca-certificates curl git libatomic1 sudo vim wget zsh
	# Empty skel: test the clean path, distro default dotfiles would block symlinks
	useradd --create-home --skel /var/empty --shell /bin/sh tester
	echo 'tester ALL=(ALL) NOPASSWD:ALL' >/etc/sudoers.d/tester
	exec su tester -c "MODULES_TEST=$modules sh /repo/test/container.sh --inner"
fi

export HOME="${HOME:-/home/tester}"
export PATH="$HOME/.local/bin:$PATH"

# Ephemeral container, so the unverified curl installer is acceptable
curl --fail --silent --show-error --location https://mise.run | sh

# Modules come from the env list, a set from miserc.toml expands in it
export MISE_ENV=workstation,go,node,python,vim
if [ "$modules" = all ]; then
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
case "$(mise which bat)" in "$HOME"/.local/share/mise/*) ;; *) fail "bat is not a mise tool" ;; esac
case "$(command -v rg)" in /usr/bin/*) ;; *) fail "rg is not an apt package" ;; esac

# The platform file conf.d/sh/mise.linux.toml reaches both interactive shells
for shell in bash zsh; do
	"$shell" -i -c alias | grep -q 'xdg-open' || fail "$shell lacks the linux open alias"
done

# Shell options and ls colors reach the interactive shells
bash -i -c 'shopt globstar' | grep -q 'on$' || fail "bash lacks globstar"
zsh -i -c 'setopt' | grep -q interactivecomments || fail "zsh lacks interactivecomments"
for shell in bash zsh; do
	# dircolors prints nothing for an unset or unknown TERM
	TERM=xterm "$shell" -i -c 'printenv LS_COLORS' | grep -q 'di=' || fail "$shell lacks LS_COLORS"
done

mise bootstrap unapply sh bash zsh --dry-run
# Dry run must leave links in place
[ -L "$HOME/.profile" ] || fail "dry-run unapply removed .profile"

echo "OK"
