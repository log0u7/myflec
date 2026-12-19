#!/usr/bin/env bats
# The "Do not break" rules of AGENTS.md that no other test held: bat
# never takes cat, GIT_PAGER is delta only with delta, the hook order is
# fnox then direnv, and dot exists only with the backup repo.

load helpers

setup() {
    sandbox_home
    mkdir -p "$TEST_SANDBOX/bin"
    export REPO
}

teardown() {
    rm -rf "$TEST_SANDBOX"
}

# Stand-in $1 that prints $2 for the arguments "$3", and refuses the rest
fake() {
    cat >"$TEST_SANDBOX/bin/$1" <<SCRIPT
#!/bin/sh
[ "\$*" = "$3" ] || { echo "$1 stand-in: only '$3', not: \$*" >&2; exit 2; }
cat <<'OUT'
$2
OUT
SCRIPT
    chmod +x "$TEST_SANDBOX/bin/$1"
}

# Source the modules $2... in a clean bash whose PATH holds the stand-ins
# (and the system tools), then run $1
_with() {
    local _code="$1"
    shift
    PATH="$TEST_SANDBOX/bin:/usr/bin:/bin" "$BASH" --norc --noprofile -c '
        _MYFLEC_HELPERS_ONLY=1 . "$REPO/.bashrc.d/loader"
        . "$REPO/.bashrc.d/_functions.bash"
        code="$1"; shift
        for m in "$@"; do . "$REPO/.bashrc.d/$m.bash"; done
        eval "$code"' _ "$_code" "$@" 2>&1
}

@test "invariants: bat brings catp, never a cat alias" {
    fake bat '' --version
    run _with 'alias catp; alias cat 2>/dev/null || echo "no cat alias"' bat
    [ "${lines[0]}" = "alias catp='bat -p'" ]
    [ "${lines[1]}" = "no cat alias" ]
}

@test "invariants: GIT_PAGER is delta only when delta is installed" {
    run _with 'echo "pager=${GIT_PAGER-unset}"' delta
    [ "$output" = "pager=unset" ]
    fake delta '' --version
    run _with 'echo "pager=${GIT_PAGER-unset}"' delta
    [ "$output" = "pager=delta" ]
}

@test "invariants: hook order in PROMPT_COMMAND is fnox, then direnv" {
    # the hooks as the real tools print them: each prepends itself
    fake direnv '_direnv_hook() { :; }
if ! [[ "${PROMPT_COMMAND:-}" =~ _direnv_hook ]]; then
  PROMPT_COMMAND="_direnv_hook${PROMPT_COMMAND:+;$PROMPT_COMMAND}"
fi' 'hook bash'
    cat >"$TEST_SANDBOX/bin/fnox" <<'SCRIPT'
#!/bin/sh
case "$*" in
"activate bash") printf '%s\n' '_fnox_hook() { :; }' 'PROMPT_COMMAND="_fnox_hook${PROMPT_COMMAND:+;$PROMPT_COMMAND}"' ;;
"completion bash") ;;
*) echo "fnox stand-in: not $*" >&2; exit 2 ;;
esac
SCRIPT
    chmod +x "$TEST_SANDBOX/bin/fnox"
    # both modules, in the order the loader gives them (_myflec_modules)
    mkdir -p "$HOME/.bashrc.d"
    cp "$REPO/.bashrc.d/fnox.bash" "$REPO/.bashrc.d/direnv.bash" "$HOME/.bashrc.d/"
    run _with '
        PROMPT_COMMAND="history -a"
        while IFS= read -r m; do . "$m"; done < <(_myflec_modules "$HOME/.bashrc.d")
        echo "$PROMPT_COMMAND"'
    [ "$output" = "_fnox_hook;_direnv_hook;history -a" ]
}

@test "invariants: dot exists only once the backup repo does" {
    run "$BASH" --norc --noprofile -c '. "$REPO/.bashrc.d/_dotfiles.bash"; alias dot 2>/dev/null || echo "no dot"'
    [ "$output" = "no dot" ]
    git init -q --bare "$HOME/.dotfiles"
    run "$BASH" --norc --noprofile -c '. "$REPO/.bashrc.d/_dotfiles.bash"; alias dot'
    [ "$output" = "alias dot='_dot_git'" ]
}
