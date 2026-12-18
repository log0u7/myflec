#!/usr/bin/env bats
# myflec uninstall after a real install (install.sh): what it removes, what
# it keeps, what it backs up first, and when it refuses to change anything.

load helpers

setup() {
    sandbox_home
    sandbox_git
    unset MYFLEC_REPO
    # the stock Debian/Ubuntu ~/.bashrc, in short
    cat >"$HOME/.bashrc" <<'EOF'
case $- in
    *i*) ;;
      *) return;;
esac
HISTCONTROL=ignoreboth
EOF
    cp "$HOME/.bashrc" "$BATS_TEST_TMPDIR/stock"
    # install.sh, detached from the terminal (setsid, stdin /dev/null)
    setsid -w bash "$REPO/install.sh" -C "$REPO" --yes </dev/null >"$BATS_TEST_TMPDIR/install.log" 2>&1
    cp "$HOME/.bashrc" "$BATS_TEST_TMPDIR/hooked"
}

teardown() {
    rm -rf "$TEST_SANDBOX"
}

# myflec uninstall (the code under test) with -C <the repo under test> and
# the arguments $@, detached from the terminal: without --yes, the
# confirmation reads no answer and aborts. MYFLEC_URL leads nowhere: no
# test reaches the network.
uninstall() {
    # shellcheck disable=SC2016 # expanded by the child shell
    MYFLEC_URL=/nonexistent/myflec.git setsid -w bash -c '. "$1/.bashrc.d/_dotfiles.bash" &&
        . "$1/.bashrc.d/_myflec.bash" && fMyflec uninstall "${@:2}"' _ "$REPO" "$@" </dev/null
}

# What a user has around the install: a module of their own, a shipped
# module they changed, a new version update left, the cache and the state
# MyFlec writes, a file that deploy replaced, a backup repo, settings
lived_in() {
    echo "# my module" >"$HOME/.bashrc.d/zz-mine.bash"
    echo "# my change" >>"$HOME/.bashrc.d/ssh.bash"
    echo "# go, as update shipped it" >"$HOME/.bashrc.d/go.bash.myflec-new"
    mkdir -p "$XDG_CACHE_HOME/myflec/completions" "$XDG_CACHE_HOME/other"
    git init -q --bare "$XDG_CACHE_HOME/myflec/repo"
    echo "# /usr/bin/gh" >"$XDG_CACHE_HOME/myflec/completions/gh.bash"
    echo keep >"$XDG_CACHE_HOME/other/file"
    echo "$(cat "$XDG_STATE_HOME/myflec/deployed") x 0" >"$XDG_STATE_HOME/myflec/update-check"
    mkdir -p "$XDG_STATE_HOME/myflec-backup/2026-01-01-000000" "$XDG_STATE_HOME/other"
    echo "# my aliases" >"$XDG_STATE_HOME/myflec-backup/2026-01-01-000000/.bash_aliases"
    echo keep >"$XDG_STATE_HOME/other/file"
    mkdir -p "$HOME/.ssh" "$XDG_CONFIG_HOME/myflec"
    echo key >"$HOME/.ssh/id_ed25519"
    echo docker >"$XDG_CONFIG_HOME/myflec/disabled"
    git init -q --bare "$HOME/.dotfiles"
    git --git-dir="$HOME/.dotfiles" --work-tree="$HOME" add -f .bashrc .bashrc.d/ssh.bash
    git --git-dir="$HOME/.dotfiles" --work-tree="$HOME" commit -qm backup
}

# Every path under $HOME, with size and time for all but directories
# (their times move whenever an entry comes or goes)
snapshot() {
    find "$HOME" -mindepth 1 \( -type d -printf '%P/\n' \) -o -printf '%P %s %T@\n' | LC_ALL=C sort
}

