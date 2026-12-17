#!/usr/bin/env bats
# atuin.bash: the preexec provider decides the up-arrow binding.

load helpers

setup() {
    sandbox_home
    mkdir -p "$TEST_SANDBOX/bin"
    # fake atuin: its init code only records the arguments it got
    printf '%s\n' '#!/usr/bin/env bash' 'echo "ATUIN_ARGS=\"$*\""' \
        >"$TEST_SANDBOX/bin/atuin"
    chmod +x "$TEST_SANDBOX/bin/atuin"
    # fake bash-preexec: records that it was sourced, sets its markers
    printf '%s\n' 'FAKE_PREEXEC=sourced' 'bash_preexec_imported=defined' \
        '__bp_imported=defined' >"$HOME/.bash-preexec.sh"
    export REPO
}

teardown() {
    rm -rf "$TEST_SANDBOX"
}

# Load atuin.bash in an interactive shell; $1: code run before it
_load_atuin() {
    PATH="$TEST_SANDBOX/bin:$PATH" bash --norc --noprofile -i -c "
        _myflec_has() { command -v \"\$1\" >/dev/null 2>&1; }
        $1
        . \"\$REPO/.bashrc.d/atuin.bash\"
        echo \"preexec=\${FAKE_PREEXEC:-no} args=\$ATUIN_ARGS\"" 2>/dev/null
}

@test "atuin: ble.sh is a preexec provider, bash-preexec stays out" {
    run _load_atuin 'BLE_VERSION=0.4.0'
    [ "${lines[-1]}" = "preexec=no args=init bash" ]
}

@test "atuin: bash-preexec is sourced when nothing else provides preexec" {
    run _load_atuin ''
    [ "${lines[-1]}" = "preexec=sourced args=init bash" ]
}

@test "atuin: no provider, no up-arrow binding" {
    [ ! -e /usr/share/bash-preexec/bash-preexec.sh ] ||
        skip "a system bash-preexec is installed"
    rm "$HOME/.bash-preexec.sh"
    run _load_atuin ''
    [ "${lines[-1]}" = "preexec=no args=init bash --disable-up-arrow" ]
}
