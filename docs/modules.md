# Modules

- The repo root is the mise config dir: `mise bootstrap --adopt 'LEI/dotfiles?ref=next'` clones it to `~/.config/mise`.
- One module per tool: a folder `conf.d/<tool>/` holding `mise.<tool>.toml` and the dotfile sources it deploys, even with a single file, no mirror tree of the home directory.
- Linked sources are named after the target without its leading dot (`bashrc`, `curlrc`, `config.toml`), and the `[dotfiles]` entry is the string shorthand for a source, such as `"~/.config/bash/bashrc" = "bashrc"`.
- Templates keep the `.tera` extension and the `{ source = "config.tera", mode = "template" }` form, so a plain name is linked and a `.tera` name is rendered, and a wrong entry fails with "source does not exist" instead of deploying raw template text.
- Sources are relative to the module folder, never `../../` paths, and are never named `mise.toml` or `mise.*.toml`, which mise loads as config.
- A one-line task stays inline in its TOML, a task with logic becomes a script linted by shellcheck and shfmt, `scripts/<task>.sh` for a repo task.
- A `tasks/` directory at the root would be global on every host, so repo-only tasks live in `config.dev.toml` instead, see [development](development.md).
- The module file is `mise.<module>.toml`, never `mise.toml`: mise loads `conf.d/<module>/mise.<module>.toml` only under that env name, while a `mise.toml` loads on every host and defeats the opt-in, a bats test guards it.
- Private tools, such as a repo cloned over ssh, never go in a tracked file: put them in an untracked `mise.<module>.local.toml` in the module folder, which mise loads for the same env name and lets override it, on the machines with access only.
- `*.local.toml` is gitignored.
- `sh`, `bash` and `zsh` link their file to `~/.config/sh/profile`, `~/.config/bash/bashrc` and `~/.config/zsh/zshrc`, and append one guarded loader line to the real `~/.profile`, `~/.bashrc` and `~/.zshrc` (a `line` edit, appended so our settings override the distro defaults and later installer appends still win).
- The real host rc file is the per-host overlay: there is no `.local` rc, and mise never links over it.
- An external module repo, one kept outside the dotfiles, is cloned and linked from an untracked `conf.d/<name>/mise.<name>.local.toml`: a `[bootstrap.repos]` entry such as `"~/src/<host>/<owner>/<name>" = { url = "git@<host>:<owner>/<name>.git", optional = true }` clones it (with `optional = true` a failed clone warns and the run continues, see the mise docs for `bootstrap` repos), and a `[dotfiles]` entry such as `"~/.config/mise/conf.d/<name>.local" = { source = "~/src/<host>/<owner>/<name>/module" }` links its module folder (a directory symlink) as a conf.d fragment.
- A private repo needs a forge ssh key once per host: `gh auth login --git-protocol ssh` creates and uploads one for GitHub.
- For GitLab, `glab auth login --git-protocol ssh` sets the protocol, then `glab ssh-key add <key-file> --title <title>` uploads an existing public key.
- The fragment's env files then load per `MISE_ENV`, so the module is enabled by listing `<name>` in the `env` list like any other.
- The link lands inside the checkout, so name it `<name>.local`: gitignore covers `/conf.d/*.local` and `/conf.d/dotfiles-tracking.toml`, the rest of `conf.d/` is tracked.
- Each module carries a one-line `[tasks."check:<module>"]` smoke check in its own config file that reads the deployed config and fails on a bad one, so `mise run check` (the base config task that depends on `check:*`) runs the checks of the enabled modules only, and plain `mise bootstrap` ends with it through the `bootstrap` task.
- A package that needs no config is an inline module: one `[bootstrap.packages]` line in `config.toml` tagged `env = "<name>"`, enabled by listing `<name>` in `env` or in a set.
- An untagged entry there, such as `jq`, installs on every profile.
- `check:packages` fails the bootstrap when a declared package or tool is missing (`mise bootstrap packages status --missing` and `mise ls --missing`).
- `check:env` (`scripts/check-env.sh`) fails the bootstrap when a name of the resolved `env` list is none of: a `conf.d/<name>` or `conf.d/<name>.local` folder, a `conf.d/*/mise.<name>.toml` file, a platform name, a host trait or a tag in `[bootstrap.packages]`, since mise ignores unknown env names silently.
- The task passes the list with sets already expanded, so the script never parses `miserc.toml`.
- The check of a single-OS module (`iterm2`) passes without probing on the other OS, as its tool is limited by `os`.
- Scope: `system` holds host scope (root-owned files, sudo, host tools) in per-platform files, `macos` holds only user preferences.
- A platform file loads only on its platform, so it carries no `uname` guard and no `os` key.
- Windows: the repo is meant to skip cleanly there, untested on a real Windows host.
  POSIX-only dotfiles (`bashrc`, `profile`, `inputrc`, `zshrc`) use `variants = [{ os = "unix" }]`, and `[bootstrap.files]` entries use `os = "unix"`.
  A `line` edit takes no `variants` (mise warns and ignores the entry), so the bash and zsh loader lines are not limited to unix, and their guard makes them inert without the linked file.
  A `check:<module>` task with a POSIX `run` sets `run_windows`: a real version check where the tool is installed on Windows (`rg --version`), else `run_windows = []`, which makes mise skip the task.
