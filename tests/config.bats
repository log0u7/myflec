#!/usr/bin/env bats
# _config.bash: MYFLEC_LANG picks the locale, only when the system has it.

load helpers

setup() {
    sandbox_home
    export LANG=C.UTF-8
    # The locales this fake system provides, as locale -a prints them
    locale() { printf '%s\n' C C.utf8 POSIX en_US.utf8 fr_FR.utf8; }
}

teardown() {
    rm -rf "$TEST_SANDBOX"
}

_load_config() {
    # shellcheck disable=SC1090
    . "$REPO/.bashrc.d/_config.bash"
}

@test "locale: fr_FR.UTF-8 by default when available" {
    unset MYFLEC_LANG
    _load_config
    [ "$LANG" = fr_FR.UTF-8 ]
}

@test "locale: MYFLEC_LANG picks another available locale" {
    MYFLEC_LANG=en_US.UTF-8
    _load_config
    [ "$LANG" = en_US.UTF-8 ]
}

@test "locale: an empty MYFLEC_LANG keeps the system locale" {
    MYFLEC_LANG=
    _load_config
    [ "$LANG" = C.UTF-8 ]
}

@test "locale: an unavailable locale is never set" {
    MYFLEC_LANG=de_DE.UTF-8
    _load_config
    [ "$LANG" = C.UTF-8 ]
}
