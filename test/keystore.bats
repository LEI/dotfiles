setup() {
  # shellcheck source=test/common/setup.sh
  source test/common/setup.sh
  _common_setup

  # shellcheck source=test/common/helper.sh
  source test/common/helper.sh

  KEYSTORE=home/dot_local/bin/executable_keystore
}

# bats file_tags=keystore,type:unit

# Stub uname so the OS branch under test is deterministic on any host.
# Darwin exercises the security path, anything else the secret-tool path.
stub_os() {
  stub uname "-s : echo ${1:-Linux}"
}

# arg parsing and usage

@test "usage: help flag prints usage and succeeds" {
  run_script "$KEYSTORE" --help
  assert_success
  assert_stderr_line --partial "usage:"
}

@test "usage: unknown subcommand fails with usage" {
  stub_os Linux
  run_script "$KEYSTORE" bogus
  assert_failure
  assert_stderr_line --partial "unknown subcommand: bogus"
  unstub uname 2>/dev/null || true
}

# OS detection and backend absence

# Point the backend name at a guaranteed-absent command so command -v fails
# deterministically on any host, without touching PATH (which would break the
# bats harness) or depending on whether the real backend is installed.
@test "get: errors when no backend binary is available on Linux" {
  stub_os Linux
  KEYSTORE_SECRET_TOOL=keystore-absent-backend run_script "$KEYSTORE" get svc acct
  assert_failure
  assert_stderr_line --partial "keystore-absent-backend not found"
  unstub uname 2>/dev/null || true
}

@test "get: errors when no backend binary is available on Darwin" {
  stub_os Darwin
  KEYSTORE_SECURITY=keystore-absent-backend run_script "$KEYSTORE" get svc acct
  assert_failure
  assert_stderr_line --partial "keystore-absent-backend not found"
  unstub uname 2>/dev/null || true
}

# get, fail-closed

@test "get: prints the secret on Linux and passes lookup attributes" {
  stub_os Linux
  stub secret-tool "lookup service svc account acct : echo topsecret"
  run_script "$KEYSTORE" get svc acct
  assert_success
  assert_output "topsecret"
  unstub secret-tool
  unstub uname 2>/dev/null || true
}

@test "get: prints the secret on Darwin" {
  stub_os Darwin
  stub security "find-generic-password -s svc -a acct -w : echo topsecret"
  run_script "$KEYSTORE" get svc acct
  assert_success
  assert_output "topsecret"
  unstub security
  unstub uname 2>/dev/null || true
}

@test "get: fail-closed on empty stored value, no stdout" {
  stub_os Linux
  # backend exits 0 but returns nothing: must not be treated as success
  stub secret-tool "lookup service svc account acct : true"
  run_script "$KEYSTORE" get svc acct
  assert_failure
  refute_output
  assert_stderr_line --partial "no secret for svc/acct"
  unstub secret-tool
  unstub uname 2>/dev/null || true
}

@test "get: fail-closed on backend error, no stdout" {
  stub_os Linux
  stub secret-tool "lookup service svc account acct : exit 1"
  run_script "$KEYSTORE" get svc acct
  assert_failure
  refute_output
  unstub secret-tool
  unstub uname 2>/dev/null || true
}

# set, stdin-only

@test "set: reads value from stdin and stores on Linux" {
  stub_os Linux
  # secret-tool store consumes the value from stdin; capture argv to confirm the
  # lookup attributes and that the value is not on keystore's argv
  stub secret-tool "* : echo \"\$@\" >\"$BATS_TEST_TMPDIR/argv\"; cat >/dev/null"
  run bash -c ". test/common/helper.sh; printf %s hunter2 | run_src '$PWD/$KEYSTORE' set svc acct" 3>&-
  assert_success
  run cat "$BATS_TEST_TMPDIR/argv"
  assert_output --partial "service svc account acct"
  refute_output --partial "hunter2"
  unstub secret-tool
  unstub uname 2>/dev/null || true
}

