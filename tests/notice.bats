#!/usr/bin/env bats
# The startup update notice (_myflec_update_notice): interactive shells
# only, once per shell, from the last check of the installed version; it
# never waits for the network, and refreshes a check older than a day in
# the background.

load helpers

setup() {
    sandbox_home
    sandbox_git
    mkdir -p "$XDG_STATE_HOME/myflec"
    INSTALLED=1111111111111111111111111111111111111111
    echo "$INSTALLED" >"$XDG_STATE_HOME/myflec/deployed"
    CHECK="$XDG_STATE_HOME/myflec/update-check"
    unset MYFLEC_NO_UPDATE_CHECK CI MYFLEC_REPO
    # a mirror that is never reachable: no test goes online
    export MYFLEC_URL="$TEST_SANDBOX/nowhere.git" REPO
}

teardown() {
    rm -rf "$TEST_SANDBOX"
}

# An interactive bash that sources _myflec.bash (its last line runs the
# notice), then runs $1. Without a terminal, bash -i warns about job
# control: those two lines are left out.
_shell() {
    LC_ALL=C "$BASH" --norc --noprofile -i -c '
        . "$REPO/.bashrc.d/_dotfiles.bash" 2>/dev/null
        . "$REPO/.bashrc.d/_myflec.bash"
        '"${1:-:}" 2>&1 </dev/null |
        grep -v -e 'cannot set terminal process group' -e 'no job control in this shell'
}

@test "notice: the change count of the installed version's last check, once per shell" {
    echo "$INSTALLED 2222222222222222222222222222222222222222 3" >"$CHECK"
    run _shell '_myflec_update_notice; echo end'
    [ "${lines[0]}" = "myflec: update available (3 change(s) since 1111111), run 'myflec update'" ]
    # a reload sources the module again: no second notice
    [ "${lines[1]}" = end ]
}

@test "notice: silent when up to date, or when the check covers another version" {
    echo "$INSTALLED $INSTALLED 0" >"$CHECK"
    run _shell
    [ -z "$output" ]
    echo "3333333333333333333333333333333333333333 2222222222222222222222222222222222222222 5" >"$CHECK"
    run _shell
    [ -z "$output" ]
    # an offline first check (-1) is no result
    echo "$INSTALLED $INSTALLED -1" >"$CHECK"
    run _shell
    [ -z "$output" ]
}

@test "notice: off in CI, with MYFLEC_NO_UPDATE_CHECK or MYFLEC_REPO, outside interactive shells" {
    echo "$INSTALLED 2222222222222222222222222222222222222222 3" >"$CHECK"
    CI=1 run _shell
    [ -z "$output" ]
    MYFLEC_NO_UPDATE_CHECK=1 run _shell
    [ -z "$output" ]
    MYFLEC_REPO="$TEST_SANDBOX" run _shell
    [ -z "$output" ]
    run "$BASH" --norc --noprofile -c '. "$REPO/.bashrc.d/_myflec.bash"' 2>&1
    [ -z "$output" ]
}

@test "notice: a check older than a day is retried in the background; offline it keeps its result" {
    echo "$INSTALLED 2222222222222222222222222222222222222222 3" >"$CHECK"
    touch -d '2 days ago' "$CHECK"
    run _shell
    [ "$output" = "myflec: update available (3 change(s) since 1111111), run 'myflec update'" ]
    # the background attempt (offline) dates the file, so the next try is
    # tomorrow, and leaves the result as it was
    local _i
    for _i in $(seq 50); do
        [ -n "$(find "$CHECK" -mmin -1440)" ] && break
        sleep 0.1
    done
    [ -n "$(find "$CHECK" -mmin -1440)" ]
    [ "$(cat "$CHECK")" = "$INSTALLED 2222222222222222222222222222222222222222 3" ]
}

@test "notice: a check of today is not retried" {
    echo "$INSTALLED $INSTALLED 0" >"$CHECK"
    touch -d '1 hour ago' "$CHECK"
    local _before
    _before="$(stat -c %Y "$CHECK")"
    run _shell
    sleep 0.5
    [ "$(stat -c %Y "$CHECK")" = "$_before" ]
}