# The one backup directory uninstall made
backup_dir() {
    local _dirs=("$XDG_STATE_HOME"/myflec-backup/*-uninstall)
    [ "${#_dirs[@]}" -eq 1 ] && [ -d "${_dirs[0]}" ] || return 1
    [[ "${_dirs[0]}" =~ /myflec-backup/[0-9]{4}-[0-9]{2}-[0-9]{2}-[0-9]{6}-uninstall$ ]] || return 1
    printf '%s\n' "${_dirs[0]}"
}

@test "uninstall: the hook is install.sh's block, the profile file line for line" {
    # shellcheck disable=SC1090
    . "$REPO/.bashrc.d/_myflec.bash"
    cmp <(_myflec_hook) "$REPO/profile"
}

@test "uninstall: without a terminal or --yes, it shows the plan and changes nothing" {
    lived_in
    local _before
    _before="$(snapshot)"
    run uninstall -C "$REPO"
    [ "$status" -eq 1 ]
    [[ "$output" == *"~/.bashrc: remove the loader hook (lines 6-10)"* ]]
    [[ "$output" == *"Remove, as MyFlec shipped them ("* ]]
    # each file in its section: changed by the user, left by update, theirs
    [[ "$output" == *$'files you changed (your version goes to the backup) (1)\n    ssh.bash\n'* ]]
    [[ "$output" == *$'new versions left by update (1)\n    go.bash.myflec-new\n'* ]]
    [[ "$output" == *$'MyFlec never shipped them (~/.bashrc.d stays) (1)\n    zz-mine.bash\n'* ]]
    [[ "$output" == *"~/.cache/myflec: remove repo completions"* ]]
    [[ "$output" == *"~/.local/state/myflec: remove deployed update-check"* ]]
    [[ "$output" == *"myflec uninstall: aborted, nothing changed."* ]]
    [ "$(snapshot)" = "$_before" ]
}

@test "uninstall --yes: the hook, the shipped files, the cache and the state are gone" {
    lived_in
    # lines another installer added after the hook stay
    echo 'export AFTER=1' >>"$HOME/.bashrc"
    run uninstall -C "$REPO" --yes
    [ "$status" -eq 0 ]
    cmp "$HOME/.bashrc" <(cat "$BATS_TEST_TMPDIR/stock" && echo 'export AFTER=1')
    # the user's own module alone stays
    [ "$(ls -A "$HOME/.bashrc.d")" = "zz-mine.bash" ]
    [ "$(cat "$HOME/.bashrc.d/zz-mine.bash")" = "# my module" ]
    [ ! -e "$XDG_CACHE_HOME/myflec" ]
    [ ! -e "$XDG_STATE_HOME/myflec" ]
    [[ "$output" == *"Kept in ~/.bashrc.d, loaded by nothing now: zz-mine.bash"* ]]
    # where the versions deploy replaced are, what to do next
    [[ "$output" == *"~/.local/state/myflec-backup/2026-01-01-000000/.bash_aliases"* ]]
    [[ "$output" == *"open a new shell (exec bash)"* ]]
    [[ "$output" == *"install.sh | bash"* ]]
}

@test "uninstall: the backup holds everything removed, as it was, and ~/.bashrc" {
    lived_in
    cp -a "$HOME/.bashrc.d" "$BATS_TEST_TMPDIR/live"
    rm "$BATS_TEST_TMPDIR/live/zz-mine.bash"
    cp -a "$XDG_CACHE_HOME/myflec" "$BATS_TEST_TMPDIR/cache"
    cp -a "$XDG_STATE_HOME/myflec" "$BATS_TEST_TMPDIR/state"
    run uninstall -C "$REPO" --yes
    [ "$status" -eq 0 ]
    local _b
    _b="$(backup_dir)"
    cmp "$_b/.bashrc" "$BATS_TEST_TMPDIR/hooked"
    diff -r "$BATS_TEST_TMPDIR/live" "$_b/.bashrc.d"
    diff -r "$BATS_TEST_TMPDIR/cache" "$_b/.cache/myflec"
    diff -r "$BATS_TEST_TMPDIR/state" "$_b/.local/state/myflec"
    # the user's change to a shipped module, kept there
    [ "$(tail -n 1 "$_b/.bashrc.d/ssh.bash")" = "# my change" ]
}

@test "uninstall removes only what it lists; ~/.dotfiles and the rest stay" {
    lived_in
    local _before _after _gone _new
    _before="$(snapshot)"
    run uninstall -C "$REPO" --yes
    [ "$status" -eq 0 ]
    _after="$(snapshot)"
    _gone="$(LC_ALL=C comm -23 <(echo "$_before") <(echo "$_after"))"
    _new="$(LC_ALL=C comm -13 <(echo "$_before") <(echo "$_after"))"
    # gone: ~/.bashrc as it was, MyFlec's files, its cache and state dirs
    [ -n "$_gone" ]
    [ -z "$(grep -vE '^(\.bashrc |\.bashrc\.d/[^/]+ |\.cache/myflec/|\.local/state/myflec/)' <<<"$_gone")" ]
    [ -z "$(grep -E '^\.bashrc\.d/zz-mine\.bash ' <<<"$_gone")" ]
    # new: ~/.bashrc without the hook, and the backup
    [ -z "$(grep -vE '^(\.bashrc |\.local/state/myflec-backup/)' <<<"$_new")" ]
    # never touched, to the byte and the second
    [ "$(grep -E '^(\.dotfiles|\.ssh|\.config|\.bash_aliases|\.gitconfig)' <<<"$_before")" = \
        "$(grep -E '^(\.dotfiles|\.ssh|\.config|\.bash_aliases|\.gitconfig)' <<<"$_after")" ]
    [ "$(cat "$XDG_CACHE_HOME/other/file")" = keep ]
    [ "$(cat "$XDG_STATE_HOME/other/file")" = keep ]
    [ -f "$XDG_STATE_HOME/myflec-backup/2026-01-01-000000/.bash_aliases" ]
    # the backup repo still has its commit; the work tree shows the change
    git --git-dir="$HOME/.dotfiles" rev-parse -q --verify HEAD >/dev/null
}

@test "uninstall refuses a ~/.bashrc that sources the loader its own way" {
    lived_in
    local _before
    # the hook edited by hand: no guess, nothing changes
    sed -i 's|^    \. ~/\.bashrc\.d/loader$|    source ~/.bashrc.d/loader|' "$HOME/.bashrc"
    _before="$(snapshot)"
    run uninstall -C "$REPO" --yes
    [ "$status" -eq 1 ]
    [[ "$output" == *"not only through"* ]]
    [[ "$output" == *"  8:if [ -r ~/.bashrc.d/loader ]; then"* ]]
    [[ "$output" == *"  9:    source ~/.bashrc.d/loader"* ]]
    [ "$(snapshot)" = "$_before" ]
    # the block, and a line of the user's as well
    cp "$BATS_TEST_TMPDIR/hooked" "$HOME/.bashrc"
    echo '[ -f ~/.bashrc.d/loader ] && . ~/.bashrc.d/loader' >>"$HOME/.bashrc"
    _before="$(snapshot)"
    run uninstall -C "$REPO" --yes
    [ "$status" -eq 1 ]
    [ "$(snapshot)" = "$_before" ]
    # the block twice
    cat "$BATS_TEST_TMPDIR/hooked" "$REPO/profile" >"$HOME/.bashrc"
    _before="$(snapshot)"
    run uninstall -C "$REPO" --yes
    [ "$status" -eq 1 ]
    [ "$(snapshot)" = "$_before" ]
}

@test "uninstall leaves a ~/.bashrc without any hook as it is" {
    cp "$BATS_TEST_TMPDIR/stock" "$HOME/.bashrc"
    # a commented-out hook sources nothing
    echo '# . ~/.bashrc.d/loader' >>"$HOME/.bashrc"
    cp "$HOME/.bashrc" "$BATS_TEST_TMPDIR/unhooked"
    run uninstall -C "$REPO" --yes
    [ "$status" -eq 0 ]
    [[ "$output" == *"~/.bashrc: no loader hook, left as it is"* ]]
    cmp "$HOME/.bashrc" "$BATS_TEST_TMPDIR/unhooked"
    [ ! -e "$HOME/.bashrc.d" ]
    cmp "$(backup_dir)/.bashrc" "$BATS_TEST_TMPDIR/unhooked"
}

@test "uninstall stops before any change when the backup cannot be made" {
    # a file where the backup directory should go
    echo file >"$XDG_STATE_HOME/myflec-backup"
    local _before
    _before="$(snapshot)"
    run uninstall -C "$REPO" --yes
    [ "$status" -eq 1 ]
    [[ "$output" == *"nothing changed"* ]]
    [ "$(snapshot)" = "$_before" ]
}

@test "uninstall stops before any change when a copy fails" {
    [ "$(id -u)" -ne 0 ] || skip "root reads an unreadable file"
    lived_in
    chmod 000 "$HOME/.bashrc.d/ssh.bash"
    run uninstall -C "$REPO" --yes
    chmod 644 "$HOME/.bashrc.d/ssh.bash"
    [ "$status" -eq 1 ]
    [[ "$output" == *"backup incomplete, nothing changed"* ]]
    cmp "$HOME/.bashrc" "$BATS_TEST_TMPDIR/hooked"
    [ -f "$HOME/.bashrc.d/loader" ]
    [ -d "$XDG_CACHE_HOME/myflec/repo" ]
    [ -f "$XDG_STATE_HOME/myflec/deployed" ]
}

@test "uninstall reads the online copy as it is, offline, and fails without one" {
    echo "# my module" >"$HOME/.bashrc.d/zz-mine.bash"
    # the online copy (a bare repo, as deploy fetches it) at the installed commit
    git init -q --bare "$XDG_CACHE_HOME/myflec/repo"
    # a CI checkout is shallow (fetch-depth 1): let the copy take it
    git -C "$XDG_CACHE_HOME/myflec/repo" config receive.shallowUpdate true
    git -C "$REPO" push -q "$XDG_CACHE_HOME/myflec/repo" HEAD:refs/heads/main
    local _before
    run uninstall --yes
    [ "$status" -eq 0 ]
    [[ "$output" != *Fetching* ]]
    [ "$(ls -A "$HOME/.bashrc.d")" = "zz-mine.bash" ]
    [ ! -e "$XDG_CACHE_HOME/myflec" ]
    # installed again, no online copy, no network: nothing to tell files apart
    setsid -w bash "$REPO/install.sh" -C "$REPO" --yes </dev/null >/dev/null 2>&1
    _before="$(snapshot)"
    run uninstall --yes
    [ "$status" -eq 1 ]
    [[ "$output" == *"no MyFlec history to tell its files from yours"* ]]
    [ "$(snapshot)" = "$_before" ]
}

@test "uninstall refuses a ~/.bashrc.d that belongs to a MyFlec clone" {
    local _clone="$TEST_SANDBOX/clone"
    git init -q "$_clone"
    mkdir "$_clone/.bashrc.d"
    echo '.git' >"$_clone/myflec.exclude.lst"
    echo '# x' >"$_clone/.bashrc.d/x.bash"
    git -C "$_clone" add -A
    git -C "$_clone" commit -qm clone
    mv "$HOME/.bashrc.d" "$TEST_SANDBOX/installed"
    ln -s "$_clone/.bashrc.d" "$HOME/.bashrc.d"
    run uninstall -C "$_clone" --yes
    [ "$status" -eq 1 ]
    [[ "$output" == *"is in the MyFlec clone"* ]]
    [ -f "$_clone/.bashrc.d/x.bash" ]
    cmp "$HOME/.bashrc" "$BATS_TEST_TMPDIR/hooked"
}

@test "uninstall with nothing installed does nothing" {
    export HOME="$TEST_SANDBOX/fresh" XDG_CONFIG_HOME="$TEST_SANDBOX/fresh/.config"
    export XDG_STATE_HOME="$TEST_SANDBOX/fresh/.local/state" XDG_CACHE_HOME="$TEST_SANDBOX/fresh/.cache"
    mkdir -p "$HOME"
    cp "$BATS_TEST_TMPDIR/stock" "$HOME/.bashrc"
    run uninstall --yes
    [ "$status" -eq 0 ]
    [ "$output" = "myflec uninstall: MyFlec is not installed here, nothing to do." ]
    cmp "$HOME/.bashrc" "$BATS_TEST_TMPDIR/stock"
    [ ! -e "$XDG_STATE_HOME" ]
}
