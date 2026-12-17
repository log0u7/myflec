#!/usr/bin/env bats
# Backup contracts: init, backup, restore on a new machine, push targets.

load helpers

setup() {
    sandbox_home
    sandbox_git
    git init -q --bare "$TEST_SANDBOX/remote-a.git"
    git init -q --bare "$TEST_SANDBOX/remote-b.git"
}

teardown() {
    rm -rf "$TEST_SANDBOX"
}

# Load the backup commands for the machine whose HOME is $1
use_home() {
    export HOME="$1"
    mkdir -p "$HOME"
    cd "$HOME" || return 1
    # shellcheck disable=SC1090
    . "$REPO/.bashrc.d/_dotfiles.bash"
    # shellcheck disable=SC1090
    . "$REPO/.bashrc.d/_myflec.bash"
}

# A first machine that backed up one file to remote-a
first_machine() {
    use_home "$TEST_SANDBOX/m1"
    fMyflec init "$TEST_SANDBOX/remote-a.git" >/dev/null
    printf '*\n!.myrc\n!.gitignore\n' >.gitignore
    echo one >.myrc
    fMyflec add .gitignore .myrc
    fMyflec backup "first" >/dev/null 2>&1
}

@test "a restored repo backs up and syncs like an initialized one" {
    first_machine
    use_home "$TEST_SANDBOX/m2"
    run fMyflec restore "$TEST_SANDBOX/remote-a.git"
    [ "$status" -eq 0 ]
    [ "$(cat .myrc)" = one ]
    echo two >.myrc
    run fMyflec backup "second"
    [ "$status" -eq 0 ]
    [ "$(git -C "$TEST_SANDBOX/remote-a.git" rev-list --count main)" -eq 2 ]
    run fMyflec sync
    [ "$status" -eq 0 ]
    run fMyflec changes
    [[ "${lines[0]}" == "## main...origin/main"* ]]
}

@test "restore keeps the files it overwrites under XDG_STATE_HOME" {
    first_machine
    use_home "$TEST_SANDBOX/m2"
    echo local >.myrc
    run fMyflec restore "$TEST_SANDBOX/remote-a.git"
    [ "$status" -eq 0 ]
    [ "$(cat .myrc)" = one ]
    local _copy
    _copy="$(find "$XDG_STATE_HOME/myflec-backup" -path '*-restore/.myrc')"
    [ -n "$_copy" ]
    [ "$(cat "$_copy")" = local ]
}
