#!/usr/bin/env bats
# Templates that probe an installed tool must render before the tool exists,
# since a first bootstrap applies the dotfiles before it installs the tools
# Runs scripts/render-templates.sh against a scratch home and a PATH without rg

setup() {
	root="$BATS_TEST_DIRNAME/.."
	render="$root/scripts/render-templates.sh"
	scratch_home="$BATS_TEST_TMPDIR/home"
	mkdir -p "$BATS_TEST_TMPDIR/bin"
	ln -s "$(command -v mise)" "$BATS_TEST_TMPDIR/bin/mise"
	# mise is linked alone, so a mise shim or a package manager dir cannot bring rg back
	export PATH="$BATS_TEST_TMPDIR/bin:/usr/bin:/bin"
	if command -v rg >/dev/null; then
		skip "rg is in the system PATH"
	fi
}

@test "ripgrep config renders without rg and drops only the version-gated option" {
	MISE_ENV=ripgrep run "$render" --home "$scratch_home" apply
	[ "$status" -eq 0 ]
	config="$scratch_home/.config/ripgrep/config"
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

# Opt-in modules use mise.<module>.toml, platform files mise.macos.toml or mise.linux.toml,
# and the system module holds the files of the host traits
@test "every module fragment is named after its module or a platform" {
	for file in "$root"/conf.d/*/mise.*.toml; do
		dir="$(basename "$(dirname "$file")")"
		name="${file##*/mise.}"
		name="${name%.toml}"
		case "$dir" in *.local) continue ;; esac
		case "$name" in "$dir" | "$dir".local | macos | linux) continue ;; esac
		[ "$dir:$name" != system:ostree ] || continue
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
	MISE_ENV=ripgrep run "$render" --home "$scratch_home" apply
	[ "$status" -eq 0 ]
	compgen -G "$scratch_home/.local/state/mise/dotfiles/targets/*" >/dev/null
}

# The host traits of miserc.toml are detected through Tera on every run
@test "miserc traits expand into the resolved env list" {
	# Dry run from an empty dir, with the checkout as the config dir
	cd "$BATS_TEST_TMPDIR"
	run env -u MISE_ENV -u CI HOME="$scratch_home" MISE_CONFIG_DIR="$root" mise run --dry-run check:env
	[ "$status" -eq 0 ]
	run grep --extended-regexp --quiet ' ci($|[^[:alnum:]_-])' <<<"$output"
	[ "$status" -ne 0 ]
	run env -u MISE_ENV CI=true HOME="$scratch_home" MISE_CONFIG_DIR="$root" mise run --dry-run check:env
	[ "$status" -eq 0 ]
	grep --extended-regexp --quiet ' ci($|[^[:alnum:]_-])' <<<"$output"
}

# A Tera error makes mise read the raw text as TOML: loud for a template tag in a value,
# silent only when the failing expression sits in a comment
@test "a broken miserc template fails loudly" {
	scratch="$BATS_TEST_TMPDIR/broken"
	mkdir -p "$scratch"
	: >"$scratch/config.toml"
	printf 'env = ["x"{{ undefined_name }}]\n' >"$scratch/miserc.toml"
	cd "$BATS_TEST_TMPDIR"
	HOME="$scratch_home" MISE_CONFIG_DIR="$scratch" run mise env
	[ "$status" -ne 0 ]
	[[ "$output" == *"Invalid TOML"* ]]
}
