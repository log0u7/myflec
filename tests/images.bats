#!/usr/bin/env bats
# The container fallbacks run images that exist: tags checked on Docker Hub
# (charmcli/glow publishes v3.1, no v3; yshavit/mdq 0.10.0, no v), and
# mdq's relative entrypoint (./mdq from /) made absolute for -w /work.

load helpers

setup() {
    sandbox_home
    # docker on PATH, nothing else: no native glow or mdq. Never run here.
    mkdir -p "$TEST_SANDBOX/bin"
    printf '%s\n' '#!/bin/sh' 'echo "fake docker: not run by this test" >&2' 'exit 1' >"$TEST_SANDBOX/bin/docker"
    chmod +x "$TEST_SANDBOX/bin/docker"
    PATH="$TEST_SANDBOX/bin:/usr/bin:/bin"
    unset MYFLEC_CONTAINER_ENGINE
    # shellcheck disable=SC1090
    . "$REPO/.bashrc.d/_functions.bash"
}

teardown() {
    rm -rf "$TEST_SANDBOX"
}

@test "glow runs the published charmcli/glow:v3.1 image" {
    command -v glow >/dev/null && skip "a native glow is installed"
    # shellcheck disable=SC1090
    . "$REPO/.bashrc.d/glow.bash"
    [[ "$(alias glow)" == *" docker.io/charmcli/glow:v3.1'" ]]
}

@test "mdq runs yshavit/mdq:0.10.0 with its absolute entrypoint" {
    command -v mdq >/dev/null && skip "a native mdq is installed"
    # shellcheck disable=SC1090
    . "$REPO/.bashrc.d/mdq.bash"
    [[ "$(alias mdq)" == *" --entrypoint /mdq docker.io/yshavit/mdq:0.10.0'" ]]
    [[ "$(alias mdq)" == *"-w /work"* ]]
}
