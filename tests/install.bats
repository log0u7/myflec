#!/usr/bin/env bats
# install.sh from a local clone (-C): the modules land in ~/.bashrc.d, the
# loader is hooked into ~/.bashrc once, the Fedora/RHEL loop is flagged.

load helpers

setup() {
    sandbox_home
}

teardown() {
    rm -rf "$TEST_SANDBOX"
}

# install.sh with the repo under test as the clone, detached from the
# terminal (setsid, stdin /dev/null): a confirmation that --yes failed to
# skip fails the test instead of waiting for an answer on /dev/tty
install_from_repo() {
    setsid -w bash "$REPO/install.sh" -C "$REPO" --yes </dev/null
}

@test "install: deploys the modules, hooks the loader into ~/.bashrc once" {
    # the stock Debian/Ubuntu ~/.bashrc, in short
    cat >"$HOME/.bashrc" <<'EOF'
# ~/.bashrc: executed by bash(1) for non-login shells.
case $- in
    *i*) ;;
      *) return;;
esac
HISTCONTROL=ignoreboth
if [ -f ~/.bash_aliases ]; then
    . ~/.bash_aliases
fi
EOF
    cp "$HOME/.bashrc" "$TEST_SANDBOX/stock"
    run install_from_repo
    [ "$status" -eq 0 ]
    # the modules of the clone's HEAD (what deploy archives), exactly
    mkdir "$TEST_SANDBOX/head"
    git -C "$REPO" archive HEAD .bashrc.d | tar -x -C "$TEST_SANDBOX/head"
    diff -r "$TEST_SANDBOX/head/.bashrc.d" "$HOME/.bashrc.d"
    [ "$(cat "$XDG_STATE_HOME/myflec/deployed")" = "$(git -C "$REPO" rev-parse HEAD)" ]
    # the stock lines kept, the profile snippet appended once, no warning
    cmp "$HOME/.bashrc" <(cat "$TEST_SANDBOX/stock" "$REPO/profile")
    [[ "$output" != *"also sources every file of ~/.bashrc.d"* ]]
    # a second run appends nothing
    run install_from_repo
    [ "$status" -eq 0 ]
    cmp "$HOME/.bashrc" <(cat "$TEST_SANDBOX/stock" "$REPO/profile")
}

@test "install: warns about the Fedora/RHEL loop over ~/.bashrc.d" {
    # the stock Fedora/RHEL ~/.bashrc sources every file of ~/.bashrc.d
    cat >"$HOME/.bashrc" <<'EOF'
# .bashrc
if [ -f /etc/bashrc ]; then
    . /etc/bashrc
fi
if [ -d ~/.bashrc.d ]; then
    for rc in ~/.bashrc.d/*; do
        if [ -f "$rc" ]; then
            . "$rc"
        fi
    done
fi
unset rc
EOF
    run install_from_repo
    [ "$status" -eq 0 ]
    [[ "$output" == *"Warning: ~/.bashrc also sources every file of ~/.bashrc.d"* ]]
}
