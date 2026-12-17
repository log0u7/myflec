#!/usr/bin/env bats
# Tests for _myflec_ssh_agent_state (the read-only cascade resolver)
# and _myflec_plural (the summary pluralization).

setup() {
    TEST_SANDBOX="$(mktemp -d)"
    export HOME="$TEST_SANDBOX"
    unset SSH_AUTH_SOCK SSH_AGENT_PID XDG_RUNTIME_DIR
    _myflec_has() { command -v "$1" >/dev/null 2>&1; }
    # shellcheck disable=SC1090
    . "$BATS_TEST_DIRNAME/../.bashrc.d/ssh.bash"
    # shellcheck disable=SC1090
    . "$BATS_TEST_DIRNAME/../.bashrc.d/_myflec.bash"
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
    if ! command -v python3 >/dev/null; then
        skip "python3 unavailable: cannot create a unix socket file"
    fi
    export XDG_RUNTIME_DIR="$TEST_SANDBOX/run"
    mkdir -p "$XDG_RUNTIME_DIR"
    python3 -c "import socket; s = socket.socket(socket.AF_UNIX); s.bind(\"$XDG_RUNTIME_DIR/ssh-agent.socket\")"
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
    PATH="/usr/bin:/bin" [ "$(_myflec_ssh_agent_state)" = "none" ]
}

@test "plural: singular and plural forms" {
    [ "$(_myflec_plural 7 core)" = "7 cores" ]
    [ "$(_myflec_plural 1 core)" = "1 core" ]
    [ "$(_myflec_plural 0 core)" = "0 cores" ]
    [ "$(_myflec_plural 2 archive archives)" = "2 archives" ]
    [ "$(_myflec_plural 1 archive archives)" = "1 archive" ]
}