- A host profile is only the `env` list of modules (mise exposes it as `MISE_ENV`), set in the untracked `miserc.local.toml` (see the `.example`).
- A module is a folder: `conf.d/<module>/mise.<module>.toml` is opt-in, it loads only when `<module>` is in `env`.
- `conf.d/<module>/mise.macos.toml` and `mise.linux.toml` load on that platform without being listed, as `miserc.toml` sets `auto_env = true` (mise loads them by default from 2027.6.0), and they also survive `-E <envs>`.
- Platform env names (`unix`, `macos`, `linux`, `windows`, `<os>-<arch>` such as `macos-arm64`) are reserved for those files, so opt-in modules never use them, and `auto_env` does not expand an `env_sets` entry of the same name.
- No other profile mechanism exists.
- `mise.dev.lock` locks the repo's own dev tooling (`MISE_ENV=dev`) and is committed.
- The global lock is per machine: `lockfile = true` in the base config writes `mise.lock` into the checkout, and it is gitignored.
- Sets: the module lists of `workstation` and `server` are in `miserc.toml`, which picks the default with no stored state: `workstation` on macOS or when a common desktop session file exists under `/usr/share/wayland-sessions` or `/usr/share/xsessions`, else `server`, so a container or a headless host defaults to `server`; Tera cannot list a directory and some base images ship those directories empty, hence the probe of named session files (gnome, plasma, sway, cinnamon, xfce, ubuntu), and a window manager with another session file needs `-E workstation`; and mise 2026.11.1 or later expands a set one level, so the local `env` replaces any shared one.
- Change the profile with `env = [...]` in `miserc.local.toml` or `-E <envs> --save-env` at bootstrap, for example `-E server`.
- Host traits: `miserc.toml` is a whole-file Tera template that appends `ostree` (`/run/ostree-booted`), `wsl`, `container` and `ci` to every set when the host has them, with no stored state.
- A trait is an env name: `conf.d/system/mise.<trait>.toml` loads on hosts that have it, and only `ostree` has a file so far, the others are harmless names that `check:env` accepts.
- A trait applies through a set, an explicit `-E` or local `env` list must name it.
- A Tera error in `miserc.toml` fails mise with an `Invalid TOML` error, since mise then reads the raw template text as TOML.

## Packages per system

Each module picks the installer per system with native mise keys, never a template.
- The system package manager installs system-level tools (shell, curl, git, vim), mise tools install user-space CLIs on Linux, such as `bat` (`brew:` on macOS, a mise tool with `os = ["linux"]`), while `ripgrep` is an unprefixed package like the others.
- Re-evaluate the installer for each new tool: brew on an ostree host, or another manager, when it is clearly preferred.
- An unprefixed `[bootstrap.packages]` key uses the system manager: brew on macOS, apt on Debian, Ubuntu and WSL2, dnf on Fedora Workstation.
- A key with a manager prefix and `os`, such as `"brew:topgrade" = { os = "macos" }`, pins one system, and `names = { apt = "...", dnf = "..." }` maps a package whose name differs.
- A tool that no system packages goes in `[tools]`, with `os = [...]` when one system gets it another way.
- An ostree host (Fedora Atomic) gets the `ostree` trait: mise detects ostree only inside its dnf backend, which refuses there unless `system_packages.ostree = "layer"`, so `conf.d/system/mise.ostree.toml` sets `system_packages.prefer = ["brew"]` and unprefixed packages go through brew (verified in a Fedora container, dnf on a plain host and brew once `/run/ostree-booted` exists).
- No tool may live in `conf.d/system/mise.ostree.toml`: mise cannot scope a tool to two envs at once (verified 2026-12-11 by experiment with mise 2026.12.2), so each module scopes its tool by `os`.
- mise has no distro or ostree filter on a package or a tool, so the host kind is selected through the env list, by a trait for what the host reports.
- Layer only what the base image cannot replace, such as zsh as a login shell: `MISE_SYSTEM_PACKAGES_OSTREE=layer mise bootstrap packages apply dnf:zsh`, then reboot.
- Sources, verified 2026-12-11: mise `docs/bootstrap/packages/index.md` (unprefixed keys, `os`, `names`, `prefer`), `docs/bootstrap/packages/dnf.md` (ostree) and `docs/dev-tools/index.md` (tool `os`) in https://github.com/jdx/mise, and an empty `prefer` skipping unprefixed keys checked with `mise bootstrap packages status` on mise 2026.12.2.

