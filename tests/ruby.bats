#!/usr/bin/env bats
# ruby.bash: gem and bundler aliases, each tool on its own, and no change
# to the environment (mise, rbenv or the distribution own the gem paths).

load helpers

setup() {
    sandbox_home
    mkdir -p "$TEST_SANDBOX/bin"
    export REPO
}

teardown() {
    rm -rf "$TEST_SANDBOX"
}

# Source ruby.bash in a clean bash whose PATH holds the stand-ins only (a
# ruby of the host stays out), then run $1
_in_module() {
    PATH="$TEST_SANDBOX/bin" "$BASH" --norc --noprofile -c '
        _myflec_has() { command -v "$1" >/dev/null 2>&1; }
        . "$REPO/.bashrc.d/_functions.bash"
        . "$REPO/.bashrc.d/ruby.bash"
        '"$1" 2>&1
}

# gem or bundle stand-in: the module only defines aliases, it never runs them
fake_unrun() {
    printf '#!/bin/sh\necho "%s stand-in: not run while loading: $*" >&2\nexit 2\n' "$1" \
        >"$TEST_SANDBOX/bin/$1"
    chmod +x "$TEST_SANDBOX/bin/$1"
}

@test "ruby: without gem and bundle, it is silent and defines nothing" {
    run "$BASH" --norc --noprofile -c '
        PATH="$1"
        _myflec_has() { command -v "$1" >/dev/null 2>&1; }
        . "$REPO/.bashrc.d/_functions.bash"
        before="$(alias -p; complete -p; declare -F)"
        . "$REPO/.bashrc.d/ruby.bash"
        [ "$before" = "$(alias -p; complete -p; declare -F)" ] && echo unchanged
    ' _ "$TEST_SANDBOX/bin"
    [ "$output" = unchanged ]
}

@test "ruby: gem gets its aliases, bundle's wait for bundle" {
    fake_unrun gem
    run _in_module 'alias gein geun geli; alias be 2>/dev/null || echo "no be"'
    [ "$status" -eq 0 ]
    [ "${lines[0]}" = "alias gein='gem install'" ]
    [ "${lines[1]}" = "alias geun='gem uninstall'" ]
    [ "${lines[2]}" = "alias geli='gem list'" ]
    [ "${lines[3]}" = "no be" ]
}

@test "ruby: bundle gets be, bi, bu and bout, and no Rails or rb alias" {
    fake_unrun bundle
    run _in_module 'alias be bi bu bout
        for n in rb rc rs rt rr gein; do alias "$n" 2>/dev/null; done; echo end'
    [ "$status" -eq 0 ]
    [ "${lines[0]}" = "alias be='bundle exec'" ]
    [ "${lines[1]}" = "alias bi='bundle install'" ]
    [ "${lines[2]}" = "alias bu='bundle update'" ]
    [ "${lines[3]}" = "alias bout='bundle outdated'" ]
    [ "${lines[4]}" = end ]
}

@test "ruby: the gem paths are left alone, with or without mise" {
    unset GEM_HOME GEM_PATH
    fake_unrun gem
    fake_unrun bundle
    run _in_module 'echo "${GEM_HOME-unset}|${GEM_PATH-unset}|$PATH"'
    [ "$output" = "unset|unset|$TEST_SANDBOX/bin" ]
    fake_unrun mise
    run _in_module 'echo "${GEM_HOME-unset}|${GEM_PATH-unset}|$PATH"'
    [ "$output" = "unset|unset|$TEST_SANDBOX/bin" ]
}
