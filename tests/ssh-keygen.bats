#!/usr/bin/env bats
# fSshKeygen: an ed25519 key by default, --rsa adds an rsa4096 one, an
# existing key is never overwritten; fSshAdd: loads a key into a fake agent.
# ssh-keygen reads a passphrase from the terminal or an askpass program,
# never from stdin: a forced askpass answers an empty line, so no test ever
# waits on a terminal. A rerun on an existing key reads /dev/null: without
# the guard, ssh-keygen would ask on stdin to overwrite, and the test must
# fail, not wait.

load helpers

setup() {
    sandbox_home
    mkdir -p "$HOME/.ssh" "$TEST_SANDBOX/bin"
    printf '#!/bin/sh\necho\n' >"$TEST_SANDBOX/bin/askpass"
    # a fake ssh-add: records its argument, never prompts
    printf '#!/bin/sh\necho "$*" >>"$SSHADD_LOG"\n' >"$TEST_SANDBOX/bin/ssh-add"
    chmod +x "$TEST_SANDBOX/bin/askpass" "$TEST_SANDBOX/bin/ssh-add"
    export SSH_ASKPASS="$TEST_SANDBOX/bin/askpass" SSH_ASKPASS_REQUIRE=force
    export SSHADD_LOG="$TEST_SANDBOX/sshadd.log"
    # a set SSH_AUTH_SOCK keeps the agent wiring of ssh.bash inert (it
    # would start a keychain agent nobody stops)
    export SSH_AUTH_SOCK="$TEST_SANDBOX/agent.sock"
    # shellcheck disable=SC1090
    . "$REPO/.bashrc.d/_functions.bash"
    # shellcheck disable=SC1090
    . "$REPO/.bashrc.d/ssh.bash"
    export PATH="$TEST_SANDBOX/bin:$PATH"
}

teardown() {
    rm -rf "$TEST_SANDBOX"
}

@test "fSshKeygen generates an ed25519 key named after the email" {
    fSshKeygen test@example.com
    ssh-keygen -l -f "$HOME/.ssh/example.com_test_ed25519" | grep -q "(ED25519)$"
    [ -f "$HOME/.ssh/example.com_test_ed25519.pub" ]
    [ ! -e "$HOME/.ssh/example.com_test_rsa4096" ]
}

@test "fSshKeygen --rsa adds an rsa4096 key to the ed25519 one" {
    fSshKeygen --rsa test@example.com
    ssh-keygen -l -f "$HOME/.ssh/example.com_test_ed25519" | grep -q "(ED25519)$"
    ssh-keygen -l -f "$HOME/.ssh/example.com_test_rsa4096" | grep -q "^4096 .*(RSA)$"
}

@test "fSshKeygen --rsa keeps an existing ed25519 key" {
    local before
    fSshKeygen test@example.com
    before="$(cat "$HOME/.ssh/example.com_test_ed25519.pub")"
    run fSshKeygen --rsa test@example.com </dev/null
    [ "$status" -eq 0 ]
    [[ "$output" == *"example.com_test_ed25519 keypair already exists"* ]]
    [ "$(cat "$HOME/.ssh/example.com_test_ed25519.pub")" = "$before" ]
    [ -f "$HOME/.ssh/example.com_test_rsa4096" ]
}

@test "fSshKeygen never overwrites an existing key" {
    local before
    fSshKeygen test@example.com
    before="$(cat "$HOME/.ssh/example.com_test_ed25519.pub")"
    run fSshKeygen test@example.com </dev/null
    [ "$status" -eq 0 ]
    [[ "$output" == *"already exists"* ]]
    [ "$(cat "$HOME/.ssh/example.com_test_ed25519.pub")" = "$before" ]
}

@test "fSshKeygen rejects an invalid email" {
    run fSshKeygen not-an-email
    [ "$status" -eq 1 ]
    [[ "$output" == *"not-an-email is not a valid email"* ]]
    [ -z "$(ls -A "$HOME/.ssh")" ]
}

@test "fSshKeygen without an email prints its usage" {
    run fSshKeygen --rsa
    [ "$status" -eq 1 ]
    [[ "$output" == *"Usage: fSshKeygen [--rsa] <email>"* ]]
}

@test "fSshAdd loads a key through the agent" {
    fSshKeygen test@example.com
    fSshAdd example.com_test_ed25519
    grep -qxF "$HOME/.ssh/example.com_test_ed25519" "$SSHADD_LOG"
}
