#!/usr/bin/env bats
# myflec update: how it tells a version the repo shipped from a local change,
# and a whole update from a local clone (-C), refusal included.

load helpers

setup() {
    sandbox_home
    sandbox_git
    # shellcheck disable=SC1090
    . "$REPO/.bashrc.d/_dotfiles.bash"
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

@test "update: a version that a merge commit made is a shipped version" {
    # two branches change other lines of a module, a merge combines them:
    # git log --raw shows no diff for a merge, -m does
    local _repo="$TEST_SANDBOX/repo"
    git init -q -b main "$_repo"
    mkdir "$_repo/.bashrc.d"
    printf '%s\n' one two three four five >"$_repo/.bashrc.d/x.bash"
    git -C "$_repo" add -A
    git -C "$_repo" commit -qm base
    git -C "$_repo" checkout -qb side
    sed -i 's/^one$/ONE/' "$_repo/.bashrc.d/x.bash"
    git -C "$_repo" commit -qam side
    git -C "$_repo" checkout -q main
    sed -i 's/^five$/FIVE/' "$_repo/.bashrc.d/x.bash"
    git -C "$_repo" commit -qam main
    git -C "$_repo" merge -q --no-edit side
    [ "$(tr '\n' ' ' <"$_repo/.bashrc.d/x.bash")" = "ONE two three four FIVE " ]
    run _myflec_shipped .bashrc.d/x.bash "$(git -C "$_repo" hash-object .bashrc.d/x.bash)"
    [ "$status" -eq 0 ]
}

# A minimal MyFlec repo (myflec.exclude.lst and .bashrc.d/) on a sandbox
# upstream: the maintainer commits in $DEV and pushes to the bare $UPSTREAM,
# which the user's $CLONE pulls from. v1 ($V1) ships the modules a to d.
make_upstream() {
    DEV="$TEST_SANDBOX/dev" UPSTREAM="$TEST_SANDBOX/upstream.git" CLONE="$TEST_SANDBOX/clone"
    git init -q "$DEV"
    mkdir "$DEV/.bashrc.d"
    printf '%s\n' .git myflec.exclude.lst >"$DEV/myflec.exclude.lst"
    local _m
    for _m in a b c d; do
        echo "# $_m v1" >"$DEV/.bashrc.d/$_m.bash"
    done
    git -C "$DEV" add -A
    git -C "$DEV" commit -qm v1
    V1="$(git -C "$DEV" rev-parse HEAD)"
    git clone -q --bare "$DEV" "$UPSTREAM"
    git clone -q "$UPSTREAM" "$CLONE"
}

# v1 installed as a deploy leaves it: the modules of the clone's HEAD in
# ~/.bashrc.d, their commit recorded as the base of the next update
install_v1() {
    git -C "$CLONE" archive HEAD .bashrc.d | tar -x -C "$HOME"
    mkdir -p "$XDG_STATE_HOME/myflec"
    git -C "$CLONE" rev-parse HEAD >"$XDG_STATE_HOME/myflec/deployed"
}

# Upstream v2 ($V2): a and b changed, c and d removed, e added
push_v2() {
    echo "# a v2" >"$DEV/.bashrc.d/a.bash"
    echo "# b v2" >"$DEV/.bashrc.d/b.bash"
    echo "# e v2" >"$DEV/.bashrc.d/e.bash"
    git -C "$DEV" rm -q .bashrc.d/c.bash .bashrc.d/d.bash
    git -C "$DEV" add -A
    git -C "$DEV" commit -qm v2
    V2="$(git -C "$DEV" rev-parse HEAD)"
    git -C "$DEV" push -q "$UPSTREAM" main
}

# myflec update -C <clone> --yes in a shell that loads the modules as the
# user's does, detached from the terminal (setsid, stdin /dev/null): a
# confirmation that --yes failed to skip fails the test instead of waiting
# for an answer on /dev/tty
update_from_clone() {
    # shellcheck disable=SC2016 # expanded by the child shell
    setsid -w bash -c '. "$1/.bashrc.d/_dotfiles.bash" && . "$1/.bashrc.d/_myflec.bash" &&
        fMyflec update -C "$2" --yes' _ "$REPO" "$CLONE" </dev/null
}

@test "update: shipped modules follow upstream, the user's are kept" {
    make_upstream
    install_v1
    # the user edits b and d, and adds a module of their own
    echo "# my change" >>"$HOME/.bashrc.d/b.bash"
    echo "# my change" >>"$HOME/.bashrc.d/d.bash"
    echo "# my module" >"$HOME/.bashrc.d/f.bash"
    push_v2
    run update_from_clone
    [ "$status" -eq 0 ]
    [ "$(git -C "$CLONE" rev-parse HEAD)" = "$V2" ]
    # c, as shipped and removed upstream: removed; nothing else appears
    run env LC_ALL=C ls -A "$HOME/.bashrc.d"
    [ "${lines[*]}" = "a.bash b.bash b.bash.myflec-new d.bash e.bash f.bash" ]
    # a, as shipped: updated
    [ "$(cat "$HOME/.bashrc.d/a.bash")" = "# a v2" ]
    # b, changed by the user: kept, v2 written next to it
    [ "$(cat "$HOME/.bashrc.d/b.bash")" = $'# b v1\n# my change' ]
    [ "$(cat "$HOME/.bashrc.d/b.bash.myflec-new")" = "# b v2" ]
    # d, changed by the user and removed upstream: kept
    [ "$(cat "$HOME/.bashrc.d/d.bash")" = $'# d v1\n# my change' ]
    # e, new upstream: added; f, the user's own: untouched
    [ "$(cat "$HOME/.bashrc.d/e.bash")" = "# e v2" ]
    [ "$(cat "$HOME/.bashrc.d/f.bash")" = "# my module" ]
    # the replaced and removed files (a, c) backed up as they were
    local _backups=("$XDG_STATE_HOME"/myflec-backup/*/.bashrc.d)
    [ "${#_backups[@]}" -eq 1 ]
    [[ "${_backups[0]}" =~ /myflec-backup/[0-9]{4}-[0-9]{2}-[0-9]{2}-[0-9]{6}/\.bashrc\.d$ ]]
    run env LC_ALL=C ls -A "${_backups[0]}"
    [ "${lines[*]}" = "a.bash c.bash" ]
    [ "$(cat "${_backups[0]}/a.bash")" = "# a v1" ]
    [ "$(cat "${_backups[0]}/c.bash")" = "# c v1" ]
    # v2, the base of the next update
    [ "$(cat "$XDG_STATE_HOME/myflec/deployed")" = "$V2" ]
}

@test "update: online, the new version is checked now; from a clone, the next shell checks" {
    make_upstream
    install_v1
    # the last check ran on the version before (v1), 9 changes behind
    echo "$V1 $V1 9" >"$XDG_STATE_HOME/myflec/update-check"
    push_v2
    # shellcheck disable=SC2016 # expanded by the child shell
    run setsid -w bash -c '. "$1/.bashrc.d/_dotfiles.bash" && . "$1/.bashrc.d/_myflec.bash" &&
        MYFLEC_URL="$2" fMyflec update --yes' _ "$REPO" "$UPSTREAM" </dev/null
    [ "$status" -eq 0 ]
    [ "$(cat "$XDG_STATE_HOME/myflec/deployed")" = "$V2" ]
    [ "$(cat "$XDG_STATE_HOME/myflec/update-check")" = "$V2 $V2 0" ]
    # from a local clone, HEAD may lag behind upstream: no claim is kept
    echo "# a v3" >"$DEV/.bashrc.d/a.bash"
    git -C "$DEV" commit -qam v3
    git -C "$DEV" push -q "$UPSTREAM" main
    run update_from_clone
    [ "$status" -eq 0 ]
    [ ! -e "$XDG_STATE_HOME/myflec/update-check" ]
}

# v1 live and saved in the user's backup repo (myflec init, add, backup),
# upstream at v2, then a change to b.bash that the backup lacks. The live
# modules are copied to $TEST_SANDBOX/before.
unsaved_change() {
    make_upstream
    install_v1
    git init -q --bare "$TEST_SANDBOX/backup.git"
    (cd "$HOME" && fMyflec init "$TEST_SANDBOX/backup.git" &&
        fMyflec add .bashrc.d && fMyflec backup v1) >/dev/null 2>&1
    push_v2
    echo "# my change" >>"$HOME/.bashrc.d/b.bash"
    cp -a "$HOME/.bashrc.d" "$TEST_SANDBOX/before"
}

# Refused, and nothing moved: the clone not pulled, ~/.bashrc.d as it was,
# no backup dir, v1 still recorded
assert_refused() {
    [ "$status" -eq 1 ]
    [[ "$output" == *"unsaved changes in your backup of ~/.bashrc.d: b.bash"* ]]
    [ "$(git -C "$CLONE" rev-parse HEAD)" = "$V1" ]
    diff -r "$TEST_SANDBOX/before" "$HOME/.bashrc.d"
    [ ! -e "$XDG_STATE_HOME/myflec-backup" ]
    [ "$(cat "$XDG_STATE_HOME/myflec/deployed")" = "$V1" ]
}

@test "update: refuses, and moves nothing, while the backup lacks a change" {
    unsaved_change
    cd "$HOME" || return 1
    run update_from_clone
    assert_refused
    # once saved with myflec backup, the same update goes through
    fMyflec backup "my change" >/dev/null 2>&1
    run update_from_clone
    [ "$status" -eq 0 ]
    [ "$(cat "$HOME/.bashrc.d/b.bash.myflec-new")" = "# b v2" ]
    [[ "$output" == *"save this update with myflec backup"* ]]
}

@test "update: refuses from a subdirectory of ~ too" {
    unsaved_change
    mkdir "$HOME/projects"
    cd "$HOME/projects" || return 1
    run update_from_clone
    assert_refused
}

@test "update: refuses while the change is only staged (myflec add)" {
    unsaved_change
    cd "$HOME" || return 1
    fMyflec add .bashrc.d/b.bash
    run update_from_clone
    assert_refused
}
