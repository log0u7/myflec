#!/usr/bin/env bats
# myflec submodule add/update: an embedded repo tracked by the backup.

load helpers

setup() {
    sandbox_home
    sandbox_git
    mkdir -p "$HOME/.ssh"
    ssh-keygen -q -t ed25519 -N '' -C test -f "$HOME/.ssh/github.com_test_ed25519"
    git config --global protocol.file.allow always
    git init --bare -q "$TEST_SANDBOX/bare.git" -b main
    git init -q "$TEST_SANDBOX/embed.git" -b main
    git -C "$TEST_SANDBOX/embed.git" commit -q --allow-empty -m initial
    sandbox_git
    . "$REPO/.bashrc.d/_functions.bash"
    . "$REPO/.bashrc.d/_dotfiles.bash"
    . "$REPO/.bashrc.d/_myflec.bash"
    fMyflec init "$TEST_SANDBOX/bare.git" >/dev/null
}

teardown() {
    rm -rf "$TEST_SANDBOX"
}

@test "submodule add tracks an embedded repo and update inits it" {
    fMyflec submodule add "$TEST_SANDBOX/embed.git" dotfiles-test/embed
    [ -f "$HOME/dotfiles-test/embed/.git" ]
    local recorded
    recorded="$(git -C "$HOME/dotfiles-test/embed" rev-parse HEAD)"
    grep -q "path = dotfiles-test/embed" "$HOME/.gitmodules"
    fMyflec backup "track the submodule" >/dev/null
    # submodule update checks out the recorded gitlink (not the branch head)
    fMyflec submodule update >/dev/null
    [ "$(git -C "$HOME/dotfiles-test/embed" rev-parse HEAD)" = "$recorded" ]
}
