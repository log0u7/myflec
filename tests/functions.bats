#!/usr/bin/env bats
# _functions.bash: setup_tool_path and _myflec_docker_fallback.

load helpers

setup() {
    sandbox_home
    mkdir -p "$TEST_SANDBOX/bin"
    # shellcheck disable=SC1090
    . "$REPO/.bashrc.d/_functions.bash"
}

teardown() {
    rm -rf "$TEST_SANDBOX"
}

@test "setup_tool_path exports the variable and prepends the dir once" {
    PATH="/usr/bin:/bin"
    setup_tool_path TOOL_HOME "$TEST_SANDBOX/tool"
    setup_tool_path TOOL_HOME "$TEST_SANDBOX/tool"
    [ "$TOOL_HOME" = "$TEST_SANDBOX/tool" ]
    [ "$PATH" = "$TEST_SANDBOX/tool:/usr/bin:/bin" ]
}

@test "setup_tool_path prepends the bin subdirectory" {
    PATH="/usr/bin:/bin"
    setup_tool_path TOOL_HOME "$TEST_SANDBOX/tool" /bin
    [ "$TOOL_HOME" = "$TEST_SANDBOX/tool" ]
    [ "$PATH" = "$TEST_SANDBOX/tool/bin:/usr/bin:/bin" ]
}

@test "setup_tool_path leaves a dir already in PATH where it is" {
    PATH="/usr/bin:$TEST_SANDBOX/tool:/bin"
    setup_tool_path TOOL_HOME "$TEST_SANDBOX/tool"
    [ "$PATH" = "/usr/bin:$TEST_SANDBOX/tool:/bin" ]
}

@test "docker fallback keeps the native binary, even with docker present" {
    printf '#!/bin/sh\n' >"$TEST_SANDBOX/bin/nativetool"
    printf '#!/bin/sh\n' >"$TEST_SANDBOX/bin/docker"
    chmod +x "$TEST_SANDBOX/bin/nativetool" "$TEST_SANDBOX/bin/docker"
    PATH="$TEST_SANDBOX/bin:$PATH"
    # called in this shell, not through run: an alias it defined stays here
    _myflec_docker_fallback nativetool fake/image
    run alias nativetool
    [ "$status" -ne 0 ]
}

@test "docker fallback aliases an absent tool to a docker run as the caller" {
    printf '#!/bin/sh\n' >"$TEST_SANDBOX/bin/docker"
    chmod +x "$TEST_SANDBOX/bin/docker"
    PATH="$TEST_SANDBOX/bin:$PATH"
    _myflec_docker_fallback absenttool fake/image
    run alias absenttool
    [ "$status" -eq 0 ]
    [[ "$output" == *"docker run --rm"*"--user"*"fake/image"* ]]
}
