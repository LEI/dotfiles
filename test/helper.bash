# Scratch HOME and XDG base dirs, so mise reads and writes no real state,
# config or cache: an inherited XDG_STATE_HOME would win over HOME
# Runs from the scratch dir, so mise finds no config in the parent dirs of the checkout
isolate_home() {
	cd "$BATS_TEST_TMPDIR" || return
	export HOME="$BATS_TEST_TMPDIR/home"
	export XDG_CACHE_HOME="$BATS_TEST_TMPDIR/cache"
	export XDG_CONFIG_HOME="$HOME/.config"
	export XDG_DATA_HOME="$BATS_TEST_TMPDIR/data"
	export XDG_STATE_HOME="$BATS_TEST_TMPDIR/state"
	unset MISE_CACHE_DIR MISE_DATA_DIR MISE_GLOBAL_CONFIG_FILE MISE_STATE_DIR
	mkdir -p "$HOME" "$XDG_STATE_HOME"
}
