# Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [0.9.1] - 2026-12-17

### Changed

- `myflec status`: a state summary replaces the bare module list - one
  line per concern (update, modules, aliases, agent, dotfiles,
  keysbackup), pluralized, in a wide label column. The loaded modules
  list moves behind `myflec status --modules`.
- ssh.bash: `_myflec_ssh_agent_state`, the read-only resolver used by
  the status agent line.
- README: the status output section and the keysbackup states.

## [0.9.0] - 2026-12-17

### Added

- ssh.bash: the SSH agent cascade - keep an already-exported
  `SSH_AUTH_SOCK` (platform agent), point shells at the systemd user
  socket when present, fall back to `keychain --eval --no-gui` when
  installed. The per-shell `eval ssh-agent` and the `.bash_logout` kill
  are gone: one shared agent per host, no kill on exit.
- SSH.md: the one-time install of the systemd user agent unit and the
  keychain note for hosts without systemd.
- tests/: a bats suite covering the agent cascade, run by a new CI job.

## [0.8.0] - 2026-11-21

### Added

- `myflec keys-backup` and `myflec keys-restore`: seal `~/.ssh` in a dated
  age archive (known_hosts, authorized_keys and control sockets excluded),
  commit and push it through the backup repo, and decrypt it back into
  `$HOME` on a new machine. Recipient and paths come from
  `~/.config/myflec/keys-backup.conf` (template:
  `keys-backup.conf.example`), overridable by environment. The age private
  key never enters the archive or the repo.

### Changed

- README badges: added Direnv and fnox (per-directory env and secrets loading).

## [0.7.0] - 2026-10-16

### Added

- Update notice: a new interactive shell prints one line when MyFlec has
  module changes you have not installed. It never blocks: the shell only
  reads a local file, a detached job checks online at most once a day.
  Off with `MYFLEC_NO_UPDATE_CHECK=1` (and when `CI` or `MYFLEC_REPO` is
  set)
- README: install (one line first), update, settings and uninstall
  sections
- `install.sh`: one-line install (`curl -fsSL .../install.sh | bash`) or
  from a clone (`bash install.sh -C <clone>`): runs `myflec deploy` and
  hooks the loader into `~/.bashrc` once
- `myflec deploy` and `myflec update` fetch MyFlec online by default (a
  blobless cache in `~/.cache/myflec/repo`, GitHub then GitLab and NotABug
  mirrors, or `MYFLEC_URL`); `-C <clone>` or `MYFLEC_REPO` keep using a
  local clone. `update` lists the commits since your version
- `myflec update [-C repo] [--yes]`: pulls the repo and updates
  `~/.bashrc.d` only. Modules you never changed are updated or removed,
  modules you changed are kept (new version saved as `<file>.myflec-new`),
  your own modules are never touched, replaced files are backed up. Refuses
  to run while your backup repo holds unsaved changes of yours
- `myflec add <path>...`, `myflec rm <path>...` (stop tracking, file
  kept on disk) and `myflec submodule add <url> <path> | update`: the
  backup workflow no longer needs raw `dot` commands.
  `myflec restore` now also restores submodules when the backup has a
  `.gitmodules`
- `myflec` is now the single entry point for backups: new subcommands
  `myflec init`, `myflec sync`, `myflec changes`, `myflec files` and
  `myflec remote [add|rm <url>]`, on top of `myflec backup` and
  `myflec restore`. The `dotfiles-*` functions and `myflec backup --init`
  remain available for compatibility; their hints now point to the
  `myflec` names
- `SSH.md`: SSH identity model and advanced SSH patterns, moved out of
  the README (repo-only, excluded from deployment)
