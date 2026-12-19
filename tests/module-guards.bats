#!/usr/bin/env bats
# Every tool module, its tools absent: silent, and it defines nothing
# (aliases, functions, completions, environment). The exceptions are
# named, with their reason: a new unguarded module fails this test.

load helpers

setup() {
    sandbox_home
    mkdir -p "$TEST_SANDBOX/empty"
}

teardown() {
    rm -rf "$TEST_SANDBOX"
}

# Modules that define names without their tool, on purpose:
# - go, nodejs, python, rust: their aliases resolve when called, and mise
#   puts the tools on PATH only once mise.bash loads, after them; without
#   mise, rust and nodejs prepare ~/.cargo/bin and NVM_DIR so that rustup
#   and nvm themselves are found
# - ssh: OpenSSH is assumed; the key and agent helpers check it when run
# - vim: ':q' typed in a shell answers that this is not vim
OWN_NAMES=" go nodejs python rust ssh vim "

# Source module $1 in a bash whose PATH is an empty directory (builtins
# only: no tool exists); print what it printed, then every name it added
_module_without_tools() {
    PATH="$TEST_SANDBOX/empty" "$BASH" --norc --noprofile -c '
        _MYFLEC_HELPERS_ONLY=1 . "$1/.bashrc.d/loader"
        . "$1/.bashrc.d/_functions.bash"
        snap() { alias -p; complete -p; declare -F; declare -px; }
        before="$(snap)"
        . "$1/.bashrc.d/$2.bash" >"$3/out" 2>&1
        after="$(snap)"
        printf "%s" "$(<"$3/out")"
        declare -A seen
        while IFS= read -r l; do seen[$l]=1; done <<<"$before"
        while IFS= read -r l; do [ -n "${seen[$l]+x}" ] || printf "\nNEW %s" "$l"; done <<<"$after"
    ' _ "$REPO" "$1" "$TEST_SANDBOX"
}

@test "module guards: every tool module is silent without its tools" {
    local f name out failed=""
    for f in "$REPO"/.bashrc.d/[a-z]*.bash; do
        name="${f##*/}"
        name="${name%.bash}"
        out="$(_module_without_tools "$name")"
        out="${out%%$'\n'NEW *}"
        [ -z "$out" ] || failed+=" $name: $out;"
    done
    [ -z "$failed" ] || {
        echo "printed something:$failed"
        return 1
    }
}

@test "module guards: without its tools, a module defines nothing, but the named ones" {
    local f name out failed=""
    for f in "$REPO"/.bashrc.d/[a-z]*.bash; do
        name="${f##*/}"
        name="${name%.bash}"
        [[ "$OWN_NAMES" == *" $name "* ]] && continue
        out="$(_module_without_tools "$name")"
        [[ "$out" != *"NEW "* ]] || failed+=" $name:${out#*NEW };"
    done
    [ -z "$failed" ] || {
        echo "defined without its tool:$failed"
        return 1
    }
}
