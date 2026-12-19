# MyFlec - Agent Context

MyFlec is a modular collection of shell (Bash) configuration for Linux: bash
modules loaded by a small loader, plus native Git and SSH include mechanisms.
This file is the durable, agent-facing context.

## Project structure

- `.bashrc.d/` : bash modules, loaded by `.bashrc.d/loader` (the loader).
  - Core modules are prefixed with `_` and load first, alphabetically.
  - Tool modules load next, alphabetically, `blesh.bash` (ble.sh) first.
  - `_myflec.bash` provides the `myflec` command, the single user-facing
    entry point: `status`, `version`, `reload [--full]`, `enable|disable <module>...`,
    `deploy`, `update`, `uninstall`, and the backup
    commands `init`, `add`, `rm`, `submodule [add|update]`, `backup`, `restore`, `sync`, `changes`,
    `files`, `remote [add|rm]`, plus `keys-backup` and `keys-restore`
    (`_keysbackup.bash`, age-encrypted archive of `~/.ssh`). Its bash
    completion (`_myflec_complete`) reads the subcommands from
    `_myflec_help`: document every new command there (`tests/completion.bats`).
    `myflec doctor` is read-only, it never changes a file; deploy and doctor
    share the identity checks (`_myflec_identity_checks`, `tests/doctor.bats`).
  - The loader is invoked from `~/.bashrc` via the `profile` snippet.
- `.bash_aliases` : native Debian/Ubuntu mechanism, sourced by the default
  `.bashrc`. Kept on purpose, separate from `.bashrc.d/`. Do not consolidate.
- `.gitconfig` + `.gitconfig.d/` : identities selected by repo path via
  `includeIf "gitdir:..."`; shared aliases/colors/config via `include`.
- `.ssh/config` + `.ssh/config.d/` : per-context host configuration; `Include`
  brings in `config.d/*`. Git forge identities use host aliases
  (`github.com-work`, `gitlab.com-work`) so the SSH `User` is always `git`.

## Documentation principle

Section order: **Purpose** (what it does) -> **Usage** (how to use it) ->
**Internals** (guards, load order, docker image details) last, not first.

## Conventions

- All code, comments, and documentation in English.
- Every optional tool must be guarded with `_myflec_has <tool>` (defined by
  the loader) so the shell degrades gracefully when the tool is absent.
  Exception: `.bash_aliases`, sourced before the loader, uses `command -v`.
- Apply DRY, reuse the shared helpers instead of copying their logic:
  - `setup_tool_path` (`_functions.bash`) for every PATH edit;
  - `_myflec_docker_fallback <tool> <image> [--socket] [--config <dir>]`
    (`_functions.bash`) for zero-install tools;
  - `_myflec_completion <tool> <args>` (`_functions.bash`) for every
    completion script a tool prints (cached, never run at each start);
  - `_myflec_modules` (loader) for module order, `_myflec_list_name`
    (loader) to read a line of the disabled list;
  - `_myflec_installed`, `_myflec_describe` and `_myflec_update_state`
    (`_myflec.bash`) for the installed version and whether a newer one
    exists (status, doctor, version, update, the startup notice);
  - `_myflec_path <var> config|cache|state [path]` (loader) for every
    MyFlec path under an XDG base dir (`_myflec_state_path`,
    `_myflec_backup_path` build on it); `_MYFLEC_HELPERS_ONLY=1 . loader`
    gives install.sh and `tests/helpers.bash` the loader's helpers alone;
  - `_dot_git` (`_dotfiles.bash`) for every call on the backup repo.
  Apply KISS and YAGNI: one module = one responsibility.
- No emoji in source files. Never commit secrets, private keys, or real host
  configs; use clearly generic placeholders.
