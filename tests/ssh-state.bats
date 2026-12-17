#!/usr/bin/env bats
# Tests for _myflec_ssh_agent_state (the read-only cascade resolver)
# and _myflec_plural (the summary pluralization).

load helpers

setup() {
    sandbox_home
    unset SSH_AUTH_SOCK SSH_AGENT_PID XDG_RUNTIME_DIR
    # Empty PATH while sourcing: a real keychain must not start an agent
    local _path="$PATH"
    mkdir -p "$TEST_SANDBOX/empty"
    PATH="$TEST_SANDBOX/empty"
    # shellcheck disable=SC1090
    . "$REPO/.bashrc.d/ssh.bash"
    # shellcheck disable=SC1090
    . "$REPO/.bashrc.d/_myflec.bash"
    PATH="$_path"
}

teardown() {
    rm -rf "$TEST_SANDBOX"
}

@test "state: platform agent kept when SSH_AUTH_SOCK exported" {
    export SSH_AUTH_SOCK="$TEST_SANDBOX/agent.sock"
    : > "$SSH_AUTH_SOCK"
    [ "$(_myflec_ssh_agent_state)" = "platform agent (SSH_AUTH_SOCK kept)" ]
}

@test "state: systemd socket when present" {
    export XDG_RUNTIME_DIR="$TEST_SANDBOX/run"
    mkdir -p "$XDG_RUNTIME_DIR"
    make_socket "$XDG_RUNTIME_DIR/ssh-agent.socket"
    [ "$(_myflec_ssh_agent_state)" = "systemd socket" ]
}

@test "state: keychain when installed" {
    mkdir -p "$TEST_SANDBOX/bin"
    printf '#!/usr/bin/env bash\n: \n' > "$TEST_SANDBOX/bin/keychain"
    chmod +x "$TEST_SANDBOX/bin/keychain"
    PATH="$TEST_SANDBOX/bin:$PATH"
    [ "$(_myflec_ssh_agent_state)" = "keychain" ]
}

@test "state: none when nothing available" {
    # PATH set inside the substitution: a prefix assignment on the test
    # command would not reach it (it is expanded first)
    [ "$(PATH="$TEST_SANDBOX/empty"; _myflec_ssh_agent_state)" = "none" ]
}

@test "plural: singular and plural forms" {
    [ "$(_myflec_plural 7 core)" = "7 cores" ]
    [ "$(_myflec_plural 1 core)" = "1 core" ]
    [ "$(_myflec_plural 0 core)" = "0 cores" ]
    [ "$(_myflec_plural 2 archive archives)" = "2 archives" ]
    [ "$(_myflec_plural 1 archive archives)" = "1 archive" ]
}