# The value is read from stdin, never from keystore's own argv, so it never
# leaks through the user's shell history or a ps of keystore. security itself
# still needs -w <value> on its argv (a brief ps window on the security
# subprocess), a documented backend limitation the wrapper cannot avoid.
@test "set: reads value from stdin and stores on Darwin" {
  stub_os Darwin
  stub security "* : echo \"\$@\" >\"$BATS_TEST_TMPDIR/argv\""
  run bash -c ". test/common/helper.sh; printf %s hunter2 | run_src '$PWD/$KEYSTORE' set svc acct" 3>&-
  assert_success
  run cat "$BATS_TEST_TMPDIR/argv"
  assert_output --partial "-s svc -a acct"
  unstub security
  unstub uname 2>/dev/null || true
}

@test "set: missing account fails with usage" {
  stub_os Linux
  run_script "$KEYSTORE" set svc
  assert_failure
  assert_stderr_line --partial "usage:"
  unstub uname 2>/dev/null || true
}

# --login annotation, not part of the lookup key

@test "set: --login sets the darwin comment, not the lookup key" {
  stub_os Darwin
  stub security "* : echo \"\$@\" >\"$BATS_TEST_TMPDIR/argv\""
  run bash -c ". test/common/helper.sh; printf %s hunter2 | run_src '$PWD/$KEYSTORE' set svc acct --login alice" 3>&-
  assert_success
  run cat "$BATS_TEST_TMPDIR/argv"
  # -s/-a remain the lookup key; -j carries the login as a comment only
  assert_output --partial "-s svc -a acct"
  assert_output --partial "-j alice"
  unstub security
  unstub uname 2>/dev/null || true
}

@test "set: --login sets the libsecret label, not the lookup attributes" {
  stub_os Linux
  stub secret-tool "* : echo \"\$@\" >\"$BATS_TEST_TMPDIR/argv\"; cat >/dev/null"
  run bash -c ". test/common/helper.sh; printf %s hunter2 | run_src '$PWD/$KEYSTORE' set svc acct --login alice" 3>&-
  assert_success
  run cat "$BATS_TEST_TMPDIR/argv"
  assert_output --partial "--label=alice"
  # lookup attributes stay service/account, the label is display-only
  assert_output --partial "service svc account acct"
  unstub secret-tool
  unstub uname 2>/dev/null || true
}

@test "set: rejects an unknown flag" {
  stub_os Linux
  run_script "$KEYSTORE" set svc acct --bogus
  assert_failure
  assert_stderr_line --partial "unknown flag"
  unstub uname 2>/dev/null || true
}

# has, silent guard

@test "has: exit 0 when present, no output" {
  stub_os Linux
  stub secret-tool "lookup service svc account acct : echo topsecret"
  run_script "$KEYSTORE" has svc acct
  assert_success
  refute_output
  unstub secret-tool
  unstub uname 2>/dev/null || true
}

@test "has: exit 1 when absent, no output" {
  stub_os Linux
  stub secret-tool "lookup service svc account acct : true"
  run_script "$KEYSTORE" has svc acct
  assert_failure
  refute_output
  unstub secret-tool
  unstub uname 2>/dev/null || true
}

# delete

@test "delete: removes on Linux and tolerates a missing item" {
  stub_os Linux
  stub secret-tool "clear service svc account acct : exit 1"
  run_script "$KEYSTORE" delete svc acct
  assert_success
  unstub secret-tool
  unstub uname 2>/dev/null || true
}

@test "delete: removes on Darwin" {
  stub_os Darwin
  stub security "delete-generic-password -s svc -a acct : true"
  run_script "$KEYSTORE" delete svc acct
  assert_success
  unstub security
  unstub uname 2>/dev/null || true
}

# export, fail-closed and eval-safe

@test "export: prints export VAR=value when the secret is present" {
  stub_os Linux
  stub secret-tool "lookup service svc account acct : echo topsecret"
  run_script "$KEYSTORE" export FOO svc acct
  assert_success
  assert_output "export FOO='topsecret'"
  unstub secret-tool
  unstub uname 2>/dev/null || true
}