- Container-run modules (zero-install tools): `_myflec_docker_fallback`
  (native binary first, else `<engine> run --rm` with `$PWD` on `/work`).
  Engine: docker when installed, else podman; `MYFLEC_CONTAINER_ENGINE`
  (`docker` or `podman`) forces one, and no other. Images are fully
  qualified (`docker.io/...`): podman never prompts for a registry. Any
  container that writes host files runs as the caller: docker
  `--user "$(id -u):$(id -g)"`, podman `--userns=keep-id` (with
  `--security-opt label=disable`: SELinux would block the mounts). A tool
  that drives the engine (`--socket`: ctop, dive, lazydocker) gets its API
  socket on `/var/run/docker.sock` instead of `$PWD`: docker's, through
  `--group-add "$(stat -c %g /var/run/docker.sock)"` when it runs as the
  caller, or the user's podman socket
  (`$XDG_RUNTIME_DIR/podman/podman.sock`), checked at each run with a
  hint (`systemctl --user enable --now podman.socket`). Persistent tool
  state (`--config <dir>`) goes under `${XDG_CONFIG_HOME:-$HOME/.config}/<tool>`.
  Pin major version tags when available (e.g. `:4`, `:v2`, `:1`).

## Do not break

- The loader (`.bashrc.d/loader`) and its core-then-tools alphabetical ordering
  (`blesh.bash` first among the tools).
- `_myflec_modules` (loader) is the single module list: it leaves out the
  tool modules named in `${XDG_CONFIG_HOME:-~/.config}/myflec/disabled`
  (`myflec disable`). Core modules always load, and `update` keeps a
  disabled module's file current (`tests/modules.bats`).
- The loader puts `~/bin` and `~/.local/bin` on PATH before the modules: a
  login shell runs `~/.bashrc` before `~/.profile` adds them
  (`tests/login-shell.bats`).
- `myflec reload` re-sources modules only; `myflec reload --full` re-sources
  the loader (PROMPT_COMMAND hooks may accumulate, a new shell is cleaner).
- Reload unsets only the aliases the modules define, measured against a
  snapshot taken before they load (`_myflec_track_aliases`), and puts back
  the definitions they replaced: aliases from `~/.bashrc`, `~/.bash_aliases`
  or typed in the shell must survive (`tests/reload.bats`).
- The `.bash_aliases` mechanism (do not fold it into `.bashrc.d/`).
- Existing per-directory git identity selection (`includeIf`).
- The host-alias SSH pattern: forge blocks in `.ssh/config` use `User git`
  and a personal key; extra identities get a `-<label>` host alias.
- Note: aliases are resolved at call time, so an alias may reference a function
  defined by a later-loaded module. Do not "fix" this by reordering blindly.
- The `dot` alias (`_dotfiles.bash`) must be conditional (`[ -d ~/.dotfiles ]`).
- Native `cat` must not be overridden by bat (use `catp` instead).
- `GIT_PAGER=delta` (`delta.bash`) must be set only when delta is installed.
- Hook order (PROMPT_COMMAND): fnox -> direnv (`fnox activate` and
  `direnv hook` both prepend themselves; direnv.bash loads first). Atuin uses the preexec
  mechanism (bash-preexec or ble.sh), not PROMPT_COMMAND directly. Do not
  conflate the two hook systems.
- ble.sh (`blesh.bash`) loads right after the core modules (the loader, not
  `_myflec_modules`), before the tool modules that hook into the line
  editor: atuin.bash then sees `BLE_VERSION` (ble.sh is its preexec
  provider, bash-preexec never stacks on it), fzf.bash takes ble.sh's own
  fzf integration (`ble-import -d integration/fzf-*`), starship (loader end)
  its hooks. ble.sh attaches at the first prompt (`--attach=prompt`), never
  during the loader; a reload never sources it twice (`BLE_VERSION`), and
  `myflec disable blesh` turns all of it off (`tests/blesh.bats`).
- fzf Ctrl-R vs atuin Ctrl-R: atuin keeps it. atuin.bash loads first, then
  fzf.bash sets an empty `FZF_CTRL_R_COMMAND` when atuin's widget
  (`__atuin_history`) exists, which fzf 0.66+ honours; an older fzf, and
  ble.sh's fzf integration, still bind Ctrl-R (`tests/fzf.bats`).
