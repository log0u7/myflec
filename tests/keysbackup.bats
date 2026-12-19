#!/usr/bin/env bats
# keys-backup: configuration precedence and the keys-restore checks.

load helpers

setup() {
    sandbox_home
    unset KEYSBACKUP_RECIPIENT KEYSBACKUP_DEST KEYSBACKUP_IDENTITY
    # shellcheck disable=SC1090
    . "$REPO/.bashrc.d/_keysbackup.bash"
    mkdir -p "$XDG_CONFIG_HOME/myflec"
    # shellcheck disable=SC2016 # expanded when the module reads the file
    printf '%s\n' 'KEYSBACKUP_RECIPIENT="age1fromfile"' \
        'KEYSBACKUP_DEST="$HOME/from-file"' \
        >"$XDG_CONFIG_HOME/myflec/keys-backup.conf"
}

teardown() {
    rm -rf "$TEST_SANDBOX"
}

@test "config: the file sets what the environment leaves unset" {
    _keysbackup_load_config
    [ "$_keysbackup_recipient" = age1fromfile ]
    [ "$_keysbackup_dest" = "$HOME/from-file" ]
    [ "$_keysbackup_identity" = "$HOME/.config/age/ssh-keys-backup.key" ]
}

@test "config: the environment wins over the file and is left untouched" {
    export KEYSBACKUP_DEST="$HOME/from-env"
    _keysbackup_load_config
    [ "$_keysbackup_dest" = "$HOME/from-env" ]
    [ "$KEYSBACKUP_DEST" = "$HOME/from-env" ]
    # the file values never leak into the shell
    [ -z "${KEYSBACKUP_RECIPIENT:-}" ]
}

@test "config: a relative archive directory is relative to HOME" {
    export KEYSBACKUP_DEST="backup/keys"
    _keysbackup_load_config
    [ "$_keysbackup_dest" = "$HOME/backup/keys" ]
}

# age stand-in: "decrypts" by printing the archive (a plain tar.gz here),
# so that tar and the restore checks run for real
fake_age() {
    age() { cat "${@: -1}"; }
}

# A keys archive at $1 holding .ssh/id_test (plus the extra paths $2...)
make_keys_archive() {
    local _out="$1"
    shift
    mkdir -p "$TEST_SANDBOX/src/.ssh"
    echo key >"$TEST_SANDBOX/src/.ssh/id_test"
    tar -C "$TEST_SANDBOX/src" -czf "$_out" .ssh "$@"
}

@test "restore: a bare archive name is found in the archive directory" {
    fake_age
    mkdir -p "$HOME/from-file"
    make_keys_archive "$HOME/from-file/ssh-keys-20260101.tar.gz.age"
    cd "$TEST_SANDBOX"
    run _keysbackup_extract ssh-keys-20260101.tar.gz.age --force
    [ "$status" -eq 0 ]
    [ "$(cat "$HOME/.ssh/id_test")" = key ]
}

@test "restore: members outside .ssh are refused, nothing extracted" {
    fake_age
    echo 'echo pwned' >"$TEST_SANDBOX/.bashrc.evil"
    mkdir -p "$TEST_SANDBOX/src"
    cp "$TEST_SANDBOX/.bashrc.evil" "$TEST_SANDBOX/src/.bashrc"
    make_keys_archive "$TEST_SANDBOX/evil.age" .bashrc
    run _keysbackup_extract "$TEST_SANDBOX/evil.age" --force
    [ "$status" -ne 0 ]
    [ ! -e "$HOME/.bashrc" ]
    [ ! -e "$HOME/.ssh/id_test" ]
}

# The listing check runs in the user's shell, where pipefail may be set
safe_listing_with_pipefail() {
    set -o pipefail
    _keysbackup_safe_listing "$1"
}

@test "restore: the listing check holds under pipefail, at any size" {
    # More members than a pipe buffer holds (64 KB): a grep -q reading a
    # pipe stops at its first match, the writer dies of SIGPIPE, and
    # pipefail would turn that refusal into a pass
    local pad
    pad="$(seq -f '.ssh/k%05g' 1 20000)"
    run safe_listing_with_pipefail "$(printf '/etc/cron.d/evil\n%s' "$pad")"
    [ "$status" -eq 1 ]
    run safe_listing_with_pipefail "$(printf 'evil\n%s' "$pad")"
    [ "$status" -eq 1 ]
    run safe_listing_with_pipefail "$pad"
    [ "$status" -eq 0 ]
}

@test "restore: a failed extraction is reported" {
    fake_age
    make_keys_archive "$TEST_SANDBOX/keys.age"
    # a non-empty directory where the key file goes: tar cannot write it
    mkdir -p "$HOME/.ssh/id_test/blocker"
    run _keysbackup_extract "$TEST_SANDBOX/keys.age" --force
    [ "$status" -ne 0 ]
}

@test "restore: age and tar are both required, each named when missing" {
    mkdir -p "$TEST_SANDBOX/only-age"
    printf '#!/bin/sh\nexit 0\n' >"$TEST_SANDBOX/only-age/age"
    chmod +x "$TEST_SANDBOX/only-age/age"
    PATH="$TEST_SANDBOX/only-age" run _keysbackup_extract any.age
    [ "$status" -eq 1 ]
    [ "$output" = "Error: 'tar' is required to restore the keys archive." ]
    PATH="$TEST_SANDBOX/empty-dir" run _keysbackup_extract any.age
    [ "$output" = "Error: 'age' is required to restore the keys archive." ]
}