## Config formats

- Prefer a runtime check inside the config when its format has one, such as vim `exists()` or `has('patch-...')`.
- When the format has none (ripgrep, bat, tmux), render it at apply time with a `mode = "template"` Tera template that uses `exec()` to detect the installed version.
- A first apply renders templates before the tools install, so a version probe falls back to a version that drops only the gated option, the next apply adds it.
- Never drop an option to fit an old host.
- Never follow symlinks by default in search tools (`--follow`), since a home-dir walk enters linked trees.

## Existing targets

- A symlink entry never replaces a real file.
- Inspect with `mise dot apply --dry-run` and back up before `--force`.

## Testing policy

- Every module has a `check:<module>` task.
- Every script with branching logic gets a bats test against a scratch HOME, written RED first for a bug fix.
- Coverage is informational only, since kcov is Linux-only for sh.
- Anything that uses a paid service or acts remotely is opt-in by explicit name, never part of a default test task.

## Procedures

Verified in containers on 2026-12-11 with mise 2026.12.6.

### Remove a module

- Never just delete the module file or drop it from `env` first.
- Run `mise dot status` and fix any `differs`.
- Run `mise bootstrap unapply <module> --dry-run`, review, then run it again with `--yes`, never with `--force`.
- Then drop the module from `env` and delete its config.
- Packages stay installed.
- Never run `mise bootstrap packages prune` with brew, it also removes formulae installed by hand.
- An edited file makes the batch fail with "use --force".

### Rename a module

- Rename the `conf.d/<old>` folder and its `mise.<old>.toml` and the `env` entry together.
- Records match by target path, so the next apply is a no-op.

### First apply on a host with existing files

- Run `mise dot track <targets>`, then `mise dot apply --yes --force`, since a symlink entry never replaces a file even when it is tracked.
- `mise dot undo --yes` restores the originals.
- Run `mise dot untrack` once the new files are kept.
- Without tracking, template entries overwrite an unrecorded file silently and symlink entries refuse.
- `track` writes `conf.d/dotfiles-tracking.toml` into the repo, it is gitignored.
- A distro default `~/.profile`, `~/.bashrc` or `~/.zshrc` is not such a file: the loader line is appended to it in place, so it needs no tracking and no `--force`.
- A `~/.profile`, `~/.bashrc` or `~/.zshrc` that is a symlink into the repo (from an earlier bootstrap) is refused by the line edit: remove the link first, with `mise dot unapply ~/.profile ~/.bashrc ~/.zshrc` before pulling the change (deleting an entry leaves its link in place), or remove the links, then apply, which creates the file from the line.
  On a host that already pulled the change, the old link is no longer tracked, so remove the leftover symlink itself (`rm ~/.profile` removes only the link, check with `readlink` first that it points into `~/.config/mise`), then run `mise bootstrap` to append the loader line.

### Migrate an existing machine

