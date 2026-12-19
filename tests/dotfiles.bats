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

# The commands of README "Backup and restore" > "First time", as written:
# its first bash block (the SSH keys section has a "First time" too)
readme_first_time() {
    awk '$0 == "## Backup and restore" { s = 1 }
        s && $0 == "### First time" { f = 1 }
        f && /^```bash$/ { b = 1; next }
        b && /^```$/ { exit }
        b' "$REPO/README.md"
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

@test "remote add after a restore keeps the primary push target" {
    first_machine
    use_home "$TEST_SANDBOX/m2"
    fMyflec restore "$TEST_SANDBOX/remote-a.git" >/dev/null 2>&1
    fMyflec remote add "$TEST_SANDBOX/remote-b.git" >/dev/null
    run _dot_git config --get-all remote.origin.pushurl
    [ "${#lines[@]}" -eq 2 ]
    [ "${lines[0]}" = "$TEST_SANDBOX/remote-a.git" ]
    [ "${lines[1]}" = "$TEST_SANDBOX/remote-b.git" ]
}

@test "remote rm removes exactly the given push target" {
    first_machine
    fMyflec remote add "$TEST_SANDBOX/remote-b.git" >/dev/null
    fMyflec remote add "$TEST_SANDBOX/remote-b.git.old" >/dev/null
    run fMyflec remote rm "$TEST_SANDBOX/remote-b.git"
    [ "$status" -eq 0 ]
    run _dot_git config --get-all remote.origin.pushurl
    [ "${lines[*]}" = "$TEST_SANDBOX/remote-a.git $TEST_SANDBOX/remote-b.git.old" ]
    run fMyflec remote rm "$TEST_SANDBOX/not-a-target.git"
    [ "$status" -ne 0 ]
}

@test "the first backup sets the upstream without push.autoSetupRemote" {
    # git < 2.37 (Ubuntu 22.04 ships 2.34) ignores push.autoSetupRemote
    use_home "$TEST_SANDBOX/m1"
    fMyflec init "$TEST_SANDBOX/remote-a.git" >/dev/null
    _dot_git config --unset push.autoSetupRemote
    printf '*\n!.myrc\n!.gitignore\n' >.gitignore
    echo one >.myrc
    fMyflec add .gitignore .myrc
    run fMyflec backup "first"
    [ "$status" -eq 0 ]
    [ "$(git -C "$TEST_SANDBOX/remote-a.git" rev-list --count main)" -eq 1 ]
}

@test "the README first-time recipe tracks and pushes what it whitelists" {
    use_home "$TEST_SANDBOX/m1"
    # a deployed machine, with a ~/.gitignore of its own
    mkdir -p .bashrc.d
    echo '# a module' >.bashrc.d/mine.bash
    printf '[user]\n\tname = Me\n' >.gitconfig
    echo '*.swp' >.gitignore
    local url=git@github.com:user/dotfiles.git recipe
    recipe="$(readme_first_time)"
    [[ "$recipe" == *"myflec init $url"* ]]
    # against the sandbox remote, never a real forge
    recipe="${recipe//"$url"/"$TEST_SANDBOX/remote-a.git"}"
    [[ "$recipe" != *git@* ]]
    myflec() { fMyflec "$@"; }
    # as written: no command may fail
    run eval "set -e; $recipe"
    echo "$output"
    [ "$status" -eq 0 ]
    # appended, not overwritten
    grep -qxF '*.swp' .gitignore
    local pushed
    pushed="$(git -C "$TEST_SANDBOX/remote-a.git" ls-tree -r --name-only main)"
    grep -qxF .gitignore <<<"$pushed"
    grep -qxF .bashrc.d/mine.bash <<<"$pushed"
    grep -qxF .gitconfig <<<"$pushed"
}

@test "files lists the tracked files, changes the modified ones, rm stops tracking" {
    first_machine
    run fMyflec files
    [ "$status" -eq 0 ]
    [ "$(printf '%s\n' "${lines[@]}" | LC_ALL=C sort)" = $'.gitignore\n.myrc' ]
    echo two >.myrc
    run fMyflec changes
    [[ "$output" == *".myrc"* ]]
    run fMyflec rm .myrc
    [ "$status" -eq 0 ]
    [ -f .myrc ]
    run fMyflec files
    [ "$output" = .gitignore ]
}