@test "export: prints nothing when the secret is absent" {
  stub_os Linux
  stub secret-tool "lookup service svc account acct : true"
  run_script "$KEYSTORE" export FOO svc acct
  assert_success
  refute_output
  unstub secret-tool
  unstub uname 2>/dev/null || true
}

@test "export: single-quote in value is escaped so eval is safe" {
  stub_os Linux
  stub secret-tool "lookup service svc account acct : printf '%s\\n' \"a'b\""
  run bash -c ". test/common/helper.sh; eval \"\$(run_src '$PWD/$KEYSTORE' export FOO svc acct)\"; printf %s \"\$FOO\"" 3>&-
  assert_success
  assert_output "a'b"
  unstub secret-tool
  unstub uname 2>/dev/null || true
}

# init, status, audit: preserved contract (secrets.d scan)

# Point XDG_CONFIG_HOME at a per-test secrets.d and write one conf. SC2030/SC2031
# are inherent to bats: each @test is a subshell, so the export is local by
# design and the warning does not apply, matching lib.bats' convention
write_conf() {
  # shellcheck disable=SC2030,SC2031
  export XDG_CONFIG_HOME="$BATS_TEST_TMPDIR/config"
  mkdir -p "$XDG_CONFIG_HOME/secrets.d"
  cat >"$XDG_CONFIG_HOME/secrets.d/$1"
}

setup_secrets_dir() {
  write_conf sample.conf <<'EOF'
FOO_API_KEY=$(keystore_get svc acct)
EOF
}

@test "status: reports present for a stored scanned secret" {
  setup_secrets_dir
  stub_os Linux
  stub secret-tool "lookup service svc account acct : echo topsecret"
  run_script "$KEYSTORE" status
  assert_success
  assert_output --partial "svc/acct	present"
  unstub secret-tool
  unstub uname 2>/dev/null || true
}

@test "status: reports MISSING for an unstored scanned secret" {
  setup_secrets_dir
  stub_os Linux
  stub secret-tool "lookup service svc account acct : true"
  run_script "$KEYSTORE" status
  assert_success
  assert_output --partial "svc/acct	MISSING"
  unstub secret-tool
  unstub uname 2>/dev/null || true
}

@test "audit: clean confs succeed with no output" {
  setup_secrets_dir
  stub_os Linux
  run_script "$KEYSTORE" audit
  assert_success
  refute_output
  unstub uname 2>/dev/null || true
}

@test "audit: flags a plaintext secret literal and fails" {
  write_conf leak.conf <<'EOF'
BAD_API_KEY=plaintext-literal
EOF
  stub_os Linux
  run_script "$KEYSTORE" audit
  assert_failure
  assert_output --partial "BAD_API_KEY"
  unstub uname 2>/dev/null || true
}

# scan_secrets discovers the CLI forms (space-separated), not only the
# sourced-lib forms (underscore), so migrated confs stay covered by status

@test "status: discovers the CLI 'keystore get' form" {
  write_conf cli.conf <<'EOF'
CLI_API_KEY=$(keystore get clisvc cliacct)
EOF
  stub_os Linux
  stub secret-tool "lookup service clisvc account cliacct : true"
  run_script "$KEYSTORE" status
  assert_success
  assert_output --partial "clisvc/cliacct	MISSING"
  unstub secret-tool
  unstub uname 2>/dev/null || true
}

@test "status: discovers the CLI 'keystore export' form" {
  write_conf cli.conf <<'EOF'
eval "$(keystore export CLI_API_KEY expsvc expacct)"
EOF
  stub_os Linux
  stub secret-tool "lookup service expsvc account expacct : echo topsecret"
  run_script "$KEYSTORE" status
  assert_success
  assert_output --partial "expsvc/expacct	present"
  unstub secret-tool
  unstub uname 2>/dev/null || true
}
