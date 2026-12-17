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
