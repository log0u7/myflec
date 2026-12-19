# Contributing to MyFlec

Thanks for your interest in improving MyFlec. This project is a personal
dotfiles collection, but suggestions, fixes, and improvements are welcome.

## Ground Rules

- Keep modules self-contained: one tool or concern per `.bashrc.d/*.bash` file.
- Guard every optional tool with `_myflec_has <tool>` (defined by the
  loader), so a missing tool never breaks shell startup.
- Reuse the shared helpers rather than copying their logic:
  `setup_tool_path` for PATH edits, `_myflec_docker_fallback` for
  zero-install tools, `_myflec_completion` for the completion scripts
  tools print, `_dot_git` for the backup repo.
- Never commit secrets, private keys, real hostnames, or personal identities.
  The repository ships anonymized examples only.
- Do not use the em dash character (U+2014). Prefer a colon, comma,
  parentheses, or a plain hyphen where a dash is needed.

## Module Conventions

- Files prefixed with `_` are core modules and are loaded first.
- Start each file with a header comment: `# ~/.bashrc.d/<name>.bash`.
- Prefer functions for logic, aliases for short command mappings.
- Map helper functions to aliases in `_aliases.bash`, not inline.
- Variable names internal to the loader or module setup should be prefixed
  with `_myflec_` to avoid polluting the user environment, and unset when done.

## Commit Conventions

