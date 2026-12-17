#!/usr/bin/env bats
# _functions.bash: the shared helpers.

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

@test "setup_tool_path prepends the tool dir once" {
    export PATH="/usr/bin:/bin"
    setup_tool_path "TOOL_PATH" "$TEST_SANDBOX/tool"
    [[ "$PATH" == "$TEST_SANDBOX/tool:"* ]]
    # a second call deduplicates
    setup_tool_path "TOOL_PATH" "$TEST_SANDBOX/tool"
    [[ "$PATH" == "$TEST_SANDBOX/tool:"* ]]
    [[ "$PATH" != *"$TEST_SANDBOX/tool:$TEST_SANDBOX/tool"* ]]
}

@test "setup_tool_path keeps a preset dir first" {
    export PATH="/usr/bin:/bin"
    local _dir="$TEST_SANDBOX/keep"
    mkdir -p "$_dir"
    setup_tool_path "TOOL_PATH" "$_dir"
    setup_tool_path "TOOL_PATH" "$TEST_SANDBOX/tool"
    # the last call wins the first place, the earlier dir stays in PATH
    [[ "$PATH" == "$TEST_SANDBOX/tool:"* ]]
    [[ "$PATH" == *"$_dir:"* ]]
}

@test "docker fallback uses the native binary when present" {
    # a fake native binary: the fallback returns 0 and defines no alias
    mkdir -p "$TEST_SANDBOX/bin"
    printf '#!/usr/bin/env bash\necho native\n' > "$TEST_SANDBOX/bin/nativetool"
    chmod +x "$TEST_SANDBOX/bin/nativetool"
    export PATH="$TEST_SANDBOX/bin:$PATH"
    run _myflec_docker_fallback nativetool fake/image
    [ "$status" -eq 0 ]
    ! alias -p 2>/dev/null | grep -q "nativetool"
}

@test "docker fallback aliases the tool when the binary is absent" {
    # no native binary: the fallback defines the docker-run alias; aliases
    # only expand in interactive shells, so the assertion runs in a shell
    mkdir -p "$TEST_SANDBOX/bin"
    printf '#!/usr/bin/env bash\necho docker\n' > "$TEST_SANDBOX/bin/docker"
    chmod +x "$TEST_SANDBOX/bin/docker"
    run bash -c "export PATH='$TEST_SANDBOX/bin:\$PATH'; \
        _myflec_has() { command -v \"\$1\" >/dev/null 2>&1; }; \
        . '$REPO/.bashrc.d/_functions.bash'; \
        _myflec_docker_fallback absenttool fake/image; alias absenttool"
    [ "$status" -eq 0 ]
    [[ "$output" == *"fake/image"* ]]
}
