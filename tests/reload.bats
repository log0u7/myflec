#!/usr/bin/env bats
# myflec reload: MyFlec's aliases are refreshed, everyone else's survive.

load helpers

setup() {
    sandbox_home
    mkdir -p "$HOME/.bashrc.d"
    cp "$REPO/.bashrc.d/loader" "$REPO/.bashrc.d/_myflec.bash" "$HOME/.bashrc.d/"
    # A tool module: one new alias, one redefining an alias of ~/.bashrc
    printf "%s\n" "alias zzmod='echo module'" "alias ll='ls -l'" \
        >"$HOME/.bashrc.d/zz.bash"
    # The loader starts starship when installed: keep its hooks out
    starship() { :; }
}

teardown() {
    rm -rf "$TEST_SANDBOX"
}

@test "reload keeps the aliases defined before the loader" {
    alias ll='ls -alF' mine='echo mine'
    # shellcheck disable=SC1090
    . "$HOME/.bashrc.d/loader"
    fMyflec reload >/dev/null
    [ "$(alias mine)" = "alias mine='echo mine'" ]
    [ "$(alias zzmod)" = "alias zzmod='echo module'" ]
    [ "$(alias ll)" = "alias ll='ls -l'" ]
}

@test "reload drops a module alias and puts back the one it replaced" {
    alias ll='ls -alF'
    # shellcheck disable=SC1090
    . "$HOME/.bashrc.d/loader"
    : >"$HOME/.bashrc.d/zz.bash" # the module no longer defines them
    fMyflec reload >/dev/null
    [ -z "$(alias zzmod 2>/dev/null)" ]
    [ "$(alias ll)" = "alias ll='ls -alF'" ]
}

@test "reload keeps an alias defined in the shell after startup" {
    # shellcheck disable=SC1090
    . "$HOME/.bashrc.d/loader"
    alias later='echo later'
    fMyflec reload >/dev/null
    fMyflec reload >/dev/null
    [ "$(alias later)" = "alias later='echo later'" ]
}
