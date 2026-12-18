#!/usr/bin/env bats
# The names MyFlec defines never hide a real command: the aliases and
# functions that did are renamed, and the old names stay free.

load helpers

setup() {
    sandbox_home
    cp -r "$REPO/.bashrc.d" "$HOME/.bashrc.d"
    mkdir -p "$TEST_SANDBOX/bin"
    # Stand-ins for the tools that guard the renamed aliases, limited to
    # the calls the modules make while loading (docker: none)
    printf '#!/bin/sh\necho "docker stand-in: not run while loading: $*" >&2\nexit 2\n' \
        >"$TEST_SANDBOX/bin/docker"
    cat >"$TEST_SANDBOX/bin/gh" <<'SCRIPT'
#!/bin/sh
[ "$*" = "completion -s bash" ] || { echo "gh stand-in: unsupported: $*" >&2; exit 2; }
SCRIPT
    cat >"$TEST_SANDBOX/bin/mise" <<'SCRIPT'
#!/bin/sh
case "$*" in
"activate bash" | "completion bash") ;;
*) echo "mise stand-in: unsupported: $*" >&2; exit 2 ;;
esac
SCRIPT
    chmod +x "$TEST_SANDBOX/bin/docker" "$TEST_SANDBOX/bin/gh" "$TEST_SANDBOX/bin/mise"
}

teardown() {
    rm -rf "$TEST_SANDBOX"
}

@test "renamed: the new names are defined, the old ones are not" {
    run env -i HOME="$HOME" PATH="$TEST_SANDBOX/bin:/usr/bin:/bin" MYFLEC_LANG= \
        MYFLEC_NO_UPDATE_CHECK=1 bash --norc --noprofile -i -c '
        . "$HOME/.bashrc.d/loader"
        for n in dco pycclean venvact yout nun crr miex ghrun; do
            case "$(type -t "$n")" in alias | function) ;; *) echo "missing: $n" ;; esac
        done
        for n in dc pyclean act yo nu crun mix ghci; do
            case "$(type -t "$n")" in alias | function) echo "still defined: $n" ;; esac
        done
        echo checked'
    echo "$output" # shown when the test fails
    [[ "$output" != *"missing:"* ]]
    [[ "$output" != *"still defined:"* ]]
    [[ "$output" == *checked* ]]
}
