## Summary

What changes, and why.

## Tests

How you checked it: the validation commands below, plus a bats test in
`tests/` when a silent regression would cost more than ten minutes to
diagnose (environment wiring, the backup and restore contracts).

## Linked issue

`Fixes #...` or `Refs #...`, or a short rationale when there is no issue.

## Checklist

- [ ] `bash -n` and `shellcheck -x` pass (modules, `install.sh`, `.bash_aliases`, `profile`)
- [ ] `bats --tap tests/` passes
- [ ] Startup stays silent: `HOME=$PWD bash -c '. .bashrc.d/loader'`
- [ ] `CHANGELOG.md` updated under `[Unreleased]`
- [ ] Docs updated when a command, module or setting changed
- [ ] One logical change per commit (Conventional Commits)
