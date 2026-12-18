#!/usr/bin/env bats
# fnox.bash: secrets load through fnox's own shell hook.

load helpers

setup() {
    sandbox_home
    mkdir -p "$TEST_SANDBOX/bin"
    # fake fnox: the subcommands the module may call, nothing else
    cat >"$TEST_SANDBOX/bin/fnox" <<'SCRIPT'
#!/usr/bin/env bash
case "$1 ${2:-}" in
"activate bash")
    echo '_fnox_hook() { :; }'
    echo 'PROMPT_COMMAND="_fnox_hook${PROMPT_COMMAND:+;$PROMPT_COMMAND}"'
    ;;
"completion bash") ;;
*)
    echo "error: unrecognized subcommand '$1'" >&2
    exit 2
    ;;
esac
SCRIPT
    chmod +x "$TEST_SANDBOX/bin/fnox"
    PATH="$TEST_SANDBOX/bin:$PATH"
    # the core helpers, loaded before any tool module (_myflec_completion)
    # shellcheck disable=SC1090
    . "$REPO/.bashrc.d/_functions.bash"
    PROMPT_COMMAND="history -a"
}

teardown() {
    rm -rf "$TEST_SANDBOX"
}

@test "fnox: the activate hook runs before each prompt" {
    # shellcheck disable=SC1090
    . "$REPO/.bashrc.d/fnox.bash"
    [[ ";$PROMPT_COMMAND;" == *";_fnox_hook;"* ]]
    [[ "$PROMPT_COMMAND" != *_fnox_load* ]]
}