- `docker.bash` (Docker env and `d*` aliases) stays guarded by docker; the
  zero-install tools have their own modules and run on docker or podman.
  The docker commands they run stay as they were (`tests/podman.bats`).
- `assets/`, `tests/`, `mise.toml` and `CHANGELOG.md` are repo-only:
  whitelisted in `.gitignore` but excluded from rsync deployment
  (`myflec.exclude.lst`). A deployed `~/mise.toml` would apply to every
  directory under `$HOME`. `tests/deploy.bats` fails when a tracked file
  other than the modules, `.bash_aliases` and `.config/` would reach `$HOME`.
- `mise.toml` pins the dev tools (bats, age, shellcheck) for local runs and
  both CIs; `mise.toml.example` is the user template for their projects.
- `assets/demo.tape` is the single source of truth for the terminal demo GIF.
  Regenerate only via `vhs assets/demo.tape` or the CI workflow.

## SSH identity model

Two orthogonal axes:

- **Git identity**: directory-driven via `includeIf "gitdir:..."` in `.gitconfig`.
- **SSH key**: remote-URL-driven via host alias in `.ssh/config`.

Key naming convention: `<forge>_<label>_<type>`
(e.g. `github.com_perso_ed25519`, `gitlab.com_work_ed25519`).

Forges: `github.com`, `gitlab.com`.

### Advanced SSH patterns (documented in SSH.md)

- **Self-hosted forges**: `Host git.company.work` with `User git`, same as
  public forges but internal. Git identity via `includeIf` + repo path.
- **ProxyJump / bastion**: `ProxyJump bastion.company.work` in host stanzas
  to reach internal services through a single bastion.
- **Chained ProxyJump**: comma-separated in `ProxyJump` for multi-hop
  (laptop -> bastion -> swarm-manager -> deploy target).
- **Connection multiplexing**: `ControlMaster auto` + `ControlPersist 10m`
  reuses a single TCP connection for fast subsequent SSH sessions.
- **Wildcard hosts**: `Host *.company.work` applies common settings to a
  group; specific blocks before wildcards take precedence (first match wins).
- **Multiple keys (fallback)**: ed25519 primary, rsa4096 secondary listed in
  order; `IdentitiesOnly yes` prevents extra keys.
- **SOCKS proxy (dynamic forward)**: `DynamicForward 9050` tunnels all
  traffic through a bastion; start with `ssh -f -N socks5`.
- **Port forwarding**: `LocalForward 4443 app.internal.lab:443` exposes a
  remote port locally; start with `ssh -f -N tunnel-app`. Also supports `-f`,
  `-N`, `-o ServerAliveInterval=30`, `-o ExitOnForwardFailure=yes`.
- **SSH over 443**: `config.d/forges` routes github.com/gitlab.com through
  the official 443 endpoints (port 22 blocked on some networks); first-match
  wins, so it overrides `HostName`/`Port` of the `.ssh/config` forge blocks.

## Dotfiles deployment

Bare git repo at `$HOME/.dotfiles` with `--work-tree=$HOME`.
User-facing interface:
`myflec init|add|rm|submodule|backup|restore|sync|changes|files|remote|keys-backup|keys-restore`
(`_myflec.bash`), the only commands documented in README.
Module `_dotfiles.bash` is the implementation and provides:
- Alias `dot` (conditional on repo existence)
- Functions kept for compatibility (do not remove): `dotfiles-init`,
  `dotfiles-restore`, `dotfiles-list`, `dotfiles-status`, `dotfiles-backup`,
  `dotfiles-sync`, `dotfiles-addbackup`, `dotfiles-removebackup`,
  `dotfiles-remotes`. User-facing messages point to the `myflec` names.
