# Disaster recovery: host keys and dotfiles

Reference for recovering a machine's secrets and configuration when the
machine (or its disk) is lost. Covers the per-machine dotfiles repo
convention and the cross-host exchange of the age decryption keys.

## Purpose

MyFlec backs up two things per machine: the configuration (a git bare
repo at ~/.dotfiles, pushed to one or more forges) and the SSH private
keys (age-sealed archives, committed to the same repo). Both backups
are useless if the only copy of the age decryption key dies with the
machine. The cross-host exchange below removes that single point of
failure: each machine holds the other's decryption key, sealed to its
own recipient.

## Per-machine dotfiles repos

One repository per machine, named after the machine, mirrored to every
forge you use:

  <provider>/<username>/dotfiles-<hostname>

- provider: github, gitlab, forgejo, ... (one repo per provider, all
  kept in sync by myflec's multi-push)
- hostname: the machine name (dotfiles-ricinus, dotfiles-aconitum, ...)

Setup on a new machine:

  myflec init git@github.com:<user>/dotfiles-<hostname>.git \
              git@gitlab.com:<user>/dotfiles-<hostname>.git

The first URL is origin (fetch + push); extra URLs are additional push
targets. One push reaches every forge. Never share one dotfiles repo
between machines: the tracked-file sets diverge and the history
conflicts.

## Age key per machine

keys-backup seals ~/.ssh with age, to the recipient configured in
~/.config/myflec/keys-backup.conf. Each machine gets its own keypair:

  age-keygen -o ~/.config/age/ssh-keys-backup.key
  chmod 600 ~/.config/age/ssh-keys-backup.key

Copy the "# public key: age1..." line from the key file into
KEYSBACKUP_RECIPIENT. The private key must never be committed and must
never leave the machine in the clear. Its off-machine copy is not a
password manager or a printout: it is the cross-host exchange itself
(next section) - the key, sealed to another machine's recipient, lives
there.

Use the classic age 1.1.x binary. Newer age releases (1.4+) produce
post-quantum recipients that older age builds cannot parse; a standard
recipient keeps the archive recoverable everywhere.

## Where the decryption key lives, by fleet size

The cross-host exchange assumes a second machine. The backup medium must
match the fleet.

### One machine

The password manager is the primary off-machine copy: an encrypted vault,
reachable from anywhere, with its own recovery path. The age identity is
one line of text, so the paper fallback is cheap (the Bech32 checksum
catches transcription errors; type it back in UPPERCASE) - but its
failure mode is the human factor: paper gets lost in a move, forgotten in
a drawer, or misread under stress. Paper lives in a fire safe plus one
genuinely offsite copy; two copies in one building correlate on the exact
threat they defend against.

### Two machines

The cross-host exchange below is the primary path. The residual risk is
losing both machines at once (theft, fire, correlated disasters): a
password manager entry for the age identity is the cheap insurance that
covers it.

### Three to five machines: the quorum

Raft-style: every host seals its private key to every other host's
recipient. Recovery is identical on any surviving host - losing a
minority of the quorum loses nothing. The only unrecoverable scenario is
losing every quorum machine at once. The mathematical version of the same
idea is Shamir's Secret Sharing (ssss, age-plugin-sss): a k-of-n
threshold where k-1 shares reveal nothing. The honest tradeoff: the
coordination cost lands at exactly the worst moment. Use Shamir when
"no single party may ever hold the key alone" is the actual requirement;
skip it when the goal is simply survivability.

### Restore drill

An untested escrow is a hypothesis. Once a year: retrieve the paper or
the vault entry, reconstruct the identity on a clean machine, decrypt a
small canary file encrypted the same way, and confirm the tooling still
exists.

## Cross-host key exchange (DR)

Each machine stores the other machine's age private key, sealed to its
own recipient. Losing either machine still leaves a working copy of
both decryption keys.

On host A (encrypt A's key to B's recipient):

  age -r <B-recipient> -o a-key.age ~/.config/age/ssh-keys-backup.key

Transfer a-key.age to host B (any channel: the file is ciphertext
without B's private key, so mesh/ssh/mail are all safe). Store it in
host B's keys-backup archive directory (KEYSBACKUP_DEST), which the
dotfiles backup commits. Then repeat in the other direction (B's key
sealed to A's recipient, stored on A).

Recovery, machine A lost:

  1. On B: decrypt A's key with B's identity
     age -d -i ~/.config/age/ssh-keys-backup.key \
         -o a-identity a-key.age
  2. Restore the dotfiles repo (clone <provider>/<user>/dotfiles-A)
     and myflec keys-restore <archive> to get A's SSH keys back.
  3. Re-seal a fresh age keypair for the replacement machine and
     re-run the exchange so the DR chain stays closed.

## Scaling: a quorum of hosts

The two-host exchange extends to a small quorum (3-5 machines): every
host seals its private key to every other host's recipient and stores
what it receives in its keys-backup archive directory. The recovery
procedure is identical on any surviving host. The only unrecoverable
scenario is losing every quorum machine at once - size the quorum to
make that impossible.

## Internals

- age has no revocation: a leaked private key opens every file ever
  encrypted to it, forever. Treat the identity file like the keys it
  protects.

- The archive layout: one dated archive per run in the KEYSBACKUP_DEST
  directory, whitelisted in ~/.gitignore so the dotfiles backup commits
  it (the whitelist lines are in keys-backup.conf.example).
- keys-backup commits and pushes like 'myflec backup': one push, every
  forge.
- The identity file default: ~/.config/age/ssh-keys-backup.key
  (KEYSBACKUP_IDENTITY overrides).
