#!/usr/bin/env bats
# fzf and atuin both want Ctrl-R: atuin keeps it when its module set it up
# (atuin.bash loads first), fzf keeps Ctrl-T and Alt-C.

load helpers

setup() {
    sandbox_home
    BOUND="$TEST_SANDBOX/bound"
    mkdir -p "$TEST_SANDBOX/bin"
    # fzf stand-in: `fzf --bash` prints the bindings fzf 0.66+ makes, each
    # recorded in $BOUND instead of bound (no line editor in a test)
    cat >"$TEST_SANDBOX/bin/fzf" <<'SCRIPT'
#!/bin/bash
[ "$*" = "--bash" ] || { echo "fzf stand-in: unexpected arguments: $*" >&2; exit 2; }
cat <<'BINDINGS'
if [[ ${FZF_CTRL_T_COMMAND-x} != "" ]]; then echo ctrl-t >>"$BOUND"; fi
if [[ ${FZF_CTRL_R_COMMAND-x} != "" ]]; then echo ctrl-r >>"$BOUND"; fi
echo alt-c >>"$BOUND"
BINDINGS
SCRIPT
    chmod +x "$TEST_SANDBOX/bin/fzf"
    PATH="$TEST_SANDBOX/bin:/usr/bin:/bin"
    unset FZF_CTRL_R_COMMAND FZF_CTRL_T_COMMAND BLE_VERSION
}

teardown() {
    rm -rf "$TEST_SANDBOX"
}

bound() {
    sort "$BOUND" | tr '\n' ' '
}

@test "with atuin set up, fzf leaves Ctrl-R to it and keeps Ctrl-T, Alt-C" {
    __atuin_history() { :; } # what atuin's init defines and binds to Ctrl-R
    # shellcheck disable=SC1090
    . "$REPO/.bashrc.d/fzf.bash"
    [ "$(bound)" = "alt-c ctrl-t " ]
}

@test "without atuin, fzf binds Ctrl-R too" {
    # shellcheck disable=SC1090
    . "$REPO/.bashrc.d/fzf.bash"
    [ "$(bound)" = "alt-c ctrl-r ctrl-t " ]
}
