# Security Policy

## Supported versions

Only the latest release and `main` receive fixes.

## Reporting a vulnerability

Do not open a public issue for security problems.

Use GitHub private vulnerability reporting: repository page -> Security ->
Report a vulnerability. Include reproduction steps, affected versions, and
impact. You will get an acknowledgment within 72 hours.

## Scope

MyFlec runs in every interactive shell and writes into `$HOME`. In scope:

- the installer (`install.sh`, meant to be piped into bash) and the
  `myflec deploy` and `myflec update` paths, which write into `$HOME`;
- `myflec uninstall`, which edits `~/.bashrc` and deletes files of
  `~/.bashrc.d`, `~/.cache/myflec` and `~/.local/state/myflec`;
- `myflec keys-restore`, which extracts an archive into `$HOME` (path
  traversal, members outside `~/.ssh`);
- the backup commands (`myflec init`, `backup`, `restore`), which commit
  and push files of `$HOME` (`myflec backup` stops on a gitleaks finding,
  when gitleaks is installed);
- anything that makes a module run untrusted input as code, leak a secret
  (into the shell history, a log, a commit), or widen file permissions.

Out of scope: the identity templates (`.ssh/`, `.gitconfig`,
`.gitconfig.d/`), which are generic placeholders and never deployed, and
the third-party tools MyFlec only wires (report those upstream).

## Hardening notes

- Secrets are never committed: gitleaks runs in pre-commit and in CI, over
  the whole history, and in `myflec backup` on the lines it commits.
- deploy, update, restore and uninstall back up every file they overwrite
  or remove, under
  `~/.local/state/myflec-backup/`; the identity templates stay out of every
  deploy (`myflec.exclude.lst`).
- Downloads in CI are pinned by checksum.
- Validate inputs at trust boundaries; deny by default.
