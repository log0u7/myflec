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

# v9.9.9 installed, from an online cache whose HEAD went on to v10.0.0
_installed_v999() {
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
}

@test "status: the version is the installed commit's, not the cache's" {
    _installed_v999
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

# An upstream MyFlec at $UPSTREAM whose .bashrc.d changed once since
# $V1, the installed commit; $V2 is its HEAD
_upstream_one_change_ahead() {
    local _dev="$TEST_SANDBOX/dev"
    git init -q "$_dev"
    mkdir "$_dev/.bashrc.d"
    echo "# v1" >"$_dev/.bashrc.d/a.bash"
    git -C "$_dev" add -A && git -C "$_dev" commit -qm v1
    V1="$(git -C "$_dev" rev-parse HEAD)"
    echo "# v2" >"$_dev/.bashrc.d/a.bash"
    git -C "$_dev" commit -qam v2
    V2="$(git -C "$_dev" rev-parse HEAD)"
    UPSTREAM="$TEST_SANDBOX/upstream.git"
    git clone -q --bare "$_dev" "$UPSTREAM"
    mkdir -p "$XDG_STATE_HOME/myflec"
    echo "$V1" >"$XDG_STATE_HOME/myflec/deployed"
}

@test "status: asks the mirrors now, whatever the last check said" {
    unset MYFLEC_NO_UPDATE_CHECK CI MYFLEC_REPO
    _upstream_one_change_ahead
    # the last check, from the version before, found nothing
    echo "$V1 $V1 0" >"$XDG_STATE_HOME/myflec/update-check"
    MYFLEC_URL="$UPSTREAM" run fMyflec status
    [ "${lines[1]}" = "update          1 change(s) available, run: myflec update" ]
    echo "$V2" >"$XDG_STATE_HOME/myflec/deployed"
    MYFLEC_URL="$UPSTREAM" run fMyflec status
    [ "${lines[1]}" = "update          up to date" ]
}

@test "status: offline, the last check of the installed version and its date" {
    unset MYFLEC_NO_UPDATE_CHECK CI MYFLEC_REPO
    _upstream_one_change_ahead
    echo "$V1 $V2 1" >"$XDG_STATE_HOME/myflec/update-check"
    touch -d 2026-01-02T10:00 "$XDG_STATE_HOME/myflec/update-check"
    MYFLEC_URL="$TEST_SANDBOX/nowhere.git" run fMyflec status
    [ "${lines[1]}" = "update          1 change(s) available, run: myflec update (checked 2026-01-02, offline)" ]
    # a check of the version before says nothing of this one
    echo "0123456789abcdef0123456789abcdef01234567 $V2 0" >"$XDG_STATE_HOME/myflec/update-check"
    MYFLEC_URL="$TEST_SANDBOX/nowhere.git" run fMyflec status
    [ "${lines[1]}" = "update          unknown (no mirror reachable)" ]
    # nor does the mark of a first check made offline
    rm "$XDG_STATE_HOME/myflec/update-check"
    MYFLEC_URL="$TEST_SANDBOX/nowhere.git" run fMyflec status
    [ "${lines[1]}" = "update          unknown (no mirror reachable)" ]
}

@test "status: check off, or nothing installed yet" {
    _upstream_one_change_ahead
    MYFLEC_NO_UPDATE_CHECK=1 MYFLEC_URL="$UPSTREAM" run fMyflec status
    [ "${lines[1]}" = "update          check off, run: myflec update" ]
    rm "$XDG_STATE_HOME/myflec/deployed"
    run fMyflec status
    [ "${lines[1]}" = "update          unknown, run: myflec update" ]
}

@test "version: the installed version, offline, as status names it" {
    _installed_v999
    # no mirror is asked: an unreachable one changes nothing
    MYFLEC_URL="$TEST_SANDBOX/nowhere.git" run fMyflec version
    [ "$status" -eq 0 ]
    [ "$output" = "MyFlec v9.9.9" ]
    run fMyflec --version
    [ "$output" = "MyFlec v9.9.9" ]
    run fMyflec -V
    [ "$output" = "MyFlec v9.9.9" ]
    # a commit the cache does not describe: its short hash
    echo 0123456789abcdef0123456789abcdef01234567 >"$XDG_STATE_HOME/myflec/deployed"
    run fMyflec version
    [ "$output" = "MyFlec 0123456" ]
}

@test "version: unknown before the first deploy or update; no argument taken" {
    run fMyflec version
    [ "$status" -eq 1 ]
    [ "$output" = "myflec: version unknown, no deploy or update recorded it (myflec update records it)" ]
    mkdir -p "$XDG_STATE_HOME/myflec"
    echo 0123456789abcdef0123456789abcdef01234567 >"$XDG_STATE_HOME/myflec/deployed"
    run fMyflec version --full
    [ "$status" -eq 1 ]
    [ "$output" = "Usage: myflec version" ]
}

@test "help: no command, help, --help and -h print the usage; an unknown one fails" {
    local _a
    for _a in "" help --help -h; do
        run fMyflec $_a
        [ "$status" -eq 0 ]
        [ "${lines[0]}" = "Usage: myflec <command>" ]
    done
    run fMyflec frobnicate
    [ "$status" -eq 1 ]
    [ "${lines[0]}" = "myflec: unknown subcommand 'frobnicate'" ]
    [ "${lines[1]}" = "Run 'myflec help' for usage." ]
}

@test "version: offline for real, even when the cache lacks the installed commit" {
    # a partial clone (blob:none, as _myflec_fetch makes it) taken before
    # the installed commit reached upstream: git would fetch it on first use
    local _dev="$TEST_SANDBOX/dev" _up="$TEST_SANDBOX/up.git" _cache _new
    git init -q "$_dev"
    git -C "$_dev" commit -q --allow-empty -m one
    git -C "$_dev" tag -a v1.0.0 -m v1.0.0
    git clone -q --bare "$_dev" "$_up"
    git -C "$_up" config uploadpack.allowFilter true
    _myflec_path _cache cache myflec/repo
    git clone -q --bare --filter=blob:none "file://$_up" "$_cache"
    git -C "$_dev" commit -q --allow-empty -m two
    git -C "$_dev" push -q "$_up" HEAD:refs/heads/master HEAD:refs/heads/main 2>/dev/null
    _new="$(git -C "$_dev" rev-parse HEAD)"
    mkdir -p "$XDG_STATE_HOME/myflec"
    echo "$_new" >"$XDG_STATE_HOME/myflec/deployed"
    run fMyflec version
    [ "$output" = "MyFlec ${_new:0:7}" ]
    # nothing was fetched: the cache still lacks it
    [[ "$(git -C "$_cache" rev-list --all)" != *"$_new"* ]]
    # a commit it holds is still described
    echo "$(git -C "$_dev" rev-parse HEAD~1)" >"$XDG_STATE_HOME/myflec/deployed"
    set -o pipefail
    run fMyflec version
    [ "$output" = "MyFlec v1.0.0" ]
}
