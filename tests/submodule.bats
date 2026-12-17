#!/usr/bin/env bats
# myflec submodule add/update: an embedded repo tracked by the backup.

load helpers

setup() {
    sandbox_home
    sandbox_git
    # a submodule from a local path goes through the file protocol, which
    # git refuses to submodules by default
    git config --global protocol.file.allow always
    git init --bare -q "$TEST_SANDBOX/bare.git" -b main
    git init -q "$TEST_SANDBOX/embed" -b main
    git -C "$TEST_SANDBOX/embed" commit -q --allow-empty -m initial
    # shellcheck disable=SC1090
    . "$REPO/.bashrc.d/_functions.bash"
    # shellcheck disable=SC1090
    . "$REPO/.bashrc.d/_dotfiles.bash"
    # shellcheck disable=SC1090
    . "$REPO/.bashrc.d/_myflec.bash"
    fMyflec init "$TEST_SANDBOX/bare.git" >/dev/null
}

teardown() {
    rm -rf "$TEST_SANDBOX"
}

@test "submodule add tracks an embedded repo" {
    fMyflec submodule add "$TEST_SANDBOX/embed" dotfiles-test/embed
    [ -f "$HOME/dotfiles-test/embed/.git" ]
    grep -q "path = dotfiles-test/embed" "$HOME/.gitmodules"
}

@test "submodule update brings an embedded repo back to the recorded commit" {
    local sub="$HOME/dotfiles-test/embed" recorded
    fMyflec submodule add "$TEST_SANDBOX/embed" dotfiles-test/embed
    fMyflec backup "track the submodule" >/dev/null
    recorded="$(git -C "$sub" rev-parse HEAD)"
    # move the embedded repo off the commit the backup recorded
    git -C "$TEST_SANDBOX/embed" commit -q --allow-empty -m second
    git -C "$sub" pull -q
    [ "$(git -C "$sub" rev-parse HEAD)" != "$recorded" ]
    fMyflec submodule update >/dev/null
    [ "$(git -C "$sub" rev-parse HEAD)" = "$recorded" ]
}
