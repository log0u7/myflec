# Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

### Added

- ble.sh starts with readable defaults: the first shell that loads ble.sh
  without a `~/.blerc` (nor `~/.config/blesh/init.sh`) writes one from
  `~/.bashrc.d/blerc.default` (tokyonight scheme, `ls` colors for
  filenames, no `[ble: exit N]` or elapsed-time lines, shared history,
  visual bell). The file is yours to edit and is never replaced.

## [0.12.2] - 2026-12-19

### Added

- DR.md: disaster recovery reference - the per-machine dotfiles repo
  convention (dotfiles-<hostname>), the per-machine age keypair, and the
  cross-host exchange of the decryption keys (each machine holds the
  other's key sealed to its own recipient). Whitelisted in .gitignore
  and excluded from the rsync deploy; README links to it. Covers the
  recovery tiers by fleet size (one machine: the password manager plus
  the one-line paper fallback; two: the cross-host exchange plus the
  residual insurance; three to five: the Raft-style quorum and the
  Shamir k-of-n tradeoff), the annual restore drill, and the age
  no-revocation trap.


## [0.12.1] - 2026-12-19

### Fixed

- `myflec version` and `myflec doctor` went online when the installed
  commit was missing from the online copy (a version installed from a
  local clone, say): git fetches what a partial clone lacks on first use,
  so `git describe` contacted GitHub and took a second or more. They now
  describe only a commit the local history holds, else show its short hash

### Changed

- `myflec status` reads the module list once (no fork per module), and
  the disabled list, age and tar checks of keys-backup and restore each
  have a single implementation. bats suite: 213 tests (the per-module
  "silent without its tools" tests of bun, kubernetes, ruby and terraform
  fold into the one that covers every module; new: blanks in the disabled
  list, tar required by keys-restore)
- The demo GIF shows `myflec version` and the update line of `myflec
  status` (the demo shell unsets `CI`, which turns the check off)
- CONTRIBUTING release process: the last step publishes the GitHub
  release of the tag, its notes the version's CHANGELOG section; the
  releases missing for v0.1.0 to v0.6.0, v0.8.0 and v0.10.0 to v0.12.0
  are published

## [0.12.0] - 2026-12-19

### Added

- `myflec version` (also `--version`, `-V`): the installed version, the
  `git describe` of the commit the last deploy or update recorded, without
  going online; status 1 when no deploy or update recorded one
- bats suite: 214 tests. New: every tool module stays silent and defines
  nothing without its tools (the exceptions named, with their reason);
  the AGENTS.md rules no test held (bat never takes `cat`, `GIT_PAGER`
  only with delta, fnox before direnv, `dot` only with the backup repo);
  `extract`, `mkcd`, `calc` and `searchhosts`; `myflec files`, `help`, an
  unknown subcommand; the startup update notice; the loader's helpers

### Fixed

- `myflec status` said `up to date` while a newer version was out: it
  only read the daily background check, which could predate the release
  or cover the version installed before an update (and status read "no
  check" as "up to date"). Status now asks the mirrors itself, about a
  second; offline it shows the last check of the installed version and
  its date, or `unknown`. `myflec update` and `myflec deploy` also record
  the version they install as checked (from a local clone, the next shell
  checks again), so the startup notice no longer waits a day

## [0.11.0] - 2026-12-19

### Added

- The `blesh.bash` header gives the README install of ble.sh as one line
  (same build, same SHA256, kept in step by `tests/blesh-pin.bats`)

### Changed

- **Breaking**: terraform.bash has one set of aliases for terraform and
  OpenTofu, which replace each other: `tf`, `tfi`, `tfp`, `tfa`, `tff`,
  `tfv` and `tfo` run `MYFLEC_TF` (`terraform` or `tofu`) when set, else
  the tool that initialized the project (the registry its
  `.terraform.lock.hcl` names, `-chdir=` followed), else the one
  installed, tofu when both are. The tofu aliases `tti`, `ttp`, `tta`,
  `ttf`, `ttval` and `tto` are gone: use the `tf` ones. `tf` completes
  through the binary it runs

## [0.10.0] - 2026-12-19

### Added

- ble.sh support (`blesh.bash`): once ble.sh is installed (README pins the
  tested build, nightly `20261031+1529427`, by its SHA256; nothing to add
  to `~/.bashrc`), new interactive shells load it right after the core modules, before the
  tool modules that hook into the line editor, and it attaches at the first
  prompt, when `~/.bashrc` is done. atuin then runs its hooks through
  ble.sh (the up arrow needs no bash-preexec), fzf takes ble.sh's own fzf
  integration and starship its hooks. Never downloaded; left out without a
  terminal, in `bash -c` and in a dumb terminal; loaded once across
  `myflec reload`; `myflec disable blesh` turns it off
- `myflec doctor`: a health check that changes nothing, one line per check
  marked `OK`, `WARN`, `FAIL` or `INFO`. It checks the loader hook in
  `~/.bashrc` (and the Fedora/RHEL loop), the installed version against
  the update check, every module file with `bash -n`, the disabled
  modules, the `.myflec-new` files to merge, the optional tools of the
  loaded modules (missing ones as info), mise activation, `~/bin` and
  `~/.local/bin` on `PATH`, stale completion cache entries, the SSH and git
  identities, the backup repo's push targets and unpushed commits, and the
  keys-backup setup (a tracked age private key fails). Exit status 1 on a
  failure
- Podman runs the zero-install tools (glow, yq, jq, mdq, sherlock, ctop,
  dive, lazydocker) when Docker is absent; `MYFLEC_CONTAINER_ENGINE=docker`
  or `podman` forces the engine. Rootless Podman maps you to the same user
  in the container (`--userns=keep-id`), so what the tools write stays
  yours, with SELinux labels off; ctop, dive and lazydocker get your Podman
  socket on `/var/run/docker.sock`, and say how to enable it
  (`systemctl --user enable --now podman.socket`) when it is off. Images
  are fully qualified (`docker.io/...`): Podman never asks for a registry
- Bash completion for `myflec`: subcommands (read from its help, so a new
  command completes with no change), flags, module names for `enable` and
  `disable`, files for `add` and `rm`, `.age` archives for `keys-restore`
- `myflec backup` scans for secrets with gitleaks, when installed: a
  finding in the lines about to be committed stops the backup before the
  commit, with the findings redacted. Removed lines are not scanned, so
  deleting a leaked token always goes through; a gitleaks failure only
  warns, and `MYFLEC_NO_SECRET_SCAN=1` skips the scan
- `myflec enable` and `myflec disable <module>...`: stop loading a tool
  module without deleting it (`myflec update` puts a deleted module back).
  The list lives in `~/.config/myflec/disabled`, one name per line; core
  modules always load. `myflec status` counts the disabled modules,
  `--modules` lists them, and `MYFLEC_DEBUG=1` names them
- `myflec uninstall [-C repo] [--yes]`: removes MyFlec after a dry run and
  a confirmation. It deletes the loader hook from `~/.bashrc` (only the
  exact block the installer added: an edited one is refused), the files
  of `~/.bashrc.d` that MyFlec shipped, changed or not, the `.myflec-new`
  files, `~/.cache/myflec` and `~/.local/state/myflec`; your own modules
  stay. All it removes, and `~/.bashrc`, is first copied under
  `~/.local/state/myflec-backup/<date>-uninstall/`. Your backup repo,
  `~/.ssh`, `~/.gitconfig*`, `~/.bash_aliases` and `~/.config` are never
  touched
- `kubernetes.bash`: kubectl, helm and kustomize completion (cached); `k`
  for kubectl, completed like it; kubectl aliases from the oh-my-zsh
  plugin (`kg`, `kd`, `kaf`, `kapk`, `kdel`, `kl`, `klf`, `keti`, `kpf`,
  `kgp`, `kgd`, `kgs`, `kge`) and `hin`, `hup`, `hun` for helm. `kctx` and
  `kns` list and switch the context and the namespace: kubectx and kubens
  when installed, else `kubectl config`, with Tab completion of the names
  (EKS ARNs included)
- `MYFLEC_LANG`: the locale `_config.bash` sets (default `fr_FR.UTF-8`,
  only when installed, as before); an empty value keeps the system locale
- `terraform.bash`: terraform, tofu and terragrunt completion (each binary
  completes its own command line, as `-install-autocomplete` sets up,
  without editing `~/.bashrc`); the oh-my-zsh plugin aliases for init,
  plan, apply, fmt, validate and output: `tfi`, `tfp`, `tfa`, `tff`,
  `tfv`, `tfo`, then `tti`, `ttp`, `tta`, `ttf`, `ttval`, `tto` for tofu
  and `tgi`, `tgp`, `tga`, `tgv`, `tgo` for terragrunt. `tf` runs
  terraform; no `tt` or `tg`: Treetop and TopGit ship those commands
- The installer warns when `~/.bashrc` already sources every file of
  `~/.bashrc.d` (stock Fedora and RHEL loop), and README Troubleshooting
  explains the fix; README gains a Requirements section
- `ruby.bash`: the oh-my-zsh ruby and bundler plugin aliases, `gein`,
  `geun`, `geli` for gem and `be` (bundle exec), `bi`, `bu`, `bout` for
  bundler. No GEM_HOME (mise or the distribution owns the gem paths), no
  completion (gem and bundle print none), no Rails aliases (rails has
  its own short commands, and `rc`, `rs`, `rt`, `rr` are real commands)
- `.ssh/config.d/work`: the `app.internal.lab` (ProxyJump), `socks5` and
  `tunnel-app` examples SSH.md documents
- `bun.bash`: Bun completion (cached, and bash's script even when the
  login shell is zsh or fish) and aliases: `bin` (install), `ba`, `bad`
  (add, `-d`), `brm` (remove), `brun` (run), `bx` (bunx), `bt` (test).
  `bi` stays bundle install and `br` is a real command (bottlerocket).
  A bun from the official installer (`~/.bun/bin`) is put on `PATH` when
  the installer's own lines in `~/.bashrc` come after MyFlec
- CI: gitleaks scans the whole history; the bats suite also runs on GitLab
  CI; `install.sh`, `.bash_aliases`, `profile` and every YAML file are
  linted; the actionlint download is checked against its SHA256
- `nix.bash`: aliases for the flakes CLI, `nxd` (develop), `nxb` (build),
  `nxr` (run), `nxs` (shell), `nfu` (flake update): `nd`, `nb`, `nr` and
  `ns` are npm's in MyFlec. Nix's own completion is loaded from its
  profile (`~/.nix-profile`, or the default profile of a multi-user
  install) when bash-completion, which it needs, has not done it yet
- bats suite: 180 tests (install.sh, deploy, update end to end,
  uninstall, doctor, backup and restore contracts with the secret scan,
  reload, enable and disable, the myflec completion, keys-backup and its
  age round trip, status, locale, login shells, `set -u`, fzf and atuin,
  ble.sh, podman and docker, the language and infrastructure modules, SSH
  key generation, submodules, alias names, the PATH, container and
  completion helpers, `venvdel` and `node-clean`), sharing a sandbox setup
  (`tests/helpers.bash`)
- `mise.toml` pins the development tools (bats 1.14.0, age 1.4.0,
  shellcheck 0.12.0): `mise install` gives a local run the versions both
  CIs use. Repo-only, never deployed; `mise.toml.example` stays the
  template for your own projects

### Changed

- `myflec deploy` ends with the identity checks of `myflec doctor` (one
  shared function), in its format: `OK` and `WARN` lines instead of
  `PASS:` and `WARN:`
- **Breaking**: `fSshKeygen` (`sshkg`) generates an Ed25519 key only;
  `--rsa` adds the RSA 4096 key, for servers that cannot do Ed25519. An
  existing key is never overwritten; an invalid or missing email fails
  (status 1)
- **Breaking**: aliases that shadowed real commands are renamed: `nl` ->
  `nls` (npm list), `pr` -> `prm` (pnpm remove), `gofmt` -> `gofmtw`
  (`gofmt -w .`), `rustfmt` -> `rustfmtadd` and `clippy` -> `clippyadd`
  (`rustup component add`)
- **Breaking**: more names that hid real commands are renamed: `dc` ->
  `dco` (docker compose; `dc` is the calculator), `pyclean` -> `pycclean`
  (Debian's `pyclean`), `act` -> `venvact` (activates a venv; nektos/act
  runs GitHub Actions), `yo` -> `yout` (yarn outdated; Yeoman), `nu` ->
  `nun` (npm uninstall; Nushell), `crun` -> `crr` (cargo run --release;
  the OCI runtime of podman), `mix` -> `miex` (mise exec; Elixir's build
  tool). `ghci` (GHC's REPL) is dropped: `ghrun` runs the same `gh run`
- **Breaking**: rust: `rustc` and `cargo` are no longer aliased. `rustc`
  forced `--edition 2021` (outdated, and `rustc --edition 2024` failed with
  "given more than once"); `cargo` forced `--color always`, which broke
  `cargo +nightly` (rustup reads `+toolchain` only as the first argument).
  cargo colors its output on a terminal by itself; set
  `CARGO_TERM_COLOR=always` to force it
- **Breaking**: go: MyFlec relies on the distribution's Go or on mise, and
  no longer handles a Go unpacked in `/usr/local/go` (it set `GOROOT` and
  put `/usr/local/go/bin` on `PATH`): put that directory on `PATH` yourself
  if you keep such a Go. `GOROOT` is never set. Without mise, a `go` on
  `PATH` gets its `go install` directory (`GOBIN`, else `$GOPATH/bin`) on
  `PATH`, and nothing is set without Go. `gopath`, `gobin` and `gocd` ask
  `go env`, so they also work when mise manages Go
- `myflec status` shows the installed version (`git describe` of the
  installed commit), the number of push targets and `~` paths; `status`
  and `reload` reject unknown options; prompts accept `Y` and `YES`
- The recovery README of the backup repo is embedded in `_dotfiles.bash`:
  deploy no longer writes `~/dotfiles-README.md` (delete it if present)
- `dot` is usable right after `myflec init` or `myflec restore`
- Shell start about 200 ms faster (module load measured from ~270 ms to
  ~55 ms): the completion scripts of npm, gh, glab, mise and fnox are
  cached in `~/.cache/myflec/completions`, rebuilt when the tool's
  binary changes
- SSH templates (`.ssh/config.d`, SSH.md): no `ForwardAgent` on the
  bastions (ProxyJump never needs it, and a forwarded agent lets anyone
  with root on the bastion use your keys); `ControlPath ~/.ssh/cm-%C`, a
  hash that never outgrows the socket path limit; `ConnectTimeout` 30 s
  instead of 10 min in `config.d/private`. Copy them into your own
  `~/.ssh/config.d`: deploy never touches it
- fnox: completion through `fnox completion`, `fnd` runs `fnox remove`;
  `mig` runs `mise use -g` (`mise global` is deprecated)
- The python helpers (`venv`, `pyv`, `pyrun`...) call `python3`
- nodejs: `node-clean` keeps the lockfiles. It deleted `package-lock.json`,
  `yarn.lock` and `pnpm-lock.yaml` (even without a `package.json`), then
  ran `npm install`: the dependencies silently moved to new versions. It
  now removes `node_modules` only, then installs the versions the lockfile
  pins: `npm ci`, `pnpm install --frozen-lockfile` or
  `yarn install --frozen-lockfile` (`npm install` without a lockfile).
  Without a `package.json`, or without that package manager, it deletes
  nothing and fails. To reset a lockfile, delete it yourself first
- No emoji in the sources (MYFLEC_DEBUG check mark, starship battery
  glyph); starship comments in English
- SECURITY scope (uninstall, the backup secret scan) and supported
  versions, issue and PR templates,
  CONTRIBUTING release steps and checks, AGENTS invariants, SSH.md and
  GIT-IDENTITY.md accuracy, README recovery recipes
- README: `mkdir -m 700 ~/.config/age` before `age-keygen`, which fails
  without it; starship and lsd join the `mise use -g` line; Coexistence
  says that `ls` is lsd when installed (`lt`: a tree). A typo in
  `fnox.toml.example`; the `dprune` comment no longer claims that
  `docker system prune -f` removes volumes
- CONTRIBUTING release process: the release commit goes through a pull
  request, as `main` only takes squash merges; the tag goes on the merge
  commit, then the tag and `main` go to every forge, GitLab mirror included
- Demo workflow: its downloads are pinned and checked. mise comes through
  the pinned `jdx/mise-action`, as in the lint workflow, and installs vhs
  2.0.1 (vhs 2 needs neither ttyd nor Chrome); bash-preexec 0.7.0 and the
  Hack Nerd Font 3.5.1 are checked against their SHA256. The rendering job
  gets a read-only token, and only the push gets write access
- Demo GIF: it now shows MyFlec itself: `myflec status`, a backup
  (`myflec changes`, then `myflec backup` pushing to two remotes) and the
  git identity chosen by the directory
- ctop, dive, lazydocker and sherlock leave `docker.bash` for their own
  modules, built on `_myflec_docker_fallback` like glow, yq, jq and mdq: a
  native binary now wins over the container (the alias hid it). The Docker
  commands are unchanged; `docker.bash` keeps the Docker env and aliases

### Removed

- NotABug, as a mirror and as a forge: the service is gone. The installer
  and `myflec deploy`/`update` no longer try it after GitHub and GitLab,
  deploy no longer checks an SSH identity for it (one warning less per
  deploy), and the `.ssh/config` template and the docs drop it. A
  `MYFLEC_URL` pointing at NotABug stops working

### Fixed

- fzf took Ctrl-R from atuin, whatever the docs said: fzf.bash loads after
  atuin.bash and fzf's bindings replaced atuin's. With atuin set up,
  fzf.bash now leaves Ctrl-R alone (an empty `FZF_CTRL_R_COMMAND`, which
  fzf 0.66+ honours); fzf keeps Ctrl-T and Alt-C
- The glow and mdq container fallbacks could not start: `charmcli/glow:v3`
  and `yshavit/mdq:v0.10.0` do not exist (glow publishes `v3.1`, mdq
  `0.10.0`, without a v), and mdq's image runs `./mdq`, relative to `/`,
  which the `/work` working directory broke: it now runs `/mdq`
- CI: the tool downloads (gitleaks, actionlint, mise on GitLab, the demo's
  bash-preexec and font) retry on network errors: a runner that briefly
  could not reach github.com failed the gitleaks job with no finding
- `myflec keys-backup` run from a subdirectory of `$HOME` sealed the
  archive but could not stage it (`git add` read its path from the current
  directory), so nothing was committed or pushed; from `~` it worked
- `myflec update` counts a module version that a merge commit made (two
  changes to one file, merged) as shipped: with a local clone holding
  merges, it kept such an untouched module as yours, with a
  `.myflec-new` next to it
- GitLab CI: the shellcheck job stopped after the syntax check (`exit`
  ends the job's shell), so shellcheck and the smoke tests never ran there
- Demo workflow: the regenerated GIF could not reach `main` since `main`
  only takes pull requests, so the README GIF dated from August. The
  workflow now force-pushes it to the branch `chore/demo-gif` and opens
  the pull request (the repository allows workflows to open pull
  requests). That pull request changes the GIF alone and runs no lint
  job, so it never waits for a maintainer's approval. A manual run
  renders the tape of the branch it runs on, no longer always `main`
- Demo tape: it ran in your HOME and in the checkout, so regenerating the
  GIF locally ended with `git checkout -- .`, which dropped every
  uncommitted change, and its new file never showed as untracked (the
  repository ignores it). It now installs MyFlec with `install.sh` into a
  throwaway HOME and works in a throwaway clone
- `myflec deploy` copied `tests/` into `~/tests/` (since 0.9.0): delete
  that directory if a deploy created it
- `myflec deploy` without rsync, or with any failed dry run, said "nothing
  to deploy", exited 0 and recorded the version as installed
- `myflec deploy` and the installer gave `$HOME`, `~/.config` and
  `~/.bashrc.d` the permissions of their source copy (`rsync -a`): a 0700
  temp dir, or 0775 from a clone made under umask 002, which left `$HOME`
  and `~/.config` readable by every user. They now copy files and times
  only, and keep the permissions of existing directories. Check yours:
  `ls -ld ~ ~/.config` (Ubuntu creates `$HOME` as 750)
- `myflec reload` dropped every alias defined before MyFlec (stock
  `~/.bashrc`, `~/.bash_aliases`, yours)
- `myflec restore`: the next `myflec backup` could not push (no upstream),
  conflicting files were backed up to `/tmp`, and a failed copy did not
  stop the overwrite. With git < 2.37 (Ubuntu 22.04), the first backup
  after `myflec init` did not push either
- `myflec remote add` after a restore dropped the primary push target;
  `myflec remote rm` removed every URL matching the given one as a regex
- The README backup recipe ("First time") did not work: `myflec add`
  refused `~/.gitignore`, matched by its own `*`, and silently skipped the
  files of `~/.bashrc.d` (whitelisting a directory does not whitelist its
  contents), so the first backup held `.gitconfig` alone; `>` also
  overwrote an existing `~/.gitignore`. The recipe now appends, whitelists
  `.gitignore` and the directory contents, says to check that
  `core.excludesFile` is not `~/.gitignore` (its `*` would hide the new
  files of every repo), and the bats suite runs it as written. Adding a
  file later ("Every day") and tracking the keys-backup config failed
  the same way: they now whitelist each parent directory
- `myflec status`: the dotfiles line always said `clean`, and the version
  could be newer than the installed one
- `myflec status`: the date of the last keys archive came from the file
  time, so after a restore every archive looked sealed that day; it now
  comes from the archive name
- `myflec update` refused to run over unsaved changes in the backup of
  `~/.bashrc.d` only from `$HOME` itself, and missed a change staged with
  `myflec add` but not backed up: from any other directory, or for a
  staged change, it went on (never overwriting a file it did not ship).
  It now checks against the last backup, from anywhere
- `myflec update` in a shell with `pipefail` set: once a module's history
  outgrew a pipe buffer, a version the repo shipped could pass for a local
  change (kept, with a `<file>.myflec-new`) or block the update as unsaved
- fnox: secrets were never loaded (the hook called a nonexistent
  `fnox load` before every prompt)
- ssh: with keychain 2.x (Debian, Ubuntu) the agent fallback never started
  and every shell printed `unknown option --no-gui`; `sshkg` failed
  without `~/.ssh`
- atuin: ble.sh was not detected, so bash-preexec was stacked on it and
  the up-arrow binding disabled
- keys-backup: the config file overrode the environment (and rewrote the
  exported variables); a relative `KEYSBACKUP_DEST` followed the current
  directory. keys-restore extracted files outside `~/.ssh` (now refused,
  whatever the shell's `pipefail` setting), reported a failed extraction
  as a success, and looked up a bare archive name in `$HOME`
- bash < 5.2 printed `patsub_replacement: invalid shell option name` at
  every start
- In a login shell (SSH, `bash -l`), the modules missed the tools of
  `~/.local/bin` and `~/bin`, mise included, and fell back: the stock
  Debian/Ubuntu `~/.profile` runs `~/.bashrc` before it adds those
  directories. The loader now puts them on `PATH` first
- In a shell with `set -u` (nounset), loading stopped at the first unset
  variable (the debug switch, byobu's), and third-party init code (atuin)
  could stop it too. MyFlec's own code is now nounset-safe, and modules
  load with nounset off, the user's setting restored after
- A preset `CARGO_HOME` or `NODE_OPTIONS` was overwritten
- nodejs: `NPM_CONFIG_PREFIX=~/.npm-global` was forced even when mise
  manages Node, so `npm install -g` left the mise Node, and
  `~/.npm-global/bin` (with an npm of its own, once installed there) came
  first on `PATH`. It is now set only for a system npm, without mise, and
  a preset value wins. With mise: `mise use -g npm:<package>`; move what
  `~/.npm-global` holds there, then delete it
- python: `venvdel` ran `rm -rf` on whatever it was given: a typo could
  delete any directory. It now deletes a virtual environment only (a
  directory with a `pyvenv.cfg`); anything else is kept, with an error
- fzf: no key bindings with fzf < 0.48 (Ubuntu packages); no Alt-C preview
  without bat
- `dip` printed nothing for containers on user-defined networks,
  `extract` refused `.tar.xz` and zstd archives, `searchhosts` printed grep
  warnings and missed `~/.ssh/config`, and `dotfiles-init` and the GPG
  helpers leaked variables into the shell
- The background update check could prompt on the terminal (ssh
  `MYFLEC_URL`)
- CHANGELOG: 0.4.1 entries duplicated into 0.5.0, missing 0.8.0 link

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
- Deployment safety rules in AGENTS.md and README after the 2026-09-16
  rsync incident: placeholder identity templates (`.ssh/`, `.gitconfig`,
  `.gitconfig.d`) are excluded from deploys and never overwrite live
  credentials.
- README, CONTRIBUTING, _myflec.bash help: clarify that `myflec reload --full`
  is required after updating loader or _myflec.bash itself

### Fixed

- python.bash: unset `PYTHONHOME` at shell startup. A foreign `PYTHONHOME`
  (mise/pyenv stdlib tree without its own lib-dynload) breaks embedded
  interpreters such as vim (+python3): `_contextvars` not found ->
  asyncio-based plugins (vdebug) crash at startup. Documented in the
  README (now under Troubleshooting).

## [0.5.0] - 2026-08-20

### Added

- `_myflec.bash`: self-management command (`myflec status` module list,
  `myflec reload` hot reload, `myflec reload --full` full loader re-source,
  `myflec help`) for module status check and reload without a new shell

### Changed

- Rename loader from `myflec` to `loader` for clarity; update all references
  (profile snippet, CI workflows, demo tape, README, AGENTS, CONTRIBUTING)

## [0.4.1] - 2026-07-07

### Changed

- Starship prompt: pastel-powerline preset instead of gruvbox-rainbow
  (`~/.config/starship.toml`)
- go.bash, rust.bash, nodejs.bash, python.bash, vim.bash: wrap aliases in
  `command -v` guards for graceful degradation
- direnv.bash: fix PROMPT_COMMAND hook order documentation (actual order
  is fnox -> direnv, not the reverse)
- AGENTS.md: sync hook order documentation with actual behavior
- nodejs.bash: remove YAGNI functions (node-init, node-audit,
  node-gitignore, node-scripts, npm-search, npm-info, npm-globals,
  npm-update-globals, node-tree, node-outdated) to align with single
  responsibility principle
- README: remove external MyVim link
- .gitlab-ci.yml: add demo.yml to yamllint checks to match GitHub
  Actions workflow
- lsd.bash: add missing module header and description
- rust.bash: use `$HOME` instead of `~` for consistency
- nodejs.bash: convert `function` keyword to POSIX style
- .gitignore: add explicit ignores for `.cache/` and `.npm/` runtime
  artifacts with explanatory comments
- myflec.exclude.lst: add .cache to rsync exclusion
- mise.toml.example: update version strings to 2026 stable releases

### Fixed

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

### Removed

- powerline.bash: remove entirely commented-out dead module
- `.bashrc.d/hosts/`: remove empty directory left after `_host.bash`
  cleanup in v0.4.0
- nodejs.bash: remove commented-out `show-node-info` dead code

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

[Unreleased]: https://github.com/log0u7/myflec/compare/v0.12.2...HEAD
[0.12.2]: https://github.com/log0u7/myflec/compare/v0.12.1...v0.12.2
[0.12.1]: https://github.com/log0u7/myflec/compare/v0.12.0...v0.12.1
[0.12.0]: https://github.com/log0u7/myflec/compare/v0.11.0...v0.12.0
[0.11.0]: https://github.com/log0u7/myflec/compare/v0.10.0...v0.11.0
[0.10.0]: https://github.com/log0u7/myflec/compare/v0.9.1...v0.10.0
[0.9.1]: https://github.com/log0u7/myflec/compare/v0.9.0...v0.9.1
[0.9.0]: https://github.com/log0u7/myflec/compare/v0.8.0...v0.9.0
[0.8.0]: https://github.com/log0u7/myflec/compare/v0.7.0...v0.8.0
[0.7.0]: https://github.com/log0u7/myflec/compare/v0.6.0...v0.7.0
[0.6.0]: https://github.com/log0u7/myflec/compare/v0.5.0...v0.6.0
[0.5.0]: https://github.com/log0u7/myflec/compare/v0.4.1...v0.5.0
[0.4.1]: https://github.com/log0u7/myflec/compare/v0.4.0...v0.4.1
[0.4.0]: https://github.com/log0u7/myflec/compare/v0.3.0...v0.4.0
[0.3.0]: https://github.com/log0u7/myflec/compare/v0.2.0...v0.3.0
[0.2.0]: https://github.com/log0u7/myflec/compare/v0.1.0...v0.2.0
[0.1.0]: https://github.com/log0u7/myflec/releases/tag/v0.1.0
