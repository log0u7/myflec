#!/usr/bin/env bats
# bun.bash: bash completion (cached, whatever the login shell), the
# aliases, and the official installer's ~/.bun/bin when bun is not on PATH.

load helpers

setup() {
    sandbox_home
    mkdir -p "$TEST_SANDBOX/bin" "$TEST_SANDBOX/core"
    # PATH holds the stand-ins and the three commands the completion cache
    # runs: a bun of the host stays out
    local c
    for c in mkdir mv rm; do
        ln -s "$(type -P "$c")" "$TEST_SANDBOX/core/$c"
    done
    export REPO
}

teardown() {
    rm -rf "$TEST_SANDBOX"
}

# Source bun.bash in a clean bash, then run $1
_in_module() {
    PATH="$TEST_SANDBOX/bin:$TEST_SANDBOX/core" "$BASH" --norc --noprofile -c '
        _myflec_has() { command -v "$1" >/dev/null 2>&1; }
        . "$REPO/.bashrc.d/_functions.bash"
        . "$REPO/.bashrc.d/bun.bash"
        '"$1" 2>&1
}

# bun stand-in in $1: `bun completions` prints the script of the shell
# that SHELL names, as the real one does on a pipe; each run is logged
fake_bun() {
    mkdir -p "$1"
    cat >"$1/bun" <<'SCRIPT'
#!/bin/sh
echo "$*" >>"$HOME/bun.calls"
[ "$*" = completions ] || { echo "error: unknown command: $*" >&2; exit 1; }
case "${SHELL:-}" in
*bash)
    echo '_bun_completions() { :; }'
    echo 'complete -F _bun_completions bun'
    ;;
*zsh) printf '%s\n' '#compdef bun' '_bun() { :; }' ;;
*)
    echo 'error: Unknown or unsupported shell. Please set $SHELL to one of zsh, fish, or bash.' >&2
    exit 1
    ;;
esac
SCRIPT
    chmod +x "$1/bun"
}

@test "bun: without bun, it is silent and defines nothing" {
    run "$BASH" --norc --noprofile -c '
        PATH="$1"
        _myflec_has() { command -v "$1" >/dev/null 2>&1; }
        . "$REPO/.bashrc.d/_functions.bash"
        before="$(alias -p; complete -p; declare -F; echo "$PATH")"
        . "$REPO/.bashrc.d/bun.bash"
        [ "$before" = "$(alias -p; complete -p; declare -F; echo "$PATH")" ] && echo unchanged
    ' _ "$TEST_SANDBOX/bin:$TEST_SANDBOX/core"
    [ "$output" = unchanged ]
}

@test "bun: the bash completion is cached, even when the login shell is zsh" {
    fake_bun "$TEST_SANDBOX/bin"
    export SHELL=/usr/bin/zsh
    _in_module 'true'
    run _in_module 'complete -p bun; echo "SHELL=$SHELL"'
    [ "$status" -eq 0 ]
    [ "${lines[0]}" = "complete -F _bun_completions bun" ]
    [ "${lines[1]}" = "SHELL=/usr/bin/zsh" ]
    # two shells, one run of bun completions
    [ "$(cat "$HOME/bun.calls")" = completions ]
    [ -s "$XDG_CACHE_HOME/myflec/completions/bun.bash" ]
}

@test "bun: the aliases, without the names that bundler or real commands hold" {
    fake_bun "$TEST_SANDBOX/bin"
    run _in_module 'alias bx ba bad brm bin brun bt
        for n in b bi br bd bb bu; do alias "$n" 2>/dev/null; done; echo end'
    [ "$status" -eq 0 ]
    [ "${lines[0]}" = "alias bx='bunx'" ]
    [ "${lines[1]}" = "alias ba='bun add'" ]
    [ "${lines[2]}" = "alias bad='bun add -d'" ]
    [ "${lines[3]}" = "alias brm='bun remove'" ]
    [ "${lines[4]}" = "alias bin='bun install'" ]
    [ "${lines[5]}" = "alias brun='bun run'" ]
    [ "${lines[6]}" = "alias bt='bun test'" ]
    [ "${lines[7]}" = end ]
}

@test "bun: the official installer's ~/.bun/bin joins PATH when bun is not on it" {
    unset BUN_INSTALL
    fake_bun "$HOME/.bun/bin"
    run _in_module 'echo "$BUN_INSTALL|$PATH"; alias bx'
    [ "${lines[0]}" = "$HOME/.bun|$HOME/.bun/bin:$TEST_SANDBOX/bin:$TEST_SANDBOX/core" ]
    [ "${lines[1]}" = "alias bx='bunx'" ]
    # a bun already on PATH (mise, a package) keeps PATH as it is
    fake_bun "$TEST_SANDBOX/bin"
    run _in_module 'echo "${BUN_INSTALL-unset}|$PATH"'
    [ "$output" = "unset|$TEST_SANDBOX/bin:$TEST_SANDBOX/core" ]
}
