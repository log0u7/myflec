#!/usr/bin/env bats
# myflec backup and secrets: with gitleaks installed, the lines a backup
# adds are scanned before the commit; the lines it removes are not.

load helpers

setup() {
    sandbox_home
    sandbox_git
    git init -q --bare "$TEST_SANDBOX/remote.git"
    FAKEBIN="$TEST_SANDBOX/fakebin"
    mkdir -p "$FAKEBIN"
    # No real gitleaks: the fake below, or none at all
    PATH="$(path_without gitleaks)"
    cd "$HOME" || return 1
    # shellcheck disable=SC1090
    . "$REPO/.bashrc.d/_dotfiles.bash"
    # shellcheck disable=SC1090
    . "$REPO/.bashrc.d/_myflec.bash"
    printf '%s\n' '*' '!.gitignore' '!notes.txt' >"$HOME/.gitignore"
    echo "first line" >"$HOME/notes.txt"
    fMyflec init "$TEST_SANDBOX/remote.git" >/dev/null 2>&1
    fMyflec add .gitignore notes.txt >/dev/null 2>&1
    fMyflec backup "first" >/dev/null 2>&1
}

teardown() {
    rm -rf "$TEST_SANDBOX"
}

# PATH minus the directories that hold a <tool>
path_without() {
    local _dir _out=""
    local IFS=:
    for _dir in $PATH; do
        [ -x "$_dir/$1" ] && continue
        _out="${_out:+$_out:}$_dir"
    done
    printf '%s\n' "$_out"
}

# gitleaks stand-in: only `gitleaks stdin` with the flags the backup
# passes. It keeps what it read in $TEST_SANDBOX/scanned and reports
# FAKE_SECRET as a finding (exit 9, --exit-code); otherwise it exits with
# $1 (0).
fake_gitleaks() {
    cat >"$FAKEBIN/gitleaks" <<SCRIPT
#!/bin/bash
if [ "\$*" != "stdin --no-banner --redact -v --log-level error --exit-code 9" ]; then
    echo "fake gitleaks: unexpected arguments: \$*" >&2
    exit 126
fi
cat >"$TEST_SANDBOX/scanned"
if grep -q FAKE_SECRET "$TEST_SANDBOX/scanned"; then
    echo "Finding:     REDACTED"
    echo "RuleID:      fake-rule"
    exit 9
fi
exit ${1:-0}
SCRIPT
    chmod +x "$FAKEBIN/gitleaks"
    PATH="$FAKEBIN:$PATH"
}

pushed() {
    git --git-dir="$TEST_SANDBOX/remote.git" log -1 --format=%s main
}

@test "a secret among the added lines stops the backup before the commit" {
    fake_gitleaks
    echo "token=FAKE_SECRET" >>"$HOME/notes.txt"
    run fMyflec backup "add a token"
    [ "$status" -eq 1 ]
    [[ "$output" == *"RuleID:      fake-rule"* ]]
    [[ "$output" == *"gitleaks found possible secrets in the changes above: nothing committed."* ]]
    [ "$(_dot_git log -1 --format=%s)" = "first" ]
    [ "$(pushed)" = "first" ]
}

@test "only the added lines are scanned: removing a secret goes through" {
    echo "token=FAKE_SECRET" >>"$HOME/notes.txt"
    fMyflec backup "leaked" >/dev/null 2>&1
    fake_gitleaks
    printf '%s\n' "first line" "second line" >"$HOME/notes.txt"
    run fMyflec backup "drop the token"
    [ "$status" -eq 0 ]
    [ "$(cat "$TEST_SANDBOX/scanned")" = "+second line" ]
    [ "$(pushed)" = "drop the token" ]
}

@test "MYFLEC_NO_SECRET_SCAN=1 skips the scan" {
    fake_gitleaks
    echo "token=FAKE_SECRET" >>"$HOME/notes.txt"
    MYFLEC_NO_SECRET_SCAN=1
    run fMyflec backup "on purpose"
    unset MYFLEC_NO_SECRET_SCAN
    [ "$status" -eq 0 ]
    [ ! -e "$TEST_SANDBOX/scanned" ]
    [ "$(pushed)" = "on purpose" ]
}

@test "without gitleaks, the backup goes on unscanned" {
    echo "token=FAKE_SECRET" >>"$HOME/notes.txt"
    run fMyflec backup "no scanner"
    [ "$status" -eq 0 ]
    [ "$(pushed)" = "no scanner" ]
}

@test "a gitleaks failure warns, and the backup goes on" {
    # exit 1: what an error gives, an unknown command of an old gitleaks
    fake_gitleaks 1
    echo "second line" >>"$HOME/notes.txt"
    run fMyflec backup "scanner broken"
    [ "$status" -eq 0 ]
    [[ "$output" == *"WARN: the secret scan failed (gitleaks exit 1), backing up without it."* ]]
    [ "$(pushed)" = "scanner broken" ]
}
