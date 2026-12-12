# Dotfiles

Mise-based dotfiles in mise's native bootstrap layout: the repo root is the global mise config dir, where the base `config.toml` always loads and each `conf.d/<name>/` folder is a module (`mise.<name>.toml` is opt-in through the env list, `mise.macos.toml` and `mise.linux.toml` load per platform), holding the dotfile sources it deploys.

## Quickstart

[Install mise](https://mise.jdx.dev/installing-mise.html) 2026.11.6 or later first, for example on a host without it:

```sh
curl -fsSL https://mise.run | sh
```

Then adopt the `next` branch:

```sh
mise bootstrap --adopt 'LEI/dotfiles?ref=next' --prompt-vars
```

Non-interactively, pass the answers instead: `GIT_AUTHOR_NAME="Your Name" mise bootstrap --adopt 'LEI/dotfiles?ref=next'`, or save one later with `mise vars GIT_AUTHOR_NAME="Your Name"`.

Drop `?ref=next` once `next` becomes `main`.

It clones the repo into `~/.config/mise`, installs the tools, applies the dotfiles and runs the `bootstrap` task, the module smoke checks.
Run `mise bootstrap --update` to pull the changes and apply them, a plain `mise bootstrap` keeps the checkout at its current commit.

The sets `workstation` and `server` are in `miserc.toml`, which selects `workstation` by default on macOS or when a desktop session file is installed and `server` otherwise, `server` leaves out the `starship` and `vm` modules among others.
For another set, such as `server`, or a list of modules, add `-E <envs> --save-env`: it writes the choice to the untracked `~/.config/mise/miserc.local.toml`.
Host traits such as `ostree` are detected on each run and added to every set, see [docs/modules.md](docs/modules.md#modules).

It stops when `~/.config/mise` already exists and is not a checkout of the repo, or when a target such as `~/.config/git/config` is a real file.
The `~/.profile`, `~/.bashrc` and `~/.zshrc` files are never replaced: a loader line is appended to them.
To migrate a home that is already managed, or to start without GitHub access, see [docs/modules.md](docs/modules.md#procedures).

See [docs/modules.md](docs/modules.md) for conventions and the module list, and [docs/development.md](docs/development.md) for working on the repo.

## Tasks

The repo tasks (`lint`, `lint:templates`, `test`, `test:bats`, `test:container`, `bench`) load only with `MISE_ENV=dev`, see [docs/development.md](docs/development.md).
`check:<module>` tasks are the host smoke checks of the enabled modules, run by `mise run check`.
