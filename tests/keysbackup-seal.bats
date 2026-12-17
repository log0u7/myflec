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
    local archive
    archive="$(ls "$HOME"/.local/share/myflec/keys-backup/*.age | head -1)"
    [ -f "$archive" ]
    # the commit reached the bare remote
    [ -n "$(git -C "$TEST_SANDBOX/bare.git" log --oneline -1 2>/dev/null)" ]
    # the seal round-trips: the recipient key decrypts what the archive holds
    age -d -i "$XDG_CONFIG_HOME/age/ssh-keys-backup.key" -o "$TEST_SANDBOX/roundtrip.tar.gz" "$archive"
    tar -tzf "$TEST_SANDBOX/roundtrip.tar.gz" | grep -q '\.ssh/github\.com_test_ed25519'
}

@test "keys-restore decrypts an archive into a fresh HOME" {
    run fMyflec init "$TEST_SANDBOX/bare.git"
    [ "$status" -eq 0 ]
    run fMyflec keys-backup "the restore source"
    [ "$status" -eq 0 ]
    local archive home2
    archive="$(ls "$HOME"/.local/share/myflec/keys-backup/*.age | head -1)"
    home2="$TEST_SANDBOX/home2"
    mkdir -p "$home2"
    # restore into a fresh HOME: the identity file must come from outside it
    # the fresh-HOME restore asks for confirmation: answer yes on stdin
    printf 'y\n' | HOME="$home2" KEYSBACKUP_IDENTITY="$XDG_CONFIG_HOME/age/ssh-keys-backup.key" \
        fMyflec keys-restore "$archive"
    [ -f "$home2/.ssh/github.com_test_ed25519" ]
    [ "$(ssh-keygen -y -f "$home2/.ssh/github.com_test_ed25519")" = \
        "$(ssh-keygen -y -f "$HOME/.ssh/github.com_test_ed25519")" ]
}
