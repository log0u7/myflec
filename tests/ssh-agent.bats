#!/usr/bin/env bats
# Integration tests for the ssh.bash agent cascade.

load helpers

setup() {
    sandbox_home
    unset SSH_AUTH_SOCK SSH_AGENT_PID XDG_RUNTIME_DIR
}

teardown() {
    rm -rf "$TEST_SANDBOX"
}

# Source the real ssh module
_load_ssh() {
    # shellcheck disable=SC1090
    . "$REPO/.bashrc.d/ssh.bash"
}

@test "keeps a preset SSH_AUTH_SOCK (platform agent wins)" {
    export SSH_AUTH_SOCK="$TEST_SANDBOX/preset.sock"
    : > "$SSH_AUTH_SOCK"
    _load_ssh
    [ "$SSH_AUTH_SOCK" = "$TEST_SANDBOX/preset.sock" ]
}

@test "exports the systemd user socket when present" {
    export XDG_RUNTIME_DIR="$TEST_SANDBOX/run"
    mkdir -p "$XDG_RUNTIME_DIR"
    make_socket "$XDG_RUNTIME_DIR/ssh-agent.socket"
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
    mkdir -p "$TEST_SANDBOX/empty"
    PATH="$TEST_SANDBOX/empty" _load_ssh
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
