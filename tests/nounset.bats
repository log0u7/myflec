#!/usr/bin/env bats
# MyFlec in a shell with set -u (nounset): every module loads, myflec
# reload works, and the shell keeps its setting. The atuin stand-in prints
# init code that reads an unset variable, as real third-party code may.

load helpers

setup() {
    sandbox_home
    cp -r "$REPO/.bashrc.d" "$HOME/.bashrc.d"
    mkdir -p "$TEST_SANDBOX/bin"
    cat >"$TEST_SANDBOX/bin/atuin" <<'SCRIPT'
#!/bin/sh
[ "$1 $2" = "init bash" ] || { echo "atuin stand-in: unsupported: $*" >&2; exit 2; }
echo ': "${atuin_stand_in_unset_variable}"'
SCRIPT
    chmod +x "$TEST_SANDBOX/bin/atuin"
}

teardown() {
    rm -rf "$TEST_SANDBOX"
}

@test "set -u: every module loads, reload works, nounset stays on" {
    local modules
    modules="$(ls "$HOME"/.bashrc.d/*.bash | wc -l)"
    # MYFLEC_LANG empty: messages stay in the C locale, whatever the host has
    run env -i HOME="$HOME" PATH="$TEST_SANDBOX/bin:/usr/bin:/bin" MYFLEC_DEBUG=1 \
        MYFLEC_LANG= MYFLEC_NO_UPDATE_CHECK=1 bash --norc --noprofile -u -i -c \
        '. "$HOME/.bashrc.d/loader"; fMyflec reload; case $- in *u*) echo "nounset on" ;; esac'
    [ "$status" -eq 0 ]
    [[ "$output" != *"unbound variable"* ]]
    [ "$(grep -c 'configuration loaded' <<<"$output")" -eq "$modules" ]
    [[ "$output" == *"MyFlec reloaded"* ]]
    [[ "$output" == *"nounset on"* ]]
}

@test "set -u: a non-interactive shell loads every module too" {
    local modules
    modules="$(ls "$HOME"/.bashrc.d/*.bash | wc -l)"
    run env -i HOME="$HOME" PATH=/usr/bin:/bin MYFLEC_LANG= MYFLEC_NO_UPDATE_CHECK=1 \
        bash --norc --noprofile -u -c 'MYFLEC_DEBUG=1; . "$HOME/.bashrc.d/loader"'
    [ "$status" -eq 0 ]
    [ "$(grep -c 'configuration loaded' <<<"$output")" -eq "$modules" ]
}