- `myflec backup --init` is kept as a compatibility alias of `myflec init`.
- Dotfiles repo PRIVATE and DISTINCT from MyFlec (public).
- Multi-forge push via `git remote set-url --add --push origin <url>`.
- `.gitignore` whitelist mode (ignore all, allow specific paths).

## Deployment safety

The rsync deploy and the git backup touch LIVE `$HOME` state. Rules for
agents and humans:

- The procedure is `install.sh` or `myflec deploy [--yes]`: dry run against the real target
  with full unfiltered output, confirmation, `--backup --backup-dir` under
  `${XDG_STATE_HOME:-$HOME/.local/state}/myflec-backup/`, then functional
  checks (`ssh -G` forges resolve an existing IdentityFile, git identity set).
- Install goes through `install.sh` (curl | bash safe: all code in one
  function called on the last line; confirmations read /dev/tty), which
  runs `myflec deploy` and hooks `profile` into `~/.bashrc` once
  (`tests/install.bats`).
- `deploy` and `update` read a git repo: by default the online cache
  `${XDG_CACHE_HOME:-~/.cache}/myflec/repo` (bare, `--filter=blob:none`,
  refreshed from `MYFLEC_URL` or the mirrors in turn), or a local clone with
  `-C`/`MYFLEC_REPO` (update pulls it with `--ff-only`). Both deploy the
  committed state only (`git archive HEAD`) and record it as the base of the
  next update.
- Update notice (`_myflec_update_notice`, end of `_myflec.bash`): interactive
  shells only, once per shell (not on reload), never blocking. Startup only
  reads `$XDG_STATE_HOME/myflec/update-check`; a detached background job
  refreshes it at most once a day. Off with `MYFLEC_NO_UPDATE_CHECK`, `CI`
  or `MYFLEC_REPO`. It must never update anything by itself.
- Updates go through `myflec update`: only `~/.bashrc.d`. A live file is replaced or removed
  only when its blob is a version the repo shipped at that path (path
  history); otherwise it is kept and the new version written as
  `<file>.myflec-new`. Last installed commit: `$XDG_STATE_HOME/myflec/deployed`.
  Refuses to run while the user's backup repo holds unsaved, non-shipped
  changes under `.bashrc.d`, staged or not, from any directory
  (`tests/update.bats`).
- Uninstall goes through `myflec uninstall [-C repo] [--yes]`: dry run,
  confirmation, then a copy of everything it removes, and of `~/.bashrc`,
  under `${XDG_STATE_HOME:-~/.local/state}/myflec-backup/<date>-uninstall/`
  (never `/tmp`; a failed copy stops it before any change). It edits
  `~/.bashrc` only to delete the exact block install.sh appends
  (`_myflec_hook`, the `profile` file line for line: change them together,
  and keep the blocks of earlier installs recognized), and refuses when
  `~/.bashrc` sources the loader any other way. It removes named paths
  only: the files of `~/.bashrc.d` the repo shipped (path history, changed
  ones included), the `.myflec-new` files, the entries MyFlec writes in
  the cache and state dirs; the user's own modules stay. Never
  `~/.dotfiles`, `~/.ssh`, `~/.gitconfig*`, `~/.bash_aliases`, `~/.config`
  or the earlier backups (`tests/uninstall.bats`).
- Git backups go through `myflec init <url>...`, `myflec backup [msg]` and
  `myflec restore <url>` (thin facades over the `_dotfiles.bash` toolbox):
  bare repo at `~/.dotfiles`, work-tree `$HOME`, push to every configured
  remote, agnostic to submodules and to single/multiple remotes. A restored
  repo gets remote-tracking branches and an upstream, like an initialized
  one; restore copies the files it overwrites under
  `${XDG_STATE_HOME:-~/.local/state}/myflec-backup/<date>-restore/`, never
  `/tmp`, and stops if a copy fails (`tests/dotfiles.bats`).
- `myflec backup` runs gitleaks, when installed, on the lines the commit
  adds (never the removed ones) and stops before the commit on a finding
  (gitleaks `--exit-code 9`; any other failure only warns).
  `MYFLEC_NO_SECRET_SCAN=1` skips it (`tests/backup-scan.bats`).
