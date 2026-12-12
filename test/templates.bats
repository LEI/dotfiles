#!/usr/bin/env bats
# Templates that probe an installed tool must render before the tool exists,
# since a first bootstrap applies the dotfiles before it installs the tools
# Runs against a scratch HOME and a PATH without rg

load helper

setup() {
	root="$BATS_TEST_DIRNAME/.."
	isolate_home
	mkdir -p "$BATS_TEST_TMPDIR/bin"
	ln -s "$(command -v mise)" "$BATS_TEST_TMPDIR/bin/mise"
	# mise is linked alone, so a mise shim or a package manager dir cannot bring rg back
	export PATH="$BATS_TEST_TMPDIR/bin:/usr/bin:/bin"
	command -v rg >/dev/null && skip "rg is in the system PATH"
	export MISE_CONFIG_DIR="$root"
	export MISE_DOTFILES_ROOT="$root/home"
	export MISE_TRUSTED_CONFIG_PATHS="$root"
	export MISE_YES=1
}

@test "ripgrep config renders without rg and drops only the version-gated option" {
	MISE_ENV=ripgrep run mise dot apply
	[ "$status" -eq 0 ]
	config="$HOME/.config/ripgrep/config"
	[ -f "$config" ]
	run grep --count -- '--hyperlink-format' "$config"
	[ "$output" = 0 ]
	grep --quiet -- '--smart-case' "$config"
}

@test "every module defines its check task" {
	for dir in "$root"/conf.d/*/; do
		name="$(basename "$dir")"
		case "$name" in *.local) continue ;; esac
		grep --quiet "^\[tasks.\"check:$name\"\]" "$dir"/mise.*.toml || {
			echo "module $name has no check:$name task" >&2
			return 1
		}
	done
}

# Opt-in modules use mise.<module>.toml, platform files mise.macos.toml or mise.linux.toml
@test "every module fragment is named after its module or a platform" {
	for file in "$root"/conf.d/*/mise.*.toml; do
		dir="$(basename "$(dirname "$file")")"
		name="${file##*/mise.}"
		name="${name%.toml}"
		case "$dir" in *.local) continue ;; esac
		case "$name" in "$dir" | "$dir".local | macos | linux) continue ;; esac
		echo "unexpected fragment name: $file" >&2
		return 1
	done
}

# A conf.d/<module>/mise.toml loads on every host and defeats the opt-in
@test "no module folder has an always-loaded mise.toml" {
	run compgen -G "$root/conf.d/*/mise.toml"
	[ "$status" -ne 0 ] || {
		echo "always-loaded fragment: $output" >&2
		return 1
	}
}

@test "dotfile records land in the scratch state, never the real one" {
	MISE_ENV=ripgrep run mise dot apply
	[ "$status" -eq 0 ]
	compgen -G "$BATS_TEST_TMPDIR/state/mise/dotfiles/targets/*" >/dev/null
}