For a host whose home is already managed, by hand or by another dotfiles tool.
- Preview first, nothing is written: `MISE_CONFIG_DIR=<checkout> MISE_TRUSTED_CONFIG_PATHS=<checkout> MISE_ENV=<modules>` with `mise dot diff`, `mise bootstrap plan` and `mise install --dry-run`.
- Stop the other tool from managing the targets of the modules being adopted, `~/.config/mise` included.
- Move an existing `~/.config/mise` aside with a dated name, since `--adopt` refuses one that is not a git checkout with an origin, and carry over its untracked files such as a `tools.toml`.
- Run `mise bootstrap --adopt 'LEI/dotfiles?ref=next'`, it stops at the first real file it would replace.
- The `git` module renders `~/.config/git/identity.local` with the user name from the `GIT_AUTHOR_NAME` var, asked by `mise bootstrap --prompt-vars` or set with `mise vars GIT_AUTHOR_NAME="Your Name"`, an unset var renders an empty file.
- Emails are never global (`useConfigOnly` makes git refuse to commit without one): write them by hand in the untracked per-directory files `~/.config/git/identity.github` and `~/.config/git/identity.work`, such as `[user]` with `email = you@example.com`, plus any signing setup.
- Apply overwrites a hand-edited `identity.local`, keep manual identity in those per-directory files.
- Start with the modules that only create files (`bat`, `curl`, `readline`, `ripgrep`, `wget`), then the ones that replace a file (`bash`, `git`, `sh`, `vim`, `zsh`).
- Before any `--force-dotfiles`: `mise dot track` every real file it would replace, such as `~/.config/git/config`, check `mise dot apply --dry-run --force`, and keep `mise dot undo --dry-run` as the list of what is restorable.
- Then `mise bootstrap --force-dotfiles` applies the dotfiles and runs the module smoke checks.
- `--force` on an untracked file replaces it with no backup.
- Never `mise bootstrap packages prune` or `mise dot apply --prune`.

### Bootstrap from a bundle

