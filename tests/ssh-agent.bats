#!/usr/bin/env bats
# Integration tests for the ssh.bash agent cascade.

setup() {
    TEST_SANDBOX="$(mktemp -d)"
    export HOME="$TEST_SANDBOX"
    unset SSH_AUTH_SOCK SSH_AGENT_PID
    # the unit under test needs _myflec_has: define the one-line guard the
    # loader normally provides, then source the real ssh module
    _myflec_has() { command -v "$1" >/dev/null 2>&1; }
    _load_ssh() {
        # shellcheck disable=SC1090
        . "$BATS_TEST_DIRNAME/../.bashrc.d/ssh.bash"
    }
}

teardown() {
    rm -rf "$TEST_SANDBOX"
}

@test "keeps a preset SSH_AUTH_SOCK (platform agent wins)" {
    export SSH_AUTH_SOCK="$TEST_SANDBOX/preset.sock"
    : > "$SSH_AUTH_SOCK"
    _load_ssh
    [ "$SSH_AUTH_SOCK" = "$TEST_SANDBOX/preset.sock" ]
}

@test "exports the systemd user socket when present" {
    if ! command -v python3 >/dev/null; then
        skip "python3 unavailable: cannot create a unix socket file"
    fi
    export XDG_RUNTIME_DIR="$TEST_SANDBOX/run"
    mkdir -p "$XDG_RUNTIME_DIR"
    python3 -c "import socket; s = socket.socket(socket.AF_UNIX); s.bind(\"$XDG_RUNTIME_DIR/ssh-agent.socket\")"
    _load_ssh
    [ "$SSH_AUTH_SOCK" = "$XDG_RUNTIME_DIR/ssh-agent.socket" ]
}

@test "falls back to keychain when installed" {
    mkdir -p "$TEST_SANDBOX/bin"
    cat > "$TEST_SANDBOX/bin/keychain" <<'SCRIPT'
#!/usr/bin/env bash
# fake keychain: emits a stable agent env, never prompts
echo 'export SSH_AUTH_SOCK=/tmp/fake-keychain.sock'
echo 'export SSH_AGENT_PID=424242'
SCRIPT
    chmod +x "$TEST_SANDBOX/bin/keychain"
    PATH="$TEST_SANDBOX/bin:$PATH" _load_ssh
    [ "$SSH_AUTH_SOCK" = "/tmp/fake-keychain.sock" ]
}

@test "is a no-op with nothing available" {
    PATH="/usr/bin:/bin" _load_ssh
    [ -z "${SSH_AUTH_SOCK:-}" ]
}

@test "never touches SSH_AUTH_SOCK set to a dead socket file" {
    export SSH_AUTH_SOCK="$TEST_SANDBOX/dead.sock"
    export XDG_RUNTIME_DIR="$TEST_SANDBOX/run"
    mkdir -p "$XDG_RUNTIME_DIR"
    : > "$XDG_RUNTIME_DIR/ssh-agent.socket"
    _load_ssh
    [ "$SSH_AUTH_SOCK" = "$TEST_SANDBOX/dead.sock" ]
}
