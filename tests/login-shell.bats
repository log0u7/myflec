#!/usr/bin/env bats
# The loader in a login shell: the stock Debian/Ubuntu ~/.profile runs
# ~/.bashrc before it puts ~/bin and ~/.local/bin on PATH, so the loader
# starts with a PATH that lacks them.

load helpers

setup() {
    sandbox_home
    cp -r "$REPO/.bashrc.d" "$HOME/.bashrc.d"
    mkdir -p "$HOME/.local/bin"
    # mise stand-in: the two calls mise.bash makes; activation defines a
    # mise function wrapping the binary, as the real one does
    cat >"$HOME/.local/bin/mise" <<'EOF'
#!/bin/sh
case "$1 $2" in
"activate bash") echo 'mise() { command mise "$@"; }' ;;
"completion bash") ;;
*) echo "mise stand-in: unsupported: $*" >&2; exit 2 ;;
esac
EOF
    chmod +x "$HOME/.local/bin/mise"
}

teardown() {
    rm -rf "$TEST_SANDBOX"
}

# The loader in a clean shell whose PATH is $1, then the commands $2
_login_load() {
    env -i HOME="$HOME" PATH="$1" MYFLEC_NO_UPDATE_CHECK=1 \
        bash --norc --noprofile -c '. "$HOME/.bashrc.d/loader"; eval "$1"' _ "$2"
}

@test "loader: a tool of ~/.local/bin is seen, mise gets activated" {
    run _login_load /usr/bin:/bin 'type -t mise; alias mi'
    [ "$status" -eq 0 ]
    [ "${lines[0]}" = function ]
    [ "${lines[1]}" = "alias mi='mise'" ]
}

@test "loader: ~/.local/bin already on PATH stays where it is, once" {
    run _login_load "/usr/bin:$HOME/.local/bin:/bin" 'echo "$PATH"'
    [ "$status" -eq 0 ]
    [[ "${lines[-1]}" == *"/usr/bin:$HOME/.local/bin:/bin"* ]]
    [ "$(tr ':' '\n' <<<"${lines[-1]}" | grep -cx "$HOME/.local/bin")" -eq 1 ]
}