The [README quickstart](../README.md#quickstart) is the default flow.
This variant is for a host that cannot reach the remote, or has no GitHub auth, and also suits an ostree host.
- Install mise first, see the [official install docs](https://mise.jdx.dev/installing-mise.html), 2026.11.6 or later for the sets and per-manager package names.
- On a machine with the repo: `git bundle create dotfiles.bundle HEAD main`, `HEAD` is required for the clone to have a checked out branch.
- On the host, run the quickstart command with the bundle in place of `LEI/dotfiles`: `mise bootstrap --adopt <file.bundle>`.
- The clone's `origin` is the bundle file: `git -C ~/.config/mise remote set-url origin https://github.com/LEI/dotfiles.git`, a public fetch needs no auth.
- For a home managed another way, see [migrate an existing machine](#migrate-an-existing-machine), and [first apply on a host with existing files](#first-apply-on-a-host-with-existing-files) for the tracking details.
- On an ostree host, see [ostree host](#ostree-host).

### Ostree host

- The `ostree` trait is automatic through a set such as `server`, and an explicit module list names it too, such as `env = ["ostree", "bash", "bat", "curl", "git", "readline", "ripgrep", "sh"]`, adding `zsh` once it is layered.
- With `ostree`, system packages go through brew, and the `bat` module installs its tool with mise as on every Linux.
- Check `command -v git curl zsh vim` first: git and curl come with the image, zsh does not, so `check:zsh` fails until it is layered (see Packages per system), and vim may be only `vim-minimal`.
- Rehearse with a Fedora container and `touch /run/ostree-booted`, the file the trait and mise detect an ostree host by.

## Modules today

- `vim`: minimal plugin-free vimrc linked to `~/.config/vim/vimrc`, loaded by a line prepended to `~/.vimrc`, host overrides go in `~/.vimrc.local`.
- `ripgrep`: `rg` defaults (no `--follow`, no `--sort=path` which disables parallel search, no vendor glob since rg respects `.gitignore`) rendered from `conf.d/ripgrep/config.tera` (`--hyperlink-format` only for rg 14+) to `~/.config/ripgrep/config`, exported as `RIPGREP_CONFIG_PATH` by the sh profile when readable.
- `bat`: `bat` defaults rendered from `conf.d/bat/config.tera` (`--theme=auto:system` only on macOS) to `~/.config/bat/config`, the default path on Linux and macOS (since bat 0.10), so no `BAT_CONFIG_PATH`.
- `topgrade`: config rendered from `conf.d/topgrade/topgrade.toml.tera` (`pip3` disabled on Android, `waydroid` on Linux) to `~/.config/topgrade/topgrade.toml`, a whole file with no host section, uses the 18.x option names (`ask_retry`, `notify_end`, `self_update` in `disable`), the check greps for the config parse error since the breaking-changes prompt makes a tty-less run exit 1.
- `atuin`: opt-in shell history search, `~/.config/atuin/config.toml` linked from `conf.d/atuin/config.toml` (no sync, vim keymap, inline UI), `brew:atuin` on macOS and a mise tool on Linux, hooked by `.zshrc` only when `atuin` is on PATH, with `bind_up_arrow = false` in the config, so the shell keeps the up arrow; no bash hook since atuin needs bash-preexec or ble.sh there, which no module installs; in no env set.
- `direnv`: opt-in per-directory environments for repos that ship an `.envrc`, installed from the system package manager, hooked by `.zshrc` and `.bashrc` only when `direnv` is on PATH, after `mise activate`; no config file, no nix-direnv; in no env set.
- `starship`: shell prompt, `~/.config/starship.toml` linked from `conf.d/starship/starship.toml` (ASCII character symbols, no gcloud, shorter git branch, shpool session on Linux), `brew:starship` on macOS and the `github:starship/starship` mise tool on Linux since the aqua backend segfaults on arm, hooked after the other hooks by `.zshrc` and `.bashrc` only when `starship` is on PATH; in the `workstation` set only.
- `zoxide`: smarter `cd` through plain `z`, the `aqua:ajeetdsouza/zoxide` mise tool on every OS (the Ubuntu apt package is stale), hooked by `.zshrc` after compinit and by `.bashrc` after the other hooks, only when `zoxide` is on PATH; no config, no env var, default data dir; in the `workstation` set only.
- `sk`: opt-in skim fuzzy finder, tool only, `brew:sk` on macOS and the `aqua:skim-rs/skim` mise tool on Linux, no shell bindings; in no env set.
- `fnox`: opt-in secrets manager, the `github:jdx/fnox` mise tool and `~/.config/fnox/config.toml` linked from `conf.d/fnox/config.toml` with the `keychain` provider only (macOS Keychain, Linux Secret Service), in no env set.
  - The tracked repo holds no secret name and no ciphertext: the entries live in the untracked `~/.config/fnox/secrets.toml`, which fnox layers over the tracked global config when loaded with `--config` (an explicit path loads that file, its imports and the global config only).
  - Low-value secrets: `env = true` entries are exported by `.zshrc` and `.bashrc` only, not `.profile`, when `fnox`, `timeout` (or `gtimeout`) and the secrets file exist, with a 3 second limit, `--non-interactive` and stdin from `/dev/null`: `--non-interactive` does not stop a locked keychain from blocking `fnox`, so the limit does, and without either binary the hook is skipped, a missing secret prints one warning line on stderr and the shell starts without it.
  - Sensitive secrets: `env = "exec"` entries, never exported, loaded on demand with `fnox --config ~/.config/fnox/secrets.toml exec -- <command>`.
  - Headless hosts without a Secret Service declare an `age` provider in the secrets file, a provider there replaces the tracked one of the same name.
  - Store a value with `fnox --config ~/.config/fnox/secrets.toml set <NAME> --provider keychain`, `fnox remove` leaves the keychain item in place.
  - `check:fnox` runs `fnox --version` and `fnox check` (validates the config, resolves nothing without an `if_missing = "error"` secret, never prints a value), it passes with no secrets file.
- `sheldon`: opt-in zsh plugin manager, proof of concept, the `aqua:rossmacarthur/sheldon` mise tool on every OS (no brew, verified on arm macOS) and `~/.config/sheldon/plugins.toml` linked from `conf.d/sheldon/plugins.toml` with `zsh-autosuggestions` v0.7.1 and `zsh-syntax-highlighting` 0.8.0 pinned to tags, highlighting last as its install notes ask; hooked by `.zshrc` only when `sheldon` is on PATH, no bash hook; in no env set.
  - The first `sheldon source` clones the plugins when there is no lock, which needs the network at shell start: `check:sheldon` runs `sheldon lock`, so a bootstrap clones them once, and the shell start then only sources them.
  - Bump a plugin by editing its `tag`, then run `sheldon lock --update`.
- `readline`: `.inputrc` linked to `~/.inputrc` (readline has no XDG path, only `INPUTRC`), includes `/etc/inputrc` first and sets case-insensitive, list-on-first-Tab and symlinked-dir completion, no package since the system bash brings readline.
- `curl`: `.curlrc` linked to `~/.curlrc` (the XDG path needs `XDG_CONFIG_HOME` set and curl 7.73+), shows errors and caps the connect time, leaves redirects to each caller (`-L`) since a global location would change scripts that read the raw status code, no package since the system curl is present on every host.
- `wget`: `.wgetrc` linked to `~/.wgetrc`, where wget reads it unless `WGETRC` is set (the manual lists no XDG path), fewer tries and shorter connect and read timeouts, no package since the system wget is not guaranteed but is not installed by this module either.
- `go`: go with `go-global-update` as postinstall.
- `node`: node LTS with `@cspell/dict-fr-fr` and `neovim` as postinstall libraries, `pnpm` and `yarn` as `npm:` tools; no `npm_args = "--ignore-scripts=false"` is set anywhere, add it only for a tool that fails without its install script and note which.
- `bun`: bun.
- `python`: python (with `pynvim` as postinstall) and uv, CLIs are `pypi:` entries in the module of their purpose.
- Each `pypi:` module also declares `uv = "latest"`, which the pypi backend installs with, so it works without `python`; keep the same version as `python`, since the last loaded entry wins.
- `pipx:` is the older name of the `pypi:` backend.
- `code`: opt-in code analysis with `lizard` (`pypi:`) and `scc` (the `aqua:` backend, not in the mise registry), their config stays in each project, checked by `check:code`.
- `postgres`: `pg_activity` with the `psycopg` extra, and a psql startup file linked from `conf.d/postgres/psqlrc` to `~/.config/psql/psqlrc` (`\timing`, a larger `HISTSIZE`, unicode table lines), with `PSQLRC` and `PSQL_HISTORY` exported by `[env]` to the XDG config and state paths, `psql` itself comes from the projects.
  - psql expands `~` in both variables but does not create the history directory ([psql docs](https://www.postgresql.org/docs/current/app-psql.html), verified 2026-12-12), so `[bootstrap.directories]` creates `~/.local/state/psql`; a directory key is not templated, so a custom `XDG_STATE_HOME` needs its own `psql` directory.
  - `\timing` also prints `Time:` lines in `psql -c` output, use `-X` in scripts.
- `notebook`: terminal notebooks with `euporie` and `ipykernel` in its environment, so a local Python kernel works, checked by `check:notebook`.
- Never added: `mermaid-cli`, which needs a npm trust policy exclusion and pulls a full Chromium.
- `secrets`: `bitwarden-secrets-manager`.
- `iterm2`: `it2` on macOS.
- `rustdesk`: opt-in remote desktop, an inline module with `brew-cask:rustdesk` on macOS and `flatpak-user:com.rustdesk.RustDesk` on Linux, in no env set; the Flathub remote comes from the `system` module.
- `system`: host scope, root-owned files, sudo and host tools, in per-platform files that auto_env loads (`macos` holds only user preferences).
  On Linux, `mise.linux.toml` holds `systemctl-tui` and `recoverpy` (Linux only per its README, it reads raw block devices and needs sudo), checked by `check:system`, which also fails when `systemctl --user --failed --no-legend` lists a unit and skips that part without `systemctl` or a user manager (containers), plus `mise.ostree.toml` for the `ostree` trait.
  On macOS, `mise.macos.toml` enables Touch ID for sudo through `/etc/pam.d/sudo_local`, checked by `check:system`.
  `mise.linux.toml` also adds the user-scope Flathub remote in a `pre-packages` hook, skipped without `flatpak`, since mise never configures flatpak remotes.
  Both platform files define a `dns-flush` shell alias, a native `[shell_alias]` that only activated interactive shells see.
  Applying it replaces an existing `sudo_local`, so back it up first and keep a root shell open until `sudo -k; sudo true` works; deleting the file restores password-only sudo.
  `mise run system:backlight` turns the keyboard backlight on in root's preferences, which native mise never writes, with a single sudo process, from tasks only so a bootstrap never prompts for sudo, and it is unverified until applied once.
- `vm`: virtual machines, `aqua:openai/tart` on macOS and `github:openai/vetu` on Linux, which needs `/dev/kvm` and ships Linux amd64 and arm64 releases only; in the `workstation` set, not `server`.
  `lima` is the cross-platform alternative, left commented in the module to avoid overlap.
- `macos`: user defaults declared in `[bootstrap.settings.macos]`, loaded automatically on macOS through `mise.macos.toml`, with a first batch of Dock, Finder, keyboard and typing settings.
  mise applies them natively with `mise bootstrap macos defaults apply` and writes only what differs, but records no prior value, and `unapply` and removing a declaration leave the preference as is.
  Dock, Finder and SystemUIServer need a relaunch, opt in with the commented `post-defaults` hook.
- Tool modules are in no set, list them in `env` by name.
