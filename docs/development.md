# Development

Working on the repo itself.
The layout and the module conventions are in [modules.md](modules.md), setup and enabling modules in the [README](../README.md).

## Tasks

- The checkout is the global config dir, so the dev tooling and the repo-only tasks (`lint`, `lint:templates`, `test`) are the `config.dev.toml` module, loaded with `MISE_ENV=dev`: without it they exist on no host.
- On a host adopted with `mise bootstrap --adopt`, add `dev` to the `env` list in `miserc.local.toml`, or prefix commands with `MISE_ENV=dev`, then `mise install` once.
- In a clone elsewhere, prefix commands with `MISE_CONFIG_DIR=$PWD MISE_ENV=dev` and run `mise trust` once.

## Modules

- A module is a folder under `conf.d/`: `mise.<module>.toml` is opt-in, enabled by listing the module in `env` or with `-E`, while `mise.macos.toml` and `mise.linux.toml` load on that platform through `auto_env` in `miserc.toml`.
- Check a change with `MISE_CONFIG_DIR=$PWD mise -C $PWD config ls`, adding `-E server` to confirm the platform files still load.

## Lint

- `mise run lint` runs `prek run --all-files` with `.pre-commit-config.yaml`: shellcheck and shfmt over the shell scripts, `detect-private-key` and gitleaks over the staged diff, `lint:templates`, and tombi against the SchemaStore schema of the mise configs.
- `mise run lint:templates` renders every template of the modules that declare a `.tera` source against a scratch home and fails on a Tera error.
- `scripts/render-templates.sh [--home DIR] [apply|diff]` owns that scratch isolation (home, XDG dirs, config dir, trust), `diff` is the default and `apply` deploys into the scratch home, kept when `--home DIR` names it; it honours a caller's `MISE_ENV`, so the task and the hook unset it, and the bats tests call it too.
- Run `prek install` once to also run them on commit.
- CI also scans the committed history: `prek run --stage manual --all-files gitleaks-history`.

## Bench

- `mise run bench` times interactive startup of sh, bash and zsh and `mise activate` against the current home with hyperfine, and exports the JSON to `$XDG_STATE_HOME/dotfiles/bench/`.
- `mise run bench --baseline` adds an empty scratch home to the same table, to compare the modules against none; the real home is only read.
- `scripts/bench.sh` is a file task: its `#USAGE` header declares the flag, and it still runs as plain `sh scripts/bench.sh` without it.
- CI runs `mise run bench` after the tests only to record the startup time, with no threshold and `continue-on-error`; a ceiling needs the variance measured on CI first.

## Applies

- During development, applies run only in containers with `test/container.sh`, never on the host.
- `test/container.sh` ends its apply with `mise run 'check:*'`, the module smoke checks (see [testing policy](modules.md#testing-policy)), and fails on any failing check.

## History

- Everything lands on `main` by fast-forward only, no merge commits.
- Use a branch or a worktree only for parallel work on the same files.
