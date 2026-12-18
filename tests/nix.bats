#!/usr/bin/env bats
# nix.bash: the flakes aliases, and the completion script Nix ships, loaded
# from the user's profile with bash-completion only, and never twice.

load helpers

setup() {
    sandbox_home
    mkdir -p "$TEST_SANDBOX/bin"
    export REPO
}

teardown() {
    rm -rf "$TEST_SANDBOX"
}

# Source nix.bash in a clean bash whose PATH holds the stand-ins only, after
# $1 (bash-completion, say), then run $2
_in_module() {
    PATH="$TEST_SANDBOX/bin" "$BASH" --norc --noprofile -c '
        _myflec_has() { command -v "$1" >/dev/null 2>&1; }
        . "$REPO/.bashrc.d/_functions.bash"
        '"$1"'
        . "$REPO/.bashrc.d/nix.bash"
        '"$2" 2>&1
}

# bash-completion, as far as the module looks: its _init_completion
BASH_COMPLETION='_init_completion() { :; }'

# nix stand-in: the module never runs it while loading
fake_nix() {
    printf '#!/bin/sh\necho "nix stand-in: not run while loading: $*" >&2\nexit 2\n' \
        >"$TEST_SANDBOX/bin/nix"
    chmod +x "$TEST_SANDBOX/bin/nix"
}

# The completion script of a Nix profile ($1), as Nix installs it
fake_profile_completion() {
    mkdir -p "$1/share/bash-completion/completions"
    printf '%s\n' '_complete_nix() { :; }' 'complete -F _complete_nix nix' \
        >"$1/share/bash-completion/completions/nix"
}

@test "nix: without nix, it is silent and defines nothing" {
    fake_profile_completion "$HOME/.nix-profile"
    run "$BASH" --norc --noprofile -c '
        PATH="$1"
        _myflec_has() { command -v "$1" >/dev/null 2>&1; }
        _init_completion() { :; }
        . "$REPO/.bashrc.d/_functions.bash"
        before="$(alias -p; complete -p; declare -F)"
        . "$REPO/.bashrc.d/nix.bash"
        [ "$before" = "$(alias -p; complete -p; declare -F)" ] && echo unchanged
    ' _ "$TEST_SANDBOX/bin"
    [ "$output" = unchanged ]
}

@test "nix: the flakes aliases, none of npm's names" {
    fake_nix
    run _in_module '' 'alias nxd nxb nxr nxs nfu
        for n in nd nb nr ns nfc; do alias "$n" 2>/dev/null; done; echo end'
    [ "$status" -eq 0 ]
    [ "${lines[0]}" = "alias nxd='nix develop'" ]
    [ "${lines[1]}" = "alias nxb='nix build'" ]
    [ "${lines[2]}" = "alias nxr='nix run'" ]
    [ "${lines[3]}" = "alias nxs='nix shell'" ]
    [ "${lines[4]}" = "alias nfu='nix flake update'" ]
    [ "${lines[5]}" = end ]
}

@test "nix: the completion of a single-user install loads with bash-completion" {
    fake_nix
    fake_profile_completion "$HOME/.nix-profile"
    run _in_module "$BASH_COMPLETION" 'complete -p nix'
    [ "$status" -eq 0 ]
    [ "$output" = "complete -F _complete_nix nix" ]
}

@test "nix: the XDG profile works too, and the completion needs bash-completion" {
    fake_nix
    fake_profile_completion "$XDG_STATE_HOME/nix/profile"
    run _in_module "$BASH_COMPLETION" 'complete -p nix'
    [ "$output" = "complete -F _complete_nix nix" ]
    # without bash-completion, the script could not run: not loaded
    run _in_module '' 'complete -p nix 2>/dev/null || echo "no completion"'
    [ "$output" = "no completion" ]
}

@test "nix: a completion already registered is kept" {
    fake_nix
    fake_profile_completion "$HOME/.nix-profile"
    run _in_module "$BASH_COMPLETION"'
        _mine() { :; }
        complete -F _mine nix' 'complete -p nix'
    [ "$output" = "complete -F _mine nix" ]
}