- Template paths `.ssh/`, `.gitconfig`, `.gitconfig.d` MUST stay in
  `myflec.exclude.lst` (keep in sync): the repo versions are generic
  placeholders; deploying them over live credentials breaks SSH and resets
  git identity. Never remove that exclusion without user confirmation.
- Manual rsync only with a real-target dry run, full output review and
  `--backup`. Never filter the transfer output when auditing.

## Modern tooling policy

- **Container-run (zero-install)**: usable at first command via Docker or
  Podman, through `_myflec_docker_fallback`. Mount `$PWD` for file access.
  Limited to CWD. Ex: glow, yq, jq, mdq, ctop, lazydocker, dive, sherlock.
- **Native (recommended)**: installed via mise. Guard: `_myflec_has <tool>`.
  Ex: bat, ripgrep, fd, fzf, zoxide, lazygit, gh, glab, delta, atuin, direnv.
- **Native (obligatory)**: impossible in a container (hooks, shims).
  Ex: fzf (`eval "$(fzf --bash)"`), zoxide, direnv, atuin.
- **ble.sh**: README and the `blesh.bash` header (a one-line install) pin
  the same build MyFlec is tested with, nightly
  `20261031+1529427` by its SHA256 (`tests/blesh-pin.bats`), installed into
  `~/.local/share/blesh` (no `~/.bashrc` line: `blesh.bash` loads it). Its
  releases (0.3.4, 0.4.0-devel3, 2023) break the fzf integration. Move the
  pin only after testing a newer build (`tests/blesh.bats`, then a real
  shell: atuin, fzf, reload, `myflec disable blesh`).

## Validation commands

Run before proposing changes and again after. shellcheck and bats are the
versions pinned in `mise.toml` (`mise trust && mise install` once):

```bash
# Syntax check every module and shell file
for f in .bashrc.d/*.bash .bashrc.d/loader install.sh .bash_aliases profile; do
    bash -n "$f" || echo "SYNTAX: $f"
done

# Static analysis (follows source via -x, suppression in .shellcheckrc)
mise x -- shellcheck -x -s bash .bashrc.d/*.bash .bashrc.d/loader install.sh .bash_aliases profile

# Behavior tests (bats suite, sandbox $HOME from tests/helpers.bash).
# mise x puts the tools' own paths first: a shim breaks under that HOME
mise x -- bats --tap tests/

# YAML (CI, templates, tool configs)
yamllint -d '{extends: default, rules: {line-length: disable, document-start: disable, truthy: disable}}' \
    .github/workflows/*.yml .github/dependabot.yml .github/ISSUE_TEMPLATE/*.yml \
    .gitlab-ci.yml .pre-commit-config.yaml .config/lazygit/config.yml

# Smoke test (must exit 0)
HOME=$PWD bash -c '. .bashrc.d/loader'

# Smoke test with debug (must list all modules)
HOME=$PWD MYFLEC_DEBUG=1 bash -c '. .bashrc.d/loader'

# SSH: verify resolved config without connecting. A relative Include
# resolves against ~/.ssh: point it at the repo copies first.
sed "s|^Include config.d/\*|Include $PWD/.ssh/config.d/*|" .ssh/config >/tmp/ssh_config
ssh -F /tmp/ssh_config -G github.com
ssh -F /tmp/ssh_config -G github.com-work
ssh -F /tmp/ssh_config -G gitlab.com

# rsync deployment dry run (repo-only files must not appear), on the
# tracked files as deploy ships them: the working tree may hold untracked
# state (smoke-test HOME files, a wt/ worktree) that deploy never sees.
# Dummy target: checks exclusion rules only, NOT live parity. For a real
# deploy use `myflec deploy` (dry run, backup, post-checks).
src="$(mktemp -d)" && git checkout-index -a --prefix="$src/" &&
    rsync -avn --exclude-from 'myflec.exclude.lst' "$src/" /tmp/myflec-dryrun/
```

