#!/usr/bin/env bats
# Language modules: the environment they set, and what they leave alone.

load helpers

setup() {
    sandbox_home
}

teardown() {
    rm -rf "$TEST_SANDBOX"
}

# Source $MODULE in a clean bash (no mise on PATH), then run $CHECK
_in_module() {
    export REPO MODULE CHECK
    PATH=/usr/bin:/bin bash --norc --noprofile -c '
        _myflec_has() { command -v "$1" >/dev/null 2>&1; }
        . "$REPO/.bashrc.d/_functions.bash"
        . "$REPO/.bashrc.d/$MODULE"
        eval "$CHECK"' 2>/dev/null
}

@test "go: no GOROOT unless Go lives in /usr/local/go" {
    [ ! -x /usr/local/go/bin/go ] || skip "/usr/local/go exists on this host"
    unset GOROOT
    REPO="$REPO" MODULE=go.bash CHECK='echo "${GOROOT:-unset}"' run _in_module
    [ "$output" = unset ]
}

@test "rust: a preset CARGO_HOME is kept" {
    export CARGO_HOME=/opt/cargo
    MODULE=rust.bash CHECK='echo "$CARGO_HOME"' run _in_module
    [ "$output" = /opt/cargo ]
}

@test "nodejs: a preset NODE_OPTIONS is kept" {
    export NODE_OPTIONS=--no-warnings
    MODULE=nodejs.bash CHECK='echo "$NODE_OPTIONS"' run _in_module
    [ "$output" = --no-warnings ]
}
