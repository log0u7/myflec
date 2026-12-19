#!/usr/bin/env bats
# myflec enable|disable: the loader skips the tool modules you disabled,
# their files stay, and core modules always load.

load helpers

setup() {
    sandbox_home
    sandbox_modules
    LIST="$XDG_CONFIG_HOME/myflec/disabled"
    # The loader starts starship when installed: keep its hooks out
    starship() { :; }
}

teardown() {
    rm -rf "$TEST_SANDBOX"
}

# A new interactive-like shell: which module aliases does the loader define?
new_shell() {
    bash -c 'starship() { :; }; . ~/.bashrc.d/loader; alias -p' | sed -n "s/^alias \([a-z]*\)=.*/\1/p" | tr '\n' ' '
}

@test "disable: new shells skip the module, its file stays" {
    # shellcheck disable=SC1090
    . "$HOME/.bashrc.d/loader"
    run fMyflec disable alpha
    [ "$status" -eq 0 ]
    [[ "$output" == *"Disabled: alpha."* ]]
    [ "$(cat "$LIST")" = "alpha" ]
    [ -f "$HOME/.bashrc.d/alpha.bash" ]
    [ "$(new_shell)" = "beta " ]
}

@test "disable, then reload: the module's aliases leave the current shell" {
    # shellcheck disable=SC1090
    . "$HOME/.bashrc.d/loader"
    [ "$(alias alpha)" = "alias alpha='echo alpha'" ]
    fMyflec disable alpha >/dev/null
    fMyflec reload >/dev/null
    [ -z "$(alias alpha 2>/dev/null)" ]
    [ "$(alias beta)" = "alias beta='echo beta'" ]
}

@test "enable: the module loads again, the other lines of the list stay" {
    mkdir -p "${LIST%/*}"
    printf '%s\n' '# off on this machine' 'alpha' 'beta  # noisy' >"$LIST"
    # shellcheck disable=SC1090
    . "$HOME/.bashrc.d/loader"
    [ -z "$(alias alpha 2>/dev/null)" ]
    [ -z "$(alias beta 2>/dev/null)" ]
    run fMyflec enable alpha
    [ "$status" -eq 0 ]
    [[ "$output" == *"Enabled: alpha."* ]]
    [ "$(cat "$LIST")" = "$(printf '%s\n' '# off on this machine' 'beta  # noisy')" ]
    fMyflec reload >/dev/null
    [ "$(alias alpha)" = "alias alpha='echo alpha'" ]
    [ -z "$(alias beta 2>/dev/null)" ]
}

@test "a .bash suffix, a repeat and a list without its final newline" {
    mkdir -p "${LIST%/*}"
    printf 'beta' >"$LIST"
    # shellcheck disable=SC1090
    . "$HOME/.bashrc.d/loader"
    run fMyflec disable alpha.bash beta
    [ "$status" -eq 0 ]
    [[ "$output" == *"Disabled: alpha."* ]]
    [[ "$output" == *"Already disabled: beta."* ]]
    [ "$(cat "$LIST")" = "$(printf '%s\n' beta alpha)" ]
    run fMyflec enable beta alpha
    [ "$status" -eq 0 ]
    [ -z "$(cat "$LIST")" ]
    [ "$(new_shell)" = "alpha beta " ]
    run fMyflec enable alpha
    [ "$status" -eq 0 ]
    [[ "$output" == *"Not disabled: alpha."* ]]
}

@test "a wrong name, a core module or no name changes nothing" {
    # shellcheck disable=SC1090
    . "$HOME/.bashrc.d/loader"
    run fMyflec disable alpha nope
    [ "$status" -eq 1 ]
    [[ "$output" == *"no module 'nope'"* ]]
    run fMyflec disable myflec
    [ "$status" -eq 1 ]
    [[ "$output" == *"myflec is a core module"* ]]
    run fMyflec disable _myflec
    [ "$status" -eq 1 ]
    run fMyflec disable ../alpha
    [ "$status" -eq 1 ]
    run fMyflec disable
    [ "$status" -eq 1 ]
    [[ "$output" == *"Usage: myflec disable <module>..."* ]]
    [ ! -e "$LIST" ]
    [ "$(new_shell)" = "alpha beta " ]
}

@test "status counts the disabled modules and --modules lists them" {
    sandbox_git
    # shellcheck disable=SC1090
    . "$HOME/.bashrc.d/loader"
    fMyflec disable alpha >/dev/null
    run fMyflec status --modules
    [ "$status" -eq 0 ]
    [[ "$output" == *"modules         2 (1 core, 1 tool, 1 disabled)"* ]]
    # the list, in load order: core, tools, then the disabled ones
    [[ "$output" == *$'\ncore  myflec\ntool  beta\ntool  alpha (disabled)' ]]
}

@test "MYFLEC_DEBUG names the disabled modules" {
    mkdir -p "${LIST%/*}"
    echo alpha >"$LIST"
    run bash -c 'starship() { :; }; MYFLEC_DEBUG=1; . ~/.bashrc.d/loader'
    [[ "$output" == *"beta configuration loaded"* ]]
    [[ "$output" == *"- alpha disabled (myflec enable alpha)"* ]]
    [[ "$output" != *"alpha configuration loaded"* ]]
}

@test "the disabled list: a name with blanks and a comment is that name" {
    mkdir -p "${LIST%/*}"
    printf '\t beta  # noisy\n' >"$LIST"
    # shellcheck disable=SC1090
    . "$HOME/.bashrc.d/loader"
    [ -z "$(alias beta 2>/dev/null)" ]
    run fMyflec disable beta
    [[ "$output" == *"Already disabled: beta."* ]]
    run fMyflec enable beta
    [[ "$output" == *"Enabled: beta."* ]]
    [ ! -s "$LIST" ]
}