- SSH over 443 as the main route for public forges: `.ssh/config.d/forges`
  routes `github.com` -> `ssh.github.com:443` and `gitlab.com` ->
  `altssh.gitlab.com:443` (official endpoints, host fingerprints verified
  against `known_hosts`). First-match override of the forge blocks in
  `.ssh/config` (comment added there); notabug.org stays on port 22 (no 443
  endpoint). Documented in SSH.md (Advanced patterns #9) and AGENTS.md
- `.bashrc.d/opencode.bash`: opencode agent module exporting plugin env
  defaults (`WORKFLOW_GUARD_REQUIRE_REVIEW` for workflow-guard,
  `OPENCODE_WORKTREE_GUARD_MAIN_BRANCHES` for worktree-guard), guarded by
  `command -v opencode`

### Changed

- `myflec deploy` without `-C` no longer deploys the current directory: it
  installs the online version. It now records the installed commit (base
  of `myflec update`), and its identity checks only warn
- Removed the empty `fd.bash` module (fd needs no setup, its fzf
  integration lives in `fzf.bash`)
- DRY/KISS refactor, no behavior change: shared helpers `_myflec_has`
  (single tool guard), `_myflec_modules` (module order for the loader,
  `myflec status` and `myflec reload`), `_dot_git` (every backup repo
  call), `_myflec_docker_fallback` (glow, mdq, yq, jq), `_myflec_need`
  (usage checks); go and rust paths go through `setup_tool_path`;
  `fSshKeygen` loops over key types
- README rewritten around the `myflec` command: one install path, one
  command table, a backup and restore guide, a compatibility table for the
  former `dotfiles-*` functions. Removed the stale `powerline.bash` entry
  and the duplicated Installation section

### Fixed

- `myflec deploy` copied repo-only files into `$HOME` (`SECURITY.md`,
  `.pre-commit-config.yaml`, `mise.toml.example`, `fnox.toml.example`):
  they are now in `myflec.exclude.lst`
- `myflec deploy` copied the whole working tree, including untracked
  files (test artefacts such as `.local/state`, tool configs) over the live
  `$HOME`; it now deploys the committed state (`git archive HEAD`)
- `lazydocker` mounted the literal `/yourpath` README placeholder; its
  config now lives in `${XDG_CONFIG_HOME:-~/.config}/lazydocker`
- Docker-run tools wrote host files as root: `sherlock` lost its results
  inside the container, `yq -i` (docker fallback) and the lazydocker config
  left root-owned files. sherlock now writes to the current directory, and
  sherlock, lazydocker and the glow/mdq/yq/jq fallbacks run as the calling
  user (lazydocker keeps socket access through the socket group)
- `_config.bash` replaced `PROMPT_COMMAND`, dropping hooks set before the
  loader and, on `myflec reload`, the starship hook; fnox stacked its hook
  on each reload. Both now add their hook once
- `myflec reload` sourced core modules twice (`*.bash` also matches
  `_*.bash`), and every reload prepended `~/.cargo/bin` to `PATH` again
- `fSshKeygen` and `_config.bash` leaked variables (`email`, `user`,
  `domain`, `most`) into the interactive shell
- README install procedure: `myflec deploy` was documented after sourcing
  `~/.bashrc` on a machine where `~/.bashrc.d/` does not exist yet; the
  bootstrap now sources `_myflec.bash` from the clone
- Git identity templates: `hasconfig:remote.*.url` includes for
  github/gitlab (declared last so the matching forge identity wins on
  multi-forge mirrors, and independent of symlinked repo paths where
  `gitdir:` patterns cannot match) and SSH signing blocks
  (`commit.gpgsign`, `tag.gpgsign`, `gpg.format = ssh`, `user.signingkey`)
  in the `.gitconfig.d/{github,gitlab}` templates. `GIT-IDENTITY.md`
  rewritten to match reality: hasconfig scans `remote.*.url` values only
  (never pushurls, a separate `gitlab` remote is required), the catch-all
  symlink view (`~/projets/github/<dir> -> ../<dir>/`) is canonicalized
  before `gitdir:` matching, and the no-forge fallback keeps the hostname
  email.
- `_dotfiles.bash`: `dotfiles-init` now starts the push URL list with the
  primary URL and sets `push.autoSetupRemote`: previously the first
  `set-url --add --push` replaced the implicit fetch-url push, so extra
  remotes silently shadowed the primary push target and the first push
  required manual upstream setup.
- `.config/starship.toml`: synced the repo copy with the live version it
  had drifted from: added python, kubernetes, cmd_duration and a custom
  battery module, right-aligned fill + time segment, two-line prompt with
  `$character`, dark foreground (`#1D2021`) on language modules, and time
  format `%a %d/%m %R`.

## [0.6.0] - 2026-09-16

### Added

- `myflec deploy [--yes]`: safe rsync deploy of the repo onto `$HOME`
  (dry run with full output, confirmation, `--backup --backup-dir` under
  `${XDG_STATE_HOME:-$HOME/.local/state}/myflec-backup/`, ssh/git
  post-checks). `myflec backup` and `myflec restore`: thin facades over the
  dotfiles git toolbox (bare repo `~/.dotfiles`, multi-remote push,
  submodule-agnostic)
- pre-commit hook with gitleaks for secrets detection

### Changed

- `_myflec.bash`: `myflec reload` now unsets previously tracked myflec aliases
  before re-sourcing, so renamed/removed aliases no longer persist in the shell
- loader: capture myflec-defined aliases in `_MYFLEC_ALIASES` at init for
  smart reload tracking
- nodejs.bash: rename `ps` alias to `pss` to avoid shadowing system `ps`
- glow.bash: pin Docker image to `:v3` (was `:v2`)
- jq.bash: pin Docker image to `:1.7.1` (was `:1`)
- docker.bash: pin ctop image to `:0.7.7` (was `:latest`)

### Fixed

- python.bash: unset `PYTHONHOME` at shell startup. A foreign `PYTHONHOME`
  (mise/pyenv stdlib tree without its own lib-dynload) breaks embedded
  interpreters such as vim (+python3): `_contextvars` not found ->
  asyncio-based plugins (vdebug) crash at startup. Documented in README
  under Mise > Pitfall.

### Documentation

- Deployment safety rules in AGENTS.md and README after the 2026-09-16
  rsync incident: placeholder identity templates (`.ssh/`, `.gitconfig`,
  `.gitconfig.d`) are excluded from deploys and never overwrite live
  credentials.
- README, CONTRIBUTING, _myflec.bash help: clarify that `myflec reload --full`
  is required after updating loader or _myflec.bash itself

## [0.5.0] - 2026-08-20

### Added

- `_myflec.bash`: self-management command (`myflec status` module list,
  `myflec reload` hot reload, `myflec reload --full` full loader re-source,
  `myflec help`) for module status check and reload without a new shell

- Rename loader from `myflec` to `loader` for clarity; update all references
  (profile snippet, CI workflows, demo tape, README, AGENTS, CONTRIBUTING)

### Changed

- docker.bash: guard all 35+ aliases behind `command -v docker` to avoid
  errors on systems without Docker
- docker.bash: rename `sherloc` alias to `sherlock` (typo)
- `_functions.bash`: quote glob in fSearchHosts and guard against empty
  `~/.ssh/config.d/` (prevented literal `*` being passed to grep)
- `_dotfiles.bash`: create intermediate directories during conflict backup
  so files in subdirectories (e.g. `.config/foo`) are not silently lost
- python.bash: guard `deactivate` call in `deact` function to avoid
  `command not found` when no virtual env is active
- .bash_aliases: guard hexedit and dig aliases behind `command -v`

### Fixed

- powerline.bash: remove entirely commented-out dead module
- `.bashrc.d/hosts/`: remove empty directory left after `_host.bash`
  cleanup in v0.4.0
- nodejs.bash: remove commented-out `show-node-info` dead code

### Removed

- powerline.bash: remove entirely commented-out dead module
- `.bashrc.d/hosts/`: remove empty directory left after `_host.bash`
  cleanup in v0.4.0
- nodejs.bash: remove commented-out `show-node-info` dead code

### CI

- .gitlab-ci.yml: add demo.yml to yamllint checks to match GitHub
  Actions workflow

### Style

- lsd.bash: add missing module header and description
- rust.bash: use `$HOME` instead of `~` for consistency
- nodejs.bash: convert `function` keyword to POSIX style
- .gitignore: add explicit ignores for `.cache/` and `.npm/` runtime
  artifacts with explanatory comments
- myflec.exclude.lst: add .cache to rsync exclusion
- mise.toml.example: update version strings to 2026 stable releases

## [0.4.1] - 2026-07-07

### Added

- Starship prompt: pastel-powerline preset instead of gruvbox-rainbow
  (`~/.config/starship.toml`)

### Changed

- go.bash, rust.bash, nodejs.bash, python.bash, vim.bash: wrap aliases in
  `command -v` guards for graceful degradation
- direnv.bash: fix PROMPT_COMMAND hook order documentation (actual order
  is fnox -> direnv, not the reverse)
- AGENTS.md: sync hook order documentation with actual behavior
- nodejs.bash: remove YAGNI functions (node-init, node-audit,
  node-gitignore, node-scripts, npm-search, npm-info, npm-globals,
  npm-update-globals, node-tree, node-outdated) to align with single
  responsibility principle

### Fixed

- powerline.bash: remove entirely commented-out dead module
- `.bashrc.d/hosts/`: remove empty directory left after `_host.bash`
  cleanup in v0.4.0
- nodejs.bash: remove commented-out `show-node-info` dead code

### CI

- .gitlab-ci.yml: add demo.yml to yamllint checks to match GitHub
  Actions workflow

### Style

- lsd.bash: add missing module header and description
- rust.bash: use `$HOME` instead of `~` for consistency
- nodejs.bash: convert `function` keyword to POSIX style
- .gitignore: add explicit ignores for `.cache/` and `.npm/` runtime
  artifacts with explanatory comments
- myflec.exclude.lst: add .cache to rsync exclusion
- mise.toml.example: update version strings to 2026 stable releases

## [0.4.0] - 2026-07-03

### Added

- Starship prompt: Gruvbox Rainbow preset (`~/.config/starship.toml`), requires
  a Nerd Font; tracked and deployed with the rest of MyFlec
- atuin: detect and source bash-preexec/ble.sh when present for full keybinding
  support (Ctrl-R + up-arrow); fall back to `--disable-up-arrow` when no
  preexec provider is available to avoid the startup warning
- lazygit: minimal config (`~/.config/lazygit/config.yml`) disabling startup
  popup, update checks, and random tip; enabling Nerd Font v3 icons
- demo: symlink `.gitconfig.d` and `.config` to HOME so git aliases and tool
  configs (starship, lazygit) are active during GIF recording; install
  bash-preexec for atuin full keybinding support (no warning, up-arrow works)
- demo: enrich git section with staged/unstaged/untracked changes, move cleanup
  after lazygit so the TUI shows real content

### Changed

- Node.js: prefer native binary over docker alias for glow/yq/jq/mdq; remove
  obsolete yarn completion block
- demo: slow down module-loading section (Sleep 6s) for readability

### Fixed

- atuin: only initialize in interactive shells (`[[ $- == *i* ]]`) to avoid
  `bind: warning: line editing not enabled` in non-interactive contexts
- dotfiles: `_DOTFILES_DIR` was unset at end of module load, breaking the `dot`
  alias and all `dotfiles-*` functions at call time
- demo: git aliases (`git st`, `git dc`) were unavailable during GIF recording
  because `.gitconfig.d/` was not symlinked to HOME

### Removed

- Per-host configuration: removed `_host.bash` module and `hosts/` directory
  (YAGNI; no documented real-world usage)

## [0.3.0] - 2026-07-02

### Added

- Modern CLI tooling: bat, ripgrep, fd, fzf, zoxide, direnv, atuin, lazygit,
  gh, glab, delta, tldr, glow, mdq, yq, jq (guarded by availability)
- Mise module with activation, short aliases (mi, miu, mii, ...), completion
- Fnox module with PROMPT_COMMAND hook, short aliases (fn, fns, fng, ...)
- Dotfiles bare repo management: `dotfiles-*` functions + `dot` alias
- Advanced SSH patterns: self-hosted forges, bastion/ProxyJump, chained
  ProxyJump, connection multiplexing, wildcard hosts, multi-key fallback,
  SOCKS proxy, port forwarding (tunnels)
- SSH config.d/lab (homelab wildcards)
- Company git identity example (.gitconfig.d/company + includeIf)
- Terminal demo GIF (VHS) and GitHub Actions CI workflow
- CHANGELOG.md (Keep a Changelog)
- Enriched CONTRIBUTING.md (conventional commits, branching, versioning)
- Continuous Integration: shellcheck -x, bash -n, loader smoke tests,
  actionlint, yamllint (.github/workflows/lint.yml + .gitlab-ci.yml)
- AGENTS.md with durable agent context
- MYFLEC_DEBUG for verbose module loading
- Mermaid load-order graph in SSH Identity Model documentation
- License (MIT) and CONTRIBUTING.md

### Changed

- Enforce core-then-tools alphabetical load order
- Redesigned README usage-first with quick start, deployment, tooling, module
  reference, SSH identity model (purpose/usage/internals), advanced SSH
  patterns, and requirements
- SSH Identity Model documentation restructured with 3 architecture diagrams
- Python module: uv + poetry support (optional), venv helpers, pip fallback
- Node.js module: cleaned no-op aliases, removed global NODE_ENV, dedup prefix
- Vim module: detect vim subshell via VIMRUNTIME instead of ps
- Config: stop forcing LC_ALL, guard LANG and TERM
- Loader: core-first two-pass, internal `_myflec_load()` helper, unset cleanup
- mdq: switch to docker-run image (yshavit/mdq:v0.10.0)

### Fixed

- SSH host aliases with `User git` for multi-identity forges (github.com-work,
  gitlab.com-work)
- Go: export GOPATH and GOBIN, add GOBIN to PATH via setup_tool_path
- Rsync: exclude repo-only files (myflec.exclude.lst)
- Loader: non-zero exit code leak from sourced files
- CI: replace invalid actionlint GitHub Action with binary v1.7.12 install
- SSH keygen: relaxed email regex TLD `{2,}`, use $HOME paths
- Python: removed no-op black/flake8 aliases
- SSH config.d/private: `Identityfile` -> `IdentityFile` (case fix)
- Docker: removed duplicate `dcrestart` alias
- CI: use tlrc instead of unavailable tldr in mise install (demo workflow)
- mdq: fix broken repository link (ysugimoto -> yshavit)
- CI: remove unneeded Chrome install from demo workflow (fix gpg /dev/tty), install ttyd + ffmpeg
- CI: demo workflow permissions, branch checkout, GIF assertion and explicit push
- CI: lint demo.yml with yamllint and actionlint
- Various typos in README, aliases, comments

## [0.2.0] - 2025-04-03

### Changed

- Updated `.bash_aliases`
- Updated `docker.bash`
- Updated `.gitconfig.d/config`

### Fixed

- Missing bashrc include file
- SSH config typos and comments

## [0.1.0] - 2023-10-27

### Added

- Modular `.bashrc.d/` loader with core and tool modules
- Split `.ssh/config` with `Include config.d/*`
- Split `.gitconfig` with `includeIf gitdir:` for per-directory identities
- Docker, Golang, and Powerline bash modules
- SSH keygen helpers (sshkg, sshadd)
- README with project overview and usage
- MIT License

### Fixed

- Git identities and searchhost function
- Various typos

[Unreleased]: https://github.com/log0u7/myflec/compare/v0.9.1...HEAD
[0.9.1]: https://github.com/log0u7/myflec/compare/v0.9.0...v0.9.1
[0.9.0]: https://github.com/log0u7/myflec/compare/v0.8.0...v0.9.0
[0.7.0]: https://github.com/log0u7/myflec/compare/v0.6.0...v0.7.0
[0.6.0]: https://github.com/log0u7/myflec/compare/v0.5.0...v0.6.0
[0.5.0]: https://github.com/log0u7/myflec/compare/v0.4.1...v0.5.0
[0.4.1]: https://github.com/log0u7/myflec/compare/v0.4.0...v0.4.1
[0.4.0]: https://github.com/log0u7/myflec/compare/v0.3.0...v0.4.0
[0.3.0]: https://github.com/log0u7/myflec/compare/v0.2.0...v0.3.0
[0.2.0]: https://github.com/log0u7/myflec/compare/v0.1.0...v0.2.0
[0.1.0]: https://github.com/log0u7/myflec/releases/tag/v0.1.0
