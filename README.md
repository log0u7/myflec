# MyFlec

[![License: MIT](https://img.shields.io/badge/License-MIT-blue.svg)](LICENSE)
[![Shell](https://img.shields.io/badge/Shell-Bash-4EAA25?logo=gnu-bash&logoColor=white)](https://www.gnu.org/software/bash/)
[![Platform](https://img.shields.io/badge/Platform-Linux-FCC624?logo=linux&logoColor=black)](https://kernel.org/)
[![Prompt](https://img.shields.io/badge/Prompt-Starship-DD0B78?logo=starship&logoColor=white)](https://starship.rs/)
[![Env](https://img.shields.io/badge/Env-Direnv-333333?logo=direnv&logoColor=white)](https://direnv.net) [![Secrets](https://img.shields.io/badge/Secrets-fnox-000000)](https://fnox.jdx.dev)
[![Maintained](https://img.shields.io/badge/Maintained-yes-brightgreen)](https://github.com/log0u7/myflec)

My Favorite Linux Environment Configuration.

![MyFlec demo](assets/demo.gif)

A modular Bash configuration: small modules loaded by a loader, plus Git and
SSH identity templates. Every optional tool is guarded by an availability
check, so MyFlec degrades gracefully when a tool is not installed.

Everything is driven by one command: `myflec`.

## Table of Contents

- [Install](#install)
- [Update](#update)
- [Uninstall](#uninstall)
- [The myflec command](#the-myflec-command)
- [Backup and restore](#backup-and-restore)
- [SSH keys backup](#ssh-keys-backup)
- [Tools](#tools)
- [Modules](#modules)
- [SSH and Git identities](#ssh-and-git-identities)
- [Troubleshooting](#troubleshooting)
- [Contributing](#contributing)
- [Repositories](#repositories)
- [License](#license)

## Install

One line:

```bash
curl -fsSL https://raw.githubusercontent.com/log0u7/myflec/main/install.sh | bash
exec bash
```

That is all. The installer shows what it will change and asks before doing
anything.

### Read the script first

Piping a script into bash means trusting it blindly. To review it:

```bash
curl -fsSLO https://raw.githubusercontent.com/log0u7/myflec/main/install.sh
less install.sh
bash install.sh
```

### From a clone

To hack on MyFlec, or without curl:

```bash
git clone https://github.com/log0u7/myflec ~/myflec
bash ~/myflec/install.sh -C ~/myflec
```

### Requirements

Linux with Bash 4.4 or later (CI tests Bash 5), `git`, `rsync` and `tar`.
The loader hooks into a Debian-style `~/.bashrc`; on Fedora and RHEL, see
[Troubleshooting](#troubleshooting).

### What the installer does

- checks that `git`, `rsync` and `tar` are available;
- fetches MyFlec (GitHub, then GitLab if unreachable);
- runs `myflec deploy`: shows a dry run, asks for confirmation, backs up
  every file it overwrites under `~/.local/state/myflec-backup/<date>/`,
  then checks the SSH and git identity setup (warnings only);
- adds the loader to `~/.bashrc`, once.

It never installs the identity templates (`.ssh/`, `.gitconfig`,
`.gitconfig.d`): they are generic placeholders, see
[SSH and Git identities](#ssh-and-git-identities). `--yes` skips the
confirmation, for unattended installs (`curl ... | bash -s -- --yes`).

## Update

When an update is available, a new shell tells you:

```
myflec: update available (3 change(s) since 8b237ad), run 'myflec update'
```

Then:

```bash
myflec update
exec bash
```

`update` lists the changes since your version and what it will do, asks,
then updates `~/.bashrc.d` only, never your configuration files
(`.gitconfig`, `.ssh/`, prompt, aliases):

- a module you never changed is updated, or removed if MyFlec dropped it;
- a module you changed is kept as is. If MyFlec changed it too, the new
  version lands next to it as `<file>.myflec-new` (not loaded) for you to
  merge;
- your own modules are never touched;
- every replaced or removed file is backed up under
  `~/.local/state/myflec-backup/<date>/`.

If your [backup](#backup-and-restore) tracks `~/.bashrc.d`, `update` first
refuses to run while it holds unsaved changes of yours, and reminds you to
run `myflec backup` afterwards.

### Update check

The check never slows your shell down: a new interactive shell only reads a
local file, and at most once a day a background job fetches MyFlec to count
the changes to the modules. The result shows up in the next shell, so a
release made after the day's check shows up the next day. `myflec status`
and `myflec update` do not wait: they ask the mirrors at once (about a
second). Nothing is ever installed without `myflec update`.

### Settings

| Variable | Effect |
|---|---|
| `MYFLEC_NO_UPDATE_CHECK=1` | Disable the update check (also off when `CI` is set) |
| `MYFLEC_URL=<url> [<url>...]` | Fetch MyFlec from these git URLs instead of the mirrors |
| `MYFLEC_REPO=<clone>` | Use a local clone (pulled on update) instead of fetching; disables the check |

The online copy lives in `~/.cache/myflec/repo` and can be deleted at any
time. `-C <clone>` on `deploy` or `update` works like `MYFLEC_REPO` for one
run.

## Uninstall

```bash
myflec uninstall
exec bash
```

`uninstall` lists what it will do, asks, then:

- removes the loader hook from `~/.bashrc`: the exact block the installer
  added. If that block was edited, or `~/.bashrc` loads MyFlec some other
  way, it changes nothing and shows the lines to remove by hand;
- removes from `~/.bashrc.d` the files MyFlec shipped, the modules you
  changed included (your version goes to the backup), and the
  `.myflec-new` files that `update` left. Your own modules, files MyFlec
  never shipped, stay, and so does `~/.bashrc.d` for them;
- removes the online copy and the completion cache (`~/.cache/myflec`),
  and the state (`~/.local/state/myflec`).

Before the first change, it copies everything it removes, and
`~/.bashrc`, under `~/.local/state/myflec-backup/<date>-uninstall/`: a
failed copy stops it. It never touches your backup repo (`~/.dotfiles`),
`~/.ssh`, `~/.gitconfig*`, `~/.bash_aliases`, `~/.config` (your settings
in `~/.config/myflec` included) or the earlier backups. `--yes` skips the
question. To tell MyFlec's files from yours, it reads the history of
MyFlec in the online copy, fetched only if it is missing, or in a clone
given with `-C <clone>` (offline).

Files that `deploy` replaced (for instance `~/.bash_aliases` or
`~/.config/starship.toml`) stay as `deploy` left them: their previous
version is under `~/.local/state/myflec-backup/<date>/`, and `uninstall`
lists it. To reinstall later, see [Install](#install).

Without the `myflec` command, by hand (this also deletes your own modules
in `~/.bashrc.d`):

```bash
sed -i '/# include loader/,/^fi$/d' ~/.bashrc   # remove the loader hook
rm -rf ~/.bashrc.d ~/.cache/myflec ~/.local/state/myflec
```

## The myflec command

| Command | What it does |
|---|---|
| `myflec status` | State summary: update, modules, aliases, agent, dotfiles, keysbackup |
| `myflec status --modules` | The same summary, plus the loaded modules list |
| `myflec doctor` | Health check, read-only: hook, version, modules, tools, PATH, identities, backup |
| `myflec reload [--full]` | Re-source modules in the current shell (`--full`: the whole loader) |
| `myflec enable <module>...` | Load tool modules again (undo `disable`) |
| `myflec disable <module>...` | Stop loading tool modules: their files stay, and `update` keeps them current |
| `myflec deploy [-C repo] [--yes]` | Install everything into `$HOME` (dry run, confirm, backup, checks) |
| `myflec update [-C repo] [--yes]` | Update `~/.bashrc.d`, keeping your changes |
| `myflec uninstall [-C repo] [--yes]` | Remove MyFlec (dry run, confirm, backup); your own modules stay |
| `myflec init <url> [<url>...]` | Create the backup repo, extra URLs become push targets |
| `myflec add <path>...` | Start tracking files in the backup |
| `myflec rm <path>...` | Stop tracking files (they stay on disk) |
| `myflec submodule add <url> <path>` | Track an embedded git repo |
| `myflec submodule update` | Init and update embedded repos |
| `myflec backup [message]` | Commit tracked changes and push to every remote |
| `myflec restore <url>` | Restore a backup into `$HOME` (new machine) |
| `myflec sync` | Pull the latest backup |
| `myflec changes` | Show changes in tracked files |
| `myflec files` | List tracked files |
| `myflec remote [add\|rm <url>]` | List, add or remove push targets |
| `myflec keys-backup [message]` | Seal `~/.ssh` in an age archive, commit and push it |
| `myflec keys-restore <archive> [--force]` | Decrypt a keys archive into `$HOME` |
| `myflec version` | The installed version, offline (`--version`, `-V`) |
| `myflec help` | Show help |

`myflec` completes with Tab: subcommands, flags, module names for `enable`
and `disable`, files for `add` and `rm`, `.age` archives for `keys-restore`.

### Status output

`myflec status` shows a state summary, one line per concern (labels are
padded, values read-only):

```text
MyFlec v0.12.1 (~/.bashrc.d)

update          up to date
modules         43 (7 cores, 36 tools)
aliases         224 defined
agent           platform agent (SSH_AUTH_SOCK kept)
dotfiles        ~/.dotfiles (3 push targets, clean)
keysbackup      2 archives (last 2026-12-16)
```

- First line: the installed version (`git describe` of the installed
  commit, e.g. `v0.12.1-3-g1a2b3c4` between releases).
- `update`: `status` asks the mirrors now: `up to date`, or the pending
  change count with the exact command to run. Offline, the last check of
  the installed version and when it ran (`up to date (checked 09:44,
  offline)`, a date when older than today), or `unknown (no mirror
  reachable)`. `check off` with `MYFLEC_NO_UPDATE_CHECK`, `CI` or
  `MYFLEC_REPO`.
- `aliases`: the aliases MyFlec defines (yours are not counted).
- `agent`: the wiring the cascade resolved - `platform agent
  (SSH_AUTH_SOCK kept)`, `systemd socket`, `keychain` or `none` (see
  [SSH agent](SSH.md#ssh-agent-headless) in SSH.md).
- `dotfiles`: the backup repo, its push targets, and `dirty` when tracked
  files changed since the last backup.
- `keysbackup`: `N archives (last date)`, `ready (no archive yet)` when
  the config is set but nothing was sealed yet, or `unconfigured`.

The loaded modules list ships with the summary using
`myflec status --modules`.

`myflec reload` keeps shell hooks intact. Use `--full` only after changing
the loader or `_myflec.bash` itself (hooks may then accumulate, a new shell
is cleaner).

### Doctor output

`myflec doctor` checks the install and changes nothing. Each line is marked
`OK`, `WARN` (it works, but needs a look), `FAIL` (it is broken) or `INFO`
(for your information only):

```text
MyFlec doctor (~/.bashrc.d)

OK    hook            ~/.bashrc sources the loader
WARN  version         v0.12.1, 3 change(s) available: myflec update
OK    modules         the loader and 43 modules pass bash -n
INFO  disabled        opencode
OK    tools           43 of 46 optional tools found
INFO  not installed   gitleaks (dotfiles), keychain (ssh), poetry (python)
OK    mise            activated
OK    PATH            ~/.local/bin on PATH
OK    completions     5 entries cached, none stale
OK    ssh github.com  ~/.ssh/github.com_perso_ed25519
OK    ssh gitlab.com  ~/.ssh/gitlab.com_perso_ed25519
OK    git identity    Jane Doe <jane@example.com>
OK    dotfiles        origin git@github.com:user/dotfiles.git,
                      origin git@gitlab.com:user/dotfiles.git
OK    keysbackup      ready, archives in ~/.local/share/myflec/keys-backup

0 failures, 1 warning.
```

- `hook`: `~/.bashrc` sources the loader. A warning when it also sources
  every file of `~/.bashrc.d` (the Fedora and RHEL loop, see
  [Troubleshooting](#troubleshooting)).
- `version`: the installed version, and what the last update check found.
- `modules`: the loader and every module file pass `bash -n` (a broken
  disabled module is only a warning: it does not load). `disabled` lists
  the modules `myflec disable` turned off, `merge` the `.myflec-new` files
  that `update` left next to your changes.
- `tools`: the optional tools the loaded modules look for. A missing one
  is no error, its modules just stay idle: `not installed` lists them, each
  with the modules that would use it.
- `mise`: activated in this shell (in an interactive shell only).
- `PATH`: `~/bin` and `~/.local/bin`, when they exist, are on `PATH`.
- `completions`: stale entries of the completion cache (a tool upgraded,
  moved or removed since).
- `ssh github.com`, `ssh gitlab.com`, `git identity`: the checks `deploy`
  runs at its end. One `IdentityFile` that `ssh -G` resolves exists, and
  `user.name` and `user.email` are set.
- `dotfiles`: the backup repo, its remotes and push targets, and the
  commits that no push carried yet.
- `keysbackup`: once configured, what `myflec keys-backup` needs (`age`,
  the backup repo, an archive directory your `~/.gitignore` lets in). A
  failure when the backup tracks the age private key.

The exit status is 1 when a check fails, 0 otherwise. Without the loader
hook, new shells have no `myflec` command: load it by hand with
`. ~/.bashrc.d/loader`, then run `myflec doctor`.

## Backup and restore

Disaster recovery (a lost machine, the cross-host exchange of the age
decryption keys, the per-machine repo convention) is documented in
[DR.md](DR.md).

`deploy` installs MyFlec. Backup versions **your own** live configuration,
in a private repo distinct from MyFlec.

### First time

The backup ignores everything in `$HOME` but the paths you whitelist in
`~/.gitignore`. That file must not be your global ignore file, which every
repo reads: the `*` below would hide their new files. Check that
`git config --show-origin core.excludesFile` prints nothing, or another
file; if it prints `~/.gitignore` (or its full path), move your global
rules to another file, such as `~/.config/git/ignore` (git's default), and
update or remove the setting in the file shown.

```bash
myflec init git@github.com:user/dotfiles.git

# Whitelist what you want to track: ignore everything, then re-include
# .gitignore itself, each file, and each directory with its contents.
# Appended (>>): an existing ~/.gitignore keeps its lines.
cat >> ~/.gitignore <<'EOF'
*
!.gitignore
!.gitconfig
!.bashrc.d/
!.bashrc.d/**
EOF

myflec add .gitignore .bashrc.d .gitconfig
myflec backup "initial commit"
```

### Every day

```bash
myflec changes                              # what changed
echo '!.config/' >> ~/.gitignore            # whitelist a new file:
echo '!.config/foo.toml' >> ~/.gitignore    # each parent dir, then itself
myflec add .config/foo.toml                 # track it
myflec backup "update foo"                  # commit and push everywhere
```

`*` matches at every depth and git never looks inside an ignored
directory: a file deeper in `$HOME` can be added only once each of its
parent directories is whitelisted too.

When [gitleaks](https://github.com/gitleaks/gitleaks) is installed,
`myflec backup` scans the lines it is about to commit and stops if it finds
a secret (a token in a config file, say): nothing is committed or pushed,
and the findings are shown redacted. Only added lines are scanned, so
removing a secret is never blocked. For a false positive, run
`MYFLEC_NO_SECRET_SCAN=1 myflec backup`.

### New machine

```bash
myflec restore git@github.com:user/dotfiles.git
```

Files that would be overwritten are first copied under
`~/.local/state/myflec-backup/<date>-restore/`; the path is printed.
Submodules, if any, are restored too.

To stop tracking a file without deleting it: `myflec rm <path>`.

### Embedded repos

A git repo living in `$HOME` (myflec itself, a vim plugin set...) is
tracked as a submodule, by URL rather than by content:

```bash
myflec submodule add https://github.com/log0u7/myflec myflec
myflec backup "track myflec"
myflec submodule update         # resync after a pull or on another machine
```

### Several forges

```bash
myflec remote add git@gitlab.com:user/dotfiles.git
myflec remote                   # verify
myflec remote rm git@gitlab.com:user/dotfiles.git
```

`myflec init` accepts several URLs at once to the same effect.

### How it works

The backup is a git bare repo at `~/.dotfiles` whose work tree is `$HOME`:
no symlinks, no copies. For anything `myflec` does not cover, `dot` is
plain git on that repo (`dot log`, `dot diff`) and exists only once the
repo is created. Untracked files are hidden from status, and the `.gitignore`
whitelist prevents committing sensitive data by accident.

### Compatibility

The former `dotfiles-*` functions and the raw `dot` (git) commands still
work:

| Former | Now |
|---|---|
| `dotfiles-init` | `myflec init` |
| `dotfiles-backup` | `myflec backup` |
| `dotfiles-restore` | `myflec restore` |
| `dotfiles-sync` | `myflec sync` |
| `dotfiles-status` | `myflec changes` |
| `dotfiles-list` | `myflec files` |
| `dotfiles-remotes` | `myflec remote` |
| `dotfiles-addbackup` | `myflec remote add` |
| `dotfiles-removebackup` | `myflec remote rm` |
| `myflec backup --init` | `myflec init` |
| `dot add <path>` | `myflec add <path>` |
| `dot rm --cached <path>` | `myflec rm <path>` |
| `dot submodule add <url> <path>` | `myflec submodule add <url> <path>` |
| `dot submodule update --init` | `myflec submodule update` |

## SSH keys backup

The [backup](#backup-and-restore) tracks configuration files, never private
keys: they must not sit in plain text in a git repo. But losing them means
re-issuing every identity, so `myflec keys-backup` seals `~/.ssh` in an age
archive, commits it to the backup repo and pushes it to every remote. The
archive is useless without the age private key, which stays off the repo.

### First time

1. Generate a dedicated age keypair. Do not reuse a key already shared with
   a project, and keep the private key file out of the machine it protects
   (password manager or paper):

   ```bash
   mkdir -p -m 700 ~/.config/age
   age-keygen -o ~/.config/age/ssh-keys-backup.key
   ```

2. Configure the recipient from the template:

   ```bash
   mkdir -p ~/.config/myflec
   cp <myflec-clone>/keys-backup.conf.example ~/.config/myflec/keys-backup.conf
   $EDITOR ~/.config/myflec/keys-backup.conf
   ```

3. Whitelist the config and the archive directory in your backup
   `~/.gitignore`, each parent directory included, then track the config:

   ```bash
   printf '%s\n' >> ~/.gitignore \
       '!.config/' '!.config/myflec/' '!.config/myflec/keys-backup.conf' \
       '!.local/' '!.local/share/' '!.local/share/myflec/' \
       '!.local/share/myflec/keys-backup/' \
       '!.local/share/myflec/keys-backup/*.age'
   myflec add .config/myflec/keys-backup.conf
   ```

4. Create the first archive and push it:

   ```bash
   myflec keys-backup "initial keys archive"
   ```

The archive lands in `~/.local/share/myflec/keys-backup/` by default
(`KEYSBACKUP_DEST` moves it). Verify it round-trips before trusting it:

```bash
age -d -i ~/.config/age/ssh-keys-backup.key \
    ~/.local/share/myflec/keys-backup/ssh-keys-*.tar.gz.age | tar -tzf - | head
```

### Every day

```bash
myflec keys-backup              # new dated archive, commit, push
```

One archive per day of use: run it after adding or rotating a key.

### New machine

```bash
myflec restore git@github.com:user/dotfiles.git
myflec keys-restore ~/.local/share/myflec/keys-backup/ssh-keys-<date>.tar.gz.age
```

Existing files are never overwritten without `--force`. The identity file
defaults to `~/.config/age/ssh-keys-backup.key` (`KEYSBACKUP_IDENTITY`
moves it): restore it from your password manager first.

### What stays out

The archive leaves out `known_hosts`, `known_hosts.old` and
`authorized_keys`, which hold no secret and can travel in the plaintext
backup, and the `cm-*` control sockets, which are runtime state.

### Partial restore and oops recovery

You do not have to restore everything to get one file back.

**One config file, from the dotfiles repo** (configs are tracked in clear
text, so git history is enough):

```bash
# see every version of a file
dot log --oneline -- .gitconfig.d/github

# print the version from the last commit
dot show HEAD:.gitconfig.d/github

# print the version from before a given commit
dot show <commit>~1:.gitconfig.d/github

# restore it in place
dot checkout <commit> -- .gitconfig.d/github
```

**One key file, from a keys archive** (the archive is age-encrypted, the
identity file is required):

```bash
# list what is inside without extracting
age -d -i ~/.config/age/ssh-keys-backup.key \
    ~/.local/share/myflec/keys-backup/ssh-keys-<date>.tar.gz.age \
    | tar -tzf -

# extract one key into a private temp directory (never straight into ~/.ssh)
cd "$(mktemp -d)"
age -d -i ~/.config/age/ssh-keys-backup.key \
    ~/.local/share/myflec/keys-backup/ssh-keys-<date>.tar.gz.age \
    | tar -xzf - .ssh/github.com_perso_ed25519

# review, then move by hand into ~/.ssh/
```

**Everything is wrong, roll back the whole `$HOME` config** to the last
backup: `dot stash` puts every tracked file back to its last committed
version and keeps your current changes aside (`dot stash pop` brings them
back). To go back further, find the commit with `dot log`, then
`dot checkout <commit> -- <path>`. `myflec restore` is for a new machine:
it refuses to run while `~/.dotfiles` exists.

## Tools

### Quick reference

| Need | Command | Tool |
|---|---|---|
| Search file contents | `rg pattern` | ripgrep |
| Find files by name | `fd name` | fd |
| Show a file with colors | `catp file` | bat |
| Fuzzy history / files | `Ctrl-R` / `Ctrl-T` | fzf, atuin |
| Highlighting, suggestions as you type | automatic | ble.sh |
| Jump to a directory | `z project` | zoxide |
| Git TUI | `lgit` | lazygit |
| Git diff with colors | `git diff` | delta |
| Read Markdown | `md README.md` | glow |
| Query Markdown / YAML / JSON | `mdq`, `yq`, `jq` | mdq, yq, jq |
| JavaScript packages | `bin`, `ba zod`, `brun dev`, `bx` | bun |
| Containers | `ctop`, `lazydocker`, `dive` | docker or podman |
| Kubernetes | `kgp`, `kctx prod`, `kns team` | kubectl, kubectx, kubens |
| Forges | `gh`, `glab` | GitHub / GitLab CLI |
| Infrastructure as code | `tfp`, `tgp` (plan) | tofu or terraform, terragrunt |
| Short man pages | `tldr tar` | tldr |
| Enter a flake's dev shell | `nxd`, `nfu` (update) | nix |
| Per-directory env | automatic on `cd` | direnv, mise, fnox |
| Run in the Ruby bundle | `be rspec`, `bi` | bundler |

### Install

Native tools, through [mise](https://mise.jdx.dev/):

```bash
mise use -g starship lsd bat ripgrep fd fzf zoxide lazygit gh glab delta atuin direnv tlrc uv
mise use -g kubectl helm kustomize kubectx kubens  # for Kubernetes work
mise use -g terraform opentofu terragrunt  # for infrastructure as code
```

`glow`, `yq`, `jq`, `mdq`, `ctop`, `lazydocker`, `dive` and `sherlock` need
no install: without a native binary, they run in a container on first use,
through Docker, or Podman when Docker is absent.
`MYFLEC_CONTAINER_ENGINE=docker` (or `podman`) forces the engine; the tools
are then left out when that engine is missing.

- File tools mount the current directory, so they only see files under
  `$PWD` (pipes work).
- Containers that write files run as you: what `yq -i` rewrites, the
  results `sherlock` saves in the current directory and the lazydocker
  config (`~/.config/lazydocker`) belong to you, not to root. Rootless
  Podman maps you to the same user in the container (`--userns=keep-id`).
- `ctop`, `lazydocker` and `dive` drive the engine through its API socket.
  Podman serves one once you enable it, and they tell you so until then:
  `systemctl --user enable --now podman.socket`.

[ble.sh](https://github.com/akinomyoga/ble.sh) highlights the command line
and suggests from your history as you type. Install it once with the
commands below: MyFlec loads it in every new interactive shell, with
nothing to add to `~/.bashrc`. They install the build MyFlec is tested
with, nightly `20261031+1529427`, checked by its SHA256: ble.sh's last
releases (0.3.4 and 0.4.0-devel3) date from 2023 and break the fzf
integration.

```bash
(
    cd "$(mktemp -d)" || exit
    curl -fsSLo ble.tar.xz https://github.com/akinomyoga/ble.sh/releases/download/nightly/ble-nightly-20261031%2B1529427.tar.xz
    echo "d80197ac0733872d1795134df8cd252d07f49813996312da0e40827e9abc451c  ble.tar.xz" | sha256sum -c - &&
        tar -xJf ble.tar.xz --strip-components=1 &&
        bash ble.sh --install ~/.local/share
)
```

Its settings go in `~/.blerc`. The first shell that loads ble.sh without
one (nor `~/.config/blesh/init.sh`) writes it from `~/.bashrc.d/blerc.default`:
the tokyonight color scheme, `ls` colors for filenames, no `[ble: exit N]`
or elapsed-time lines (the prompt shows both), shared history and a visual
bell. It is yours from then on, never replaced; delete it to get the
current default back. `myflec disable blesh` turns ble.sh off.

[starship](https://starship.rs/), the prompt, needs a Nerd Font. Also
expected: `most`, and optionally `docker` or `podman`, `byobu`,
[fnox](https://fnox.jdx.dev/).

### Mise and fnox

- **mise** manages runtimes, env vars and tasks from `mise.toml`. When it is
  installed, NVM and rustup stay off and mise manages Go; otherwise NVM and
  rustup take over transparently, and the distribution's Go gets its
  `go install` directory on `PATH`. MyFlec never sets `GOROOT`: put a Go
  unpacked by hand on `PATH` yourself. Global npm tools go through mise
  too (`mise use -g npm:<package>`); only a system npm, without mise,
  installs them in `~/.npm-global`. Aliases: `miu` (use), `mii`
  (install), `mir` (run), `miex` (exec), `mil` (list). Template:
  [mise.toml.example](mise.toml.example).
- **fnox** loads secrets (age-encrypted in git, or from a cloud or password
  manager backend) when entering a directory with a `fnox.toml`. Aliases:
  `fns` (set), `fng` (get), `fnl` (list), `fne` (exec). Template:
  [fnox.toml.example](fnox.toml.example).

### Coexistence

- fzf and atuin both bind Ctrl-R: atuin keeps it with fzf 0.66 or later
  (an older fzf takes it, and so does fzf's ble.sh integration); fzf keeps
  Ctrl-T and Alt-C.
  Atuin up-arrow needs bash-preexec or ble.sh.
- `cat` is never overridden: use `catp` for bat.
- `ls` is lsd when lsd is installed, and `lt` shows a tree: `command ls`
  runs the plain one.
- `GIT_PAGER=delta` is set only when delta is installed.
- `lgit` (lazygit) and `git lg` (git alias) do not clash.
- ble.sh loads before the tools that hook into the line editor and
  attaches at the first prompt: atuin runs its hooks through ble.sh (the
  up arrow needs no bash-preexec then), fzf's key bindings and completion
  come from ble.sh's own fzf integration once the prompt is idle, and
  starship, direnv and fnox keep their hooks. A ble.sh you load yourself
  before MyFlec is left as is.
- terraform and tofu: one set of `tf` aliases runs either, see
  [Terraform or OpenTofu](#terraform-or-opentofu).
- Docker and Podman both installed: Docker runs the zero-install tools,
  unless `MYFLEC_CONTAINER_ENGINE=podman`. Set it too when `docker` is
  Podman's emulation (podman-docker), so that Podman gets its own options.
  The `docker.bash` aliases (`d`, `dps`, `dco`...) need a `docker` command.

### Terraform or OpenTofu

OpenTofu is a drop-in replacement for Terraform, so the `tf` aliases (`tf`,
`tfi`, `tfp`, `tfa`, `tff`, `tfv`, `tfo`) run one or the other. At each
call, `tf` picks:

1. `MYFLEC_TF`, when it is set: `terraform` or `tofu`;
2. else the tool that initialized the project: its `.terraform.lock.hcl`
   names where the providers came from (`registry.opentofu.org` for tofu,
   `registry.terraform.io` for terraform), in the current directory or the
   one `-chdir=` gives;
3. else the one installed, tofu when both are.

A project gets its lock file from its first `init`: until then, `tfi`
runs the third choice, and the lock file it writes settles the next ones.
To start a project with terraform while tofu is installed too, run
`MYFLEC_TF=terraform tfi` once. A lock file that names a tool missing
from this machine is skipped, as if there were none.

`tf version` tells which one runs. To prefer terraform everywhere, set it
in `~/.bashrc`; for one project, in its `.envrc` (direnv) or `mise.toml`
(`[env]`):

```bash
export MYFLEC_TF=terraform
```

Tab completion of `tf` follows the same choice. `terraform` and `tofu`
stay available as they are. Terragrunt picks its own (`--tf-path`).

## Modules

The `profile` snippet in `~/.bashrc` sources `.bashrc.d/loader`, which loads
core modules (`_*.bash`) then tool modules (`*.bash`), each in alphabetical
order (`blesh.bash` first among the tools: ble.sh must be in place before
the others hook into the line editor), then starts Starship. It first puts
`~/.local/bin` and `~/bin` on `PATH` when they exist: in a login shell (SSH, `bash -l`), the stock
`~/.profile` adds them only after running `~/.bashrc`, and the modules would
miss the tools installed there, mise included.

To turn a tool module off, run `myflec disable docker opencode` rather than
deleting its file (`myflec update` would put it back). The loader skips the
modules named in `~/.config/myflec/disabled`, one per line (`#` comments
allowed): back that file up with your dotfiles to share the choice between
machines. `myflec enable docker` loads one again. Core modules always load.
`myflec status` counts the disabled modules, `myflec status --modules`
lists them, and `MYFLEC_DEBUG=1` names them at startup.

| Module | Role |
|---|---|
| `_aliases.bash` | Short aliases for core helpers (`calc`, `mkcd`, `extract`, `myflec`) |
| `_config.bash` | Locale (`MYFLEC_LANG`), history, pager, colors, TERM |
| `_dotfiles.bash` | Backup toolbox behind `myflec init/backup/restore/...`, `dot` alias |
| `_functions.bash` | Core helpers (`setup_tool_path`, `mkcd`, `extract`, `calc`, GPG, host search) |
| `_keysbackup.bash` | Age-encrypted `~/.ssh` archive behind `myflec keys-backup/keys-restore` |
| `_myflec.bash` | The `myflec` command |
| `_shopts.bash` | Bash `shopt` options |
| `mise.bash`, `fnox.bash` | Activation, hooks, aliases, completion |
| `blesh.bash` | [ble.sh](https://github.com/akinomyoga/ble.sh) when installed, in interactive shells on a terminal: attached at the first prompt |
| `nix.bash` | Nix flakes aliases: `nxd` (develop), `nxb` (build), `nxr` (run), `nxs` (shell), `nfu` (flake update); the completion Nix ships, if bash-completion has not loaded it. With nix-direnv, `use flake` in an `.envrc` enters the dev shell on `cd` (`direnv.bash` hooks direnv) |
| `bat`, `ripgrep`, `fzf` (with fd), `zoxide`, `direnv`, `atuin`, `lazygit`, `delta`, `tldr`, `lsd` | Modern CLI integration |
| `glow`, `mdq`, `yq`, `jq`, `sherlock`, `ctop`, `dive`, `lazydocker` | Zero-install tools: the native binary, else a Docker or Podman container |
| `docker.bash` | Docker env and aliases (`d`, `dps`, `dco`...) |
| `kubernetes.bash` | kubectl, helm and kustomize completion; `k` (completed like kubectl), short kubectl aliases (`kg`, `kgp`, `kaf`, `kl`, `keti`...) and `hin`, `hup`, `hun` for helm; `kctx` and `kns` switch context and namespace, through kubectx and kubens when installed, else `kubectl config` |
| `forge-cli.bash` | `gh` and `glab` completion and aliases |
| `bun.bash` | Bun completion and aliases: `bin` (install), `ba`, `bad` (add, `-d`), `brm` (remove), `brun` (run), `bx` (bunx), `bt` (test); the official installer's `~/.bun/bin` joins `PATH` when bun is not on it |
| `python`, `go`, `rust`, `nodejs` | Language aliases, fallback version managers when mise is absent |
| `ruby.bash` | gem and bundler aliases: `gein`, `geun`, `geli`, `be` (bundle exec), `bi`, `bu`, `bout`; the gem paths stay mise's (or the distribution's) |
| `ssh.bash` | SSH agent wiring (systemd socket, keychain), key generation (`sshkg`, `sshadd`): `fSshKeygen <email>` generates an Ed25519 key, `fSshKeygen --rsa <email>` adds an RSA 4096 one; an existing key is never overwritten |
| `terraform.bash` | terraform, tofu and terragrunt complete themselves (nothing runs at startup); `tf`, `tfi`, `tfp`, `tfa`, `tff`, `tfv`, `tfo` (init, plan, apply, fmt, validate, output) run tofu or terraform, see [Terraform or OpenTofu](#terraform-or-opentofu); `tgi`, `tgp`, `tga`, `tgv`, `tgo` for terragrunt |
| `vim.bash`, `byobu.bash`, `opencode.bash` | Editor, multiplexer, AI agent env |

`.bash_aliases` is sourced by the stock Debian/Ubuntu `.bashrc` and kept
separate on purpose.

`_config.bash` sets `LANG` to `MYFLEC_LANG` (default `fr_FR.UTF-8`) when
the system provides that locale. To keep your system locale, or pick
another one, set it in `~/.bashrc` above the MyFlec lines:

```bash
export MYFLEC_LANG=            # keep the system locale
export MYFLEC_LANG=en_US.UTF-8 # or choose one (ignored if not installed)
```

Set `MYFLEC_DEBUG=1` to print one line per loaded module at startup:

```bash
MYFLEC_DEBUG=1 bash -i
```

## SSH and Git identities

The repo ships generic templates for `.ssh/config`, `.ssh/config.d/`,
`.gitconfig` and `.gitconfig.d/`, built on two independent axes:

- **who you commit as**: chosen by the repository location or remote
  (`includeIf` in `.gitconfig`);
- **which key pushes**: chosen by the SSH host alias in the remote URL
  (`git@github.com-work:org/repo`).

GitHub and GitLab go through SSH over port 443 by default.

These templates are never deployed by `myflec deploy`: adapt and copy them
yourself. Details, bastions, tunnels and multiplexing are in
[SSH.md](SSH.md) and [GIT-IDENTITY.md](GIT-IDENTITY.md).

## Troubleshooting

- **Startup is silent, a module seems missing**: `myflec doctor`, then
  `MYFLEC_DEBUG=1 bash -i`. If `myflec` itself is not found, run
  `. ~/.bashrc.d/loader` first: `myflec doctor` then tells what is wrong.
- **A completion is stale after a tool upgrade**: the completion scripts
  that tools print (npm, gh, glab, mise, fnox, kubectl...) are cached in
  `~/.cache/myflec/completions` (running them at every start cost about
  200 ms) and rebuilt when the tool's binary changes (`myflec doctor`
  lists the stale ones); through a mise shim the path never changes, so
  `rm -r ~/.cache/myflec/completions`.
- **vim fails with `No module named '_contextvars'`**: `PYTHONHOME` points
  to a mise or pyenv tree. `python.bash` unsets it in the shell; for vim,
  add `call setenv('PYTHONHOME', v:null)` to `~/.vim/vimrc`.
- **`git push` hangs on a restricted network**: port 22 is blocked; check
  `ssh -G github.com | grep -E 'hostname|port'` (expected: port 443).
- **`_myflec_has: command not found` at startup (Fedora, RHEL)**: the
  stock `~/.bashrc` of these distributions sources every file of
  `~/.bashrc.d` itself (`for rc in ~/.bashrc.d/*`), modules included.
  Remove that loop: the MyFlec loader loads the modules, in order. The
  installer warns when it finds it.

## Contributing

Contributions are welcome: read [CONTRIBUTING.md](CONTRIBUTING.md) first.
History is in [CHANGELOG.md](CHANGELOG.md).

## Repositories

| Forge | URL |
|---|---|
| GitHub | https://github.com/log0u7/myflec |
| GitLab | https://gitlab.com/log0u7/myflec |

## License

Released under the MIT License. See [LICENSE](LICENSE).
