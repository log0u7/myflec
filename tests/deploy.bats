#!/usr/bin/env bats
# myflec deploy: what reaches $HOME, and what happens when rsync fails.

load helpers

setup() {
    sandbox_home
}

teardown() {
    rm -rf "$TEST_SANDBOX"
}

@test "deploy ships only the modules, .bash_aliases and .config" {
    # The tracked files (as staged), through the deploy rules: a recursive
    # rsync with myflec.exclude.lst, as 'myflec deploy' runs it
    git -C "$REPO" checkout-index -a --prefix="$TEST_SANDBOX/src/"
    run rsync -an --out-format='%n' --exclude-from="$REPO/myflec.exclude.lst" \
        "$TEST_SANDBOX/src/" "$TEST_SANDBOX/target/"
    [ "$status" -eq 0 ]
    [ "${#lines[@]}" -gt 0 ]
    local _path
    for _path in "${lines[@]}"; do
        case "$_path" in
        */ | .bash_aliases | .bashrc.d/* | .config/*) ;;
        *)
            echo "repo-only file deployed to \$HOME: $_path"
            return 1
            ;;
        esac
    done
}

@test "deploy keeps the permissions of the directories it writes into" {
    # shellcheck disable=SC1090
    . "$REPO/.bashrc.d/_myflec.bash"
    mkdir -p "$HOME/.config" "$HOME/.bashrc.d"
    chmod 750 "$HOME"
    chmod 700 "$HOME/.config" "$HOME/.bashrc.d"
    run fMyflec deploy -C "$REPO" --yes
    [ "$status" -eq 0 ]
    [ -f "$HOME/.bashrc.d/loader" ]
    [ "$(stat -c %a "$HOME")" = 750 ]
    [ "$(stat -c %a "$HOME/.config")" = 700 ]
    [ "$(stat -c %a "$HOME/.bashrc.d")" = 700 ]
}

@test "deploy stops, and records nothing, when the dry run fails" {
    # shellcheck disable=SC1090
    . "$REPO/.bashrc.d/_myflec.bash"
    rsync() { return 127; } # a host without rsync
    run fMyflec deploy -C "$REPO" --yes
    [ "$status" -ne 0 ]
    [ ! -e "$XDG_STATE_HOME/myflec/deployed" ]
    [ ! -e "$HOME/.bashrc.d" ]
}
