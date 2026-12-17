#!/usr/bin/env bats
# myflec update: how it tells a version the repo shipped from a local change.

load helpers

setup() {
    sandbox_home
    sandbox_git
    # shellcheck disable=SC1090
    . "$REPO/.bashrc.d/_myflec.bash"
}

teardown() {
    rm -rf "$TEST_SANDBOX"
}

# A repo at $1 whose .bashrc.d/x.bash went through $2 versions, "1" to "$2"
# (one commit each, fast-import keeps it quick)
make_long_history() {
    local i
    git init -q "$1" -b main
    for ((i = 1; i <= $2; i++)); do
        printf 'commit refs/heads/main\ncommitter T <t@example.invalid> %d +0000\ndata 1\nc\n' "$((1700000000 + i))"
        printf 'M 100644 inline .bashrc.d/x.bash\ndata %d\n%s\n' "$((${#i} + 1))" "$i"
    done | git -C "$1" fast-import --quiet
}

# The check runs in the user's shell, where pipefail may be set
shipped_with_pipefail() {
    set -o pipefail
    _myflec_shipped "$@"
}

@test "update: a shipped version is found under pipefail, in a long history" {
    # 2000 versions: the path history outgrows a pipe buffer (64 KB), so a
    # grep -q fed by git through a pipe stopped at the newest version, git
    # died of SIGPIPE, and pipefail read that as "never shipped"
    local _repo="$TEST_SANDBOX/repo"
    make_long_history "$_repo" 2000
    run shipped_with_pipefail .bashrc.d/x.bash "$(git -C "$_repo" hash-object --stdin <<<2000)"
    [ "$status" -eq 0 ]
    run shipped_with_pipefail .bashrc.d/x.bash "$(git -C "$_repo" hash-object --stdin <<<1)"
    [ "$status" -eq 0 ]
    run shipped_with_pipefail .bashrc.d/x.bash "$(git -C "$_repo" hash-object --stdin <<<"never shipped")"
    [ "$status" -eq 1 ]
}
