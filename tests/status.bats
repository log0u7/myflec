#!/usr/bin/env bats
# myflec status: the summary reflects what is installed.

load helpers

setup() {
    sandbox_home
    sandbox_git
    # shellcheck disable=SC1090
    . "$REPO/.bashrc.d/_dotfiles.bash"
    # shellcheck disable=SC1090
    . "$REPO/.bashrc.d/_myflec.bash"
    _myflec_modules() { :; } # the loader helper: no module needed here
}

teardown() {
    rm -rf "$TEST_SANDBOX"
}

@test "status: the version is the installed commit's, not the cache's" {
    local _src="$TEST_SANDBOX/src" _installed
    git init -q "$_src"
    git -C "$_src" commit -q --allow-empty -m one
    git -C "$_src" tag -a v9.9.9 -m v9.9.9
    _installed="$(git -C "$_src" rev-parse HEAD)"
    git -C "$_src" commit -q --allow-empty -m two
    git -C "$_src" tag -a v10.0.0 -m v10.0.0
    git clone -q --bare "$_src" "$XDG_CACHE_HOME/myflec/repo"
    mkdir -p "$XDG_STATE_HOME/myflec"
    echo "$_installed" >"$XDG_STATE_HOME/myflec/deployed"
    run fMyflec status
    [ "${lines[0]}" = "MyFlec v9.9.9 (~/.bashrc.d)" ]
}

@test "status: dotfiles counts the push targets and sees local changes" {
    fMyflec init "$TEST_SANDBOX/a.git" "$TEST_SANDBOX/b.git" "$TEST_SANDBOX/c.git" >/dev/null
    run fMyflec status
    [[ "$output" == *"~/.dotfiles (3 push targets, clean)"* ]]
    cd "$HOME"
    echo one >.myrc
    _dot_git add -f .myrc
    _dot_git commit -qm one
    echo two >>.myrc
    run fMyflec status
    [[ "$output" == *"~/.dotfiles (3 push targets, dirty)"* ]]
}

@test "status: keysbackup dates the last archive from its name, not its file time" {
    # shellcheck disable=SC1090
    . "$REPO/.bashrc.d/_keysbackup.bash"
    mkdir -p "$XDG_CONFIG_HOME/myflec"
    echo 'KEYSBACKUP_RECIPIENT="age1test"' >"$XDG_CONFIG_HOME/myflec/keys-backup.conf"
    run fMyflec status
    [[ "$output" == *"ready (no archive yet)"* ]]
    local dest="$HOME/.local/share/myflec/keys-backup"
    mkdir -p "$dest"
    # fresh file times for old archives, as a restore (a checkout) leaves them
    touch "$dest/ssh-keys-20250315.tar.gz.age" "$dest/ssh-keys-20250102.tar.gz.age"
    run fMyflec status
    [[ "$output" == *"2 archives (last 2025-03-15)"* ]]
}

# The installed commit, and an update check of $1 (base) finding $2 changes
_installed_with_check() {
    mkdir -p "$XDG_STATE_HOME/myflec"
    echo 1111111111111111111111111111111111111111 >"$XDG_STATE_HOME/myflec/deployed"
    echo "$1 2222222222222222222222222222222222222222 $2" >"$XDG_STATE_HOME/myflec/update-check"
}

@test "status: up to date only with a check of the installed version, and says when" {
    unset MYFLEC_NO_UPDATE_CHECK CI MYFLEC_REPO
    _installed_with_check 1111111111111111111111111111111111111111 0
    run fMyflec status
    [ "${lines[1]}" = "update          up to date (checked $(date +%H:%M))" ]
    touch -d 2026-01-02T10:00 "$XDG_STATE_HOME/myflec/update-check"
    run fMyflec status
    [ "${lines[1]}" = "update          up to date (checked 2026-01-02)" ]
    _installed_with_check 1111111111111111111111111111111111111111 3
    run fMyflec status
    [ "${lines[1]}" = "update          3 change(s) available, run: myflec update" ]
}

@test "status: a check of an older version says nothing of the installed one" {
    unset MYFLEC_NO_UPDATE_CHECK CI MYFLEC_REPO
    # checked from the version before, then updated: no claim either way
    _installed_with_check 3333333333333333333333333333333333333333 0
    run fMyflec status
    [ "${lines[1]}" = "update          not checked yet, run: myflec update" ]
    MYFLEC_NO_UPDATE_CHECK=1 run fMyflec status
    [ "${lines[1]}" = "update          check off, run: myflec update" ]
    rm "$XDG_STATE_HOME/myflec/deployed"
    run fMyflec status
    [ "${lines[1]}" = "update          unknown, run: myflec update" ]
}
