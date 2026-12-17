#!/usr/bin/env bats
# fSshKeygen: ed25519-only by default, --rsa as the legacy opt-in;
# fSshAdd: loads a key into a mocked agent.
# The keygen prompts interactively: the tests pipe two empty lines so the
# empty passphrase is accepted.

load helpers

setup() {
    sandbox_home
    mkdir -p "$HOME/.ssh" "$TEST_SANDBOX/bin"
    # shellcheck disable=SC1090
    . "$REPO/.bashrc.d/_functions.bash"
    # shellcheck disable=SC1090
    . "$REPO/.bashrc.d/ssh.bash"
    # a mocked ssh-add: records the argument, never prompts
    cat > "$TEST_SANDBOX/bin/ssh-add" <<'SCRIPT'
#!/usr/bin/env bash
echo "$*" >> /tmp/sshadd.log
SCRIPT
    chmod +x "$TEST_SANDBOX/bin/ssh-add"
    export PATH="$TEST_SANDBOX/bin:$PATH"
    rm -f /tmp/sshadd.log
}

teardown() {
    rm -rf "$TEST_SANDBOX"
}

@test "fSshKeygen generates an ed25519 key named after the email" {
    printf '\n\n' | fSshKeygen test@example.com
    [ -f "$HOME/.ssh/example.com_test_ed25519" ]
    [ -f "$HOME/.ssh/example.com_test_ed25519.pub" ]
    [ ! -f "$HOME/.ssh/example.com_test_rsa4096" ]
    ssh-keygen -l -f "$HOME/.ssh/example.com_test_ed25519" | grep -q "ED25519"
}

@test "fSshKeygen rejects an invalid email" {
    run fSshKeygen not-an-email
    [ "$status" -ne 0 ]
    [ ! -e "$HOME/.ssh/example.com_test_ed25519" ]
}

@test "fSshKeygen refuses to overwrite an existing key" {
    printf '\n\n' | fSshKeygen test@example.com
    [ -f "$HOME/.ssh/example.com_test_ed25519" ]
    run fSshKeygen test@example.com
    [ "$status" -eq 0 ]
    grep -q "already exists" <<<"$output"
    [ -f "$HOME/.ssh/example.com_test_ed25519" ]
}

@test "fSshKeygen --rsa opts into the legacy pair" {
    printf '\n\n' | fSshKeygen --rsa test@example.com
    [ -f "$HOME/.ssh/example.com_test_rsa4096" ]
    ssh-keygen -l -f "$HOME/.ssh/example.com_test_rsa4096" | grep -q "4096"
    [ ! -f "$HOME/.ssh/example.com_test_ed25519" ]
}

@test "fSshAdd loads a key through the agent" {
    printf '\n\n' | fSshKeygen test@example.com
    fSshAdd example.com_test_ed25519
    grep -q "example.com_test_ed25519" /tmp/sshadd.log
}
