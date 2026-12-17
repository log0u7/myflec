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
