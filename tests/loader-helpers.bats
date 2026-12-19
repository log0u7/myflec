#!/usr/bin/env bats
# The loader's shared helpers: _myflec_path spells the XDG defaults once,
# and _MYFLEC_HELPERS_ONLY gives install.sh and the tests the helpers
# alone, nothing loaded.

load helpers

setup() {
    sandbox_home
}

teardown() {
    rm -rf "$TEST_SANDBOX"
}

@test "loader helpers: _myflec_path, XDG defaults and overrides, no subshell" {
    run "$BASH" --norc --noprofile -c '
        unset XDG_CONFIG_HOME XDG_CACHE_HOME XDG_STATE_HOME
        HOME=/h
        _MYFLEC_HELPERS_ONLY=1 . "$1/.bashrc.d/loader"
        _myflec_path a config myflec/disabled
        _myflec_path b cache myflec
        _myflec_path c state
        XDG_STATE_HOME=/s _myflec_path d state myflec/deployed
        _myflec_path e data x; echo "rc=$? e=${e-unset}"
        echo "$a|$b|$c|$d"' _ "$REPO"
    [ "${lines[0]}" = "rc=1 e=unset" ]
    [ "${lines[1]}" = "/h/.config/myflec/disabled|/h/.cache/myflec|/h/.local/state|/s/myflec/deployed" ]
}

@test "loader helpers: helpers only, no module loaded, nothing left behind" {
    mkdir -p "$HOME/.bashrc.d"
    cp "$REPO/.bashrc.d/loader" "$HOME/.bashrc.d/"
    echo 'echo module loaded' >"$HOME/.bashrc.d/_core.bash"
    run "$BASH" --norc --noprofile -c '
        PATH=/usr/bin:/bin
        _MYFLEC_HELPERS_ONLY=1 . ~/.bashrc.d/loader
        declare -F _myflec_has _myflec_path _myflec_modules _myflec_disabled_path
        echo "ok=${_myflec_ok-unset} only=${_MYFLEC_HELPERS_ONLY-unset} path=$PATH"'
    [ "$status" -eq 0 ]
    [ "$output" = $'_myflec_has\n_myflec_path\n_myflec_modules\n_myflec_disabled_path\nok=unset only=unset path=/usr/bin:/bin' ]
}