## Test coverage policy

Write a behavior test when a silent regression would cost more than ten
minutes to diagnose (environment wiring, the backup/restore contracts).
The bats suite lives in `tests/`; keep it running on every host the CI
supports (python3 is available on ubuntu-latest for socket fixtures).
`tests/helpers.bash` gives every test a sandbox `$HOME`, its own git
identity and the `_myflec_has` guard; fake a tool with a small script on
`PATH` that mimics the real one's interface (see the 2.x keychain and the
fnox fakes), never with a stub that accepts anything.

## Commits

Conventional Commits, English, one atomic commit per logical fix.
Format: `type(scope): description`. Types: feat, fix, docs, refactor, chore,
ci, test, style, perf. Scopes: module name or cross-cutting concern.
Examples:
- `fix(go): export GOPATH and GOBIN`
- `refactor(vim): detect vim subshell via VIMRUNTIME instead of ps`
- `docs(readme): add mermaid load-order graph`
- `feat: add mise and fnox modules with fallback support`

## Branching

- `main`: stable branch, always releasable.
- Topic branches: `feat/`, `fix/`, `docs/`, `chore/`.
- One atomic commit per logical change.

## Changelog

- Keep `CHANGELOG.md` up to date (Keep a Changelog format).
- `[Unreleased]` section accumulates changes for the next version.
- On release: move `[Unreleased]` to a dated section in a `chore(release)`
  pull request (`main` is squash-only), then tag `vX.Y.Z` on the merge
  commit, push the tag and `main` to every forge and publish the GitHub
  release with the CHANGELOG section as notes (CONTRIBUTING.md,
  "Release process").
- **Critical**: Ensure `CHANGELOG.md` sections are correctly split by version.
  The `[Unreleased]` section must be emptied, and each version section
  (`v0.4.1`, `v0.5.0`, etc.) must contain only its own changes.
- **Validation**: Before any release, run the validation commands and ensure
  `CHANGELOG.md` is properly formatted with no duplicate or mixed version
  sections.

## Demo assets

- `assets/demo.tape` is the VHS source for the terminal demo GIF.
- Regenerate: `vhs assets/demo.tape` from the repository root (requires
  vhs 2, ffmpeg, the Hack Nerd Font and the demo tools in the global mise
  config, as the workflow installs them; since v2, vhs needs neither ttyd
  nor Chrome). The tape installs MyFlec with `install.sh` into a
  throwaway HOME and works in a throwaway clone: it never touches your
  HOME or the checkout, apart from writing `assets/demo.gif`.
- Workflow `.github/workflows/demo.yml` regenerates it when a push to
  `main` changes `assets/demo.tape`, or on `workflow_dispatch` (any branch:
  it renders that branch's tape). It never pushes to `main` (ruleset
  `protect-main`): the `publish` job, the only one with write access
  (`contents`, `pull-requests`), force-pushes the GIF to `chore/demo-gif`
  and, for a run on `main`, opens the pull request unless one is open
  (the token reaches those two steps alone). That needs the repository
  setting "Allow GitHub Actions to create and approve pull requests";
  default workflow permissions stay read. Merging it stays the user's
  call. The `render` job runs the tools with a read-only token. Downloads
  stay pinned: mise through `jdx/mise-action` (commit SHA) at the version
  of `lint.yml`, vhs through mise,
  bash-preexec and the Hack Nerd Font by release and SHA256; the demo
  tools take their latest release, checked by mise. A pull request that
  changes `assets/demo.gif` alone runs no CI (`paths-ignore` in
  `lint.yml`): a push made with GITHUB_TOKEN to an open pull request
  leaves its runs waiting for a maintainer's approval, which only the
  user gives.
- `assets/demo.gif` and `assets/demo.tape` are repo-only (excluded from rsync
  deployment via `myflec.exclude.lst`).

A change is done only when the validation commands above pass.