This project follows [Conventional Commits](https://www.conventionalcommits.org/).

Format: `type(scope): description`

**Types**: feat, fix, docs, refactor, chore, ci, test, style, perf

**Scopes**: a module name (`ssh`, `go`, `loader`, `vim`, `python`) or a
cross-cutting concern (`ci`, `readme`, `docs`).

**Rules**:
- Lowercase, imperative mood, no period at the end.
- Use the scope to indicate the affected area (omit if too broad).

Examples:
```
fix(go): export GOPATH and GOBIN
refactor(vim): detect vim subshell via VIMRUNTIME instead of ps
docs(readme): add mermaid load-order graph
feat: add mise and fnox modules with fallback support
```

## Branching Model

- `main`: stable branch. Always releasable.
- Topic branches: `feat/<short-description>`, `fix/<short-description>`,
  `docs/<short-description>`, `chore/<short-description>`.
- Open pull requests or merge requests against `main`.
- Keep commits atomic: one logical fix per commit (squash if needed).

## Versioning and Releases

This project uses [Semantic Versioning](https://semver.org/) (MAJOR.MINOR.PATCH).

- **MAJOR**: breaking changes to module API, load order, or deployment
  mechanism.
- **MINOR**: new features, new modules, new tool integrations.
- **PATCH**: bug fixes, documentation, refactoring without behavior change.

### Release process

`main` only takes squash-merged pull requests (ruleset `protect-main` on
GitHub, no bypass): the release commit goes through one as well, and the
tag goes on the commit that the merge creates.

1. On a `chore/release-X.Y.Z` branch, move the `[Unreleased]` entries of
   `CHANGELOG.md` into a new dated section, leave `[Unreleased]` empty, and
   update the compare links at the bottom (`[Unreleased]` now starts at
   `vX.Y.Z`, plus a new `[X.Y.Z]` line).
2. Open the pull request `chore(release): X.Y.Z`; once CI passes,
   squash-merge it.
3. Tag the squash commit (annotated), from an up-to-date `main`:

   ```bash
   git switch main && git pull --ff-only
   git tag -a vX.Y.Z -m "Release vX.Y.Z"
   ```

4. Push `main` and the tag to every forge. GitHub already has `main`, so
   only the tag lands there, while the GitLab mirror fast-forwards `main`.
   The maintainer's `origin` has one push URL per forge:

   ```bash
   git push origin main vX.Y.Z
   ```

5. Check that each forge has the tag and that GitLab `main` matches GitHub:
   the installer and `myflec update` fall back to GitLab when GitHub is
   unreachable.
6. Publish the GitHub release of the tag, its notes the version's section
   of `CHANGELOG.md` (the page lists releases, not bare tags):

   ```bash
   awk '/^## \[X.Y.Z\]/ { f = 1; next } /^## \[/ { f = 0 } f' CHANGELOG.md >notes.md
   gh release create vX.Y.Z --verify-tag --title vX.Y.Z --notes-file notes.md --latest
   ```

The demo workflow (`.github/workflows/demo.yml`) never pushes to `main`,
so it never races with a release. When `assets/demo.tape` changes on
`main`, it force-pushes the new GIF to the branch `chore/demo-gif` and
opens the pull request, or updates the one already open. That pull
request changes the GIF alone, so no CI runs on it (`paths-ignore` in
`lint.yml`): look at the GIF, then squash-merge it. A run by hand
(`gh workflow run demo.yml --ref <branch>`) renders that branch's tape;
on a branch other than `main` its GIF builds on that branch, so it opens
no pull request and its job summary links the comparison. Opening pull
requests needs the repository setting "Allow GitHub Actions to create
and approve pull requests" (Settings, Actions, General); the default
workflow permissions stay read-only.

## Testing Your Changes

The test and lint tools are pinned in `mise.toml`, the versions both CIs
use. Install them once per clone (mise asks you to trust the file first):

```bash
mise trust && mise install
```

`mise x --` runs a command with those versions, from their install paths.
A shell where mise is activated finds them without it, but a mise shim
breaks under the sandbox `$HOME` of the tests: keep `mise x --` for bats
when your PATH goes through shims.

Before opening a contribution, run a syntax check on every module and
shell file:

```bash
for f in .bashrc.d/*.bash .bashrc.d/loader install.sh .bash_aliases profile; do
    bash -n "$f" || echo "Syntax error: $f"
done
```

Static analysis (`install.sh` is piped into bash by users: lint it too):

```bash
mise x -- shellcheck -x -s bash .bashrc.d/*.bash .bashrc.d/loader install.sh .bash_aliases profile
```

Behavior tests, in a sandbox `$HOME` (`tests/helpers.bash` sets it up):

```bash
mise x -- bats --tap tests/
```

Add a test when a silent regression would cost more than ten minutes to
diagnose (environment wiring, the deploy and backup contracts).

Then verify startup behavior in a clean shell:

```bash
# Should exit 0 and produce no output
HOME=$PWD bash -c '. .bashrc.d/loader'

# Should list every loaded module
HOME=$PWD MYFLEC_DEBUG=1 bash -c '. .bashrc.d/loader'
```

Make sure that:

- No errors appear on startup.
- Tools that are not installed do not produce errors or warnings.
- `MYFLEC_DEBUG` unset leaves startup silent.
- `LANG=C MYFLEC_DEBUG=1 bash -i` shows the ASCII fallback symbol instead
  of the UTF-8 check mark.

For SSH config changes, verify resolution without connecting. A relative
`Include` resolves against `~/.ssh`, so point it at the repo copies first:

```bash
sed "s|^Include config.d/\*|Include $PWD/.ssh/config.d/*|" .ssh/config >/tmp/ssh_config
ssh -F /tmp/ssh_config -G github.com
ssh -F /tmp/ssh_config -G github.com-work
ssh -F /tmp/ssh_config -G gitlab.com
```

For rsync deployment changes, do a dry run on the tracked files (deploy
ships the committed state, never untracked files of the working tree):

```bash
src="$(mktemp -d)" && git checkout-index -a --prefix="$src/" &&
    rsync -avn --exclude-from 'myflec.exclude.lst' "$src/" /tmp/myflec-dryrun/
```

Repo-only files (CI workflows, `.tape`, docs, tests, `.gitignore`) must
NOT appear in the rsync destination; `tests/deploy.bats` checks it.

## Applying Changes to a Running Shell

After updating myflec files on disk, use `myflec reload --full` to pick up
changes to the loader or `_myflec.bash` itself. Plain `myflec reload` only
re-sources module files (aliases, functions, env vars) and will not see
changes to the loader or self-management functions. For a clean state, open
a new shell.

## Reporting Issues

Open an issue on any of the mirrors and include:

- Your distribution and Bash version (`bash --version`).
- The module involved.
- Steps to reproduce the problem.
