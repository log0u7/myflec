#!/usr/bin/env bats
# keys-backup: the seal path (age archive committed and pushed) and the
# full round-trip through keys-restore into a fresh HOME.

load helpers

setup() {
    sandbox_home
    unset KEYSBACKUP_RECIPIENT KEYSBACKUP_DEST KEYSBACKUP_IDENTITY
    command -v age-keygen >/dev/null || skip "age unavailable"
    mkdir -p "$XDG_CONFIG_HOME/age" "$HOME/.ssh"
    # the age keypair: the public key prints to stderr
    RECIPIENT="$(age-keygen -o "$XDG_CONFIG_HOME/age/ssh-keys-backup.key" 2>&1 | grep -o 'age1[a-z0-9]*')"
    [ -n "$RECIPIENT" ]
    export KEYSBACKUP_RECIPIENT="$RECIPIENT"
    # a real key to protect
    ssh-keygen -q -t ed25519 -N '' -C test -f "$HOME/.ssh/github.com_test_ed25519"
    # a git bare repo as the backup remote
    git init --bare -q "$TEST_SANDBOX/bare.git" -b main
    sandbox_git
    # shellcheck disable=SC1090
    . "$REPO/.bashrc.d/_functions.bash"
    # shellcheck disable=SC1090
    . "$REPO/.bashrc.d/_keysbackup.bash"
    # shellcheck disable=SC1090
    . "$REPO/.bashrc.d/_dotfiles.bash"
    # shellcheck disable=SC1090
    . "$REPO/.bashrc.d/_myflec.bash"
}

teardown() {
    rm -rf "$TEST_SANDBOX"
}

@test "keys-backup seals ~/.ssh, commits and pushes the archive" {
    run fMyflec init "$TEST_SANDBOX/bare.git"
    [ "$status" -eq 0 ]
    run fMyflec keys-backup "the seal round trip"
    [ "$status" -eq 0 ]
    local archives=("$HOME"/.local/share/myflec/keys-backup/*.age)
    [ "${#archives[@]}" -eq 1 ]
    [ -f "${archives[0]}" ]
    # the archive itself reached the bare remote (grep -q reads a process
    # substitution, never a pipe: its early exit races the writer, SC2337)
    grep -qxF ".local/share/myflec/keys-backup/${archives[0]##*/}" \
        < <(git -C "$TEST_SANDBOX/bare.git" ls-tree -r --name-only main)
    # the recipient key decrypts it, and it holds the key
    grep -qxF '.ssh/github.com_test_ed25519' \
        < <(age -d -i "$XDG_CONFIG_HOME/age/ssh-keys-backup.key" "${archives[0]}" | tar -tzf -)
}

@test "keys-backup from a subdirectory of ~ tracks and pushes the archive" {
    run fMyflec init "$TEST_SANDBOX/bare.git"
    [ "$status" -eq 0 ]
    mkdir -p "$HOME/projects"
    cd "$HOME/projects" || return 1
    run fMyflec keys-backup "from a subdirectory"
    [ "$status" -eq 0 ]
    local archives=("$HOME"/.local/share/myflec/keys-backup/*.age)
    [ -f "${archives[0]}" ]
    grep -qxF ".local/share/myflec/keys-backup/${archives[0]##*/}" \
        < <(git -C "$TEST_SANDBOX/bare.git" ls-tree -r --name-only main)
}

@test "keys-restore decrypts an archive into a fresh HOME" {
    run fMyflec init "$TEST_SANDBOX/bare.git"
    [ "$status" -eq 0 ]
    run fMyflec keys-backup "the restore source"
    [ "$status" -eq 0 ]
    local archives=("$HOME"/.local/share/myflec/keys-backup/*.age)
    local home2="$TEST_SANDBOX/home2"
    mkdir -p "$home2"
    # --force skips the confirmation, which reads the terminal whenever
    # there is one (no test can answer it); a fresh HOME has nothing to
    # keep. The identity file comes from the first HOME.
    HOME="$home2" KEYSBACKUP_IDENTITY="$XDG_CONFIG_HOME/age/ssh-keys-backup.key" \
        fMyflec keys-restore "${archives[0]}" --force
    [ "$(ssh-keygen -y -f "$home2/.ssh/github.com_test_ed25519")" = \
        "$(ssh-keygen -y -f "$HOME/.ssh/github.com_test_ed25519")" ]
}
