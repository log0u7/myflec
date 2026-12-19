#!/usr/bin/env bats
# Bash completion of myflec: subcommands read from the help text, then
# flags, module names, files and keys archives.

load helpers

setup() {
    sandbox_home
    mkdir -p "$HOME/.bashrc.d"
    cp "$REPO/.bashrc.d/loader" "$REPO/.bashrc.d/_myflec.bash" "$HOME/.bashrc.d/"
    printf '%s\n' "alias alpha='echo alpha'" >"$HOME/.bashrc.d/alpha.bash"
    printf '%s\n' "alias beta='echo beta'" >"$HOME/.bashrc.d/beta.bash"
    # The loader starts starship when installed: keep its hooks out
    starship() { :; }
    # shellcheck disable=SC1090
    . "$HOME/.bashrc.d/loader"
    cd "$HOME" || return 1
}

teardown() {
    rm -rf "$TEST_SANDBOX"
}

# Complete the command line "$@", the last word being the one under the
# cursor; print the candidates sorted, on one line
complete_words() {
    COMP_WORDS=("$@")
    COMP_CWORD=$((${#COMP_WORDS[@]} - 1))
    _myflec_complete
    [ ${#COMPREPLY[@]} -gt 0 ] || return 0
    printf '%s\n' "${COMPREPLY[@]}" | LC_ALL=C sort | tr '\n' ' '
}

@test "myflec and fMyflec complete through _myflec_complete" {
    [[ "$(complete -p myflec)" == *"-F _myflec_complete"* ]]
    [[ "$(complete -p fMyflec)" == *"-F _myflec_complete"* ]]
}

@test "the subcommands come from the help text" {
    local all
    all="$(complete_words myflec "")"
    for cmd in status doctor reload enable disable deploy update uninstall init add rm submodule \
        backup restore sync changes files remote keys-backup keys-restore version help; do
        [[ " $all" == *" $cmd "* ]] || {
            echo "missing: $cmd in: $all"
            return 1
        }
    done
    [[ "$all" != *Modules* && "$all" != *Usage* ]]
    [ "$(complete_words myflec st)" = "status " ]
    [ "$(complete_words myflec re)" = "reload remote restore " ]
}

@test "flags of status, reload, deploy, update and uninstall" {
    [ "$(complete_words myflec status "")" = "--modules " ]
    [ "$(complete_words myflec status --modules "")" = "" ]
    [ "$(complete_words myflec reload --)" = "--full " ]
    [ "$(complete_words myflec update "")" = "--yes -C " ]
    [ "$(complete_words myflec deploy --y)" = "--yes " ]
    [ "$(complete_words myflec uninstall "")" = "--yes -C " ]
}

@test "disable offers the loaded tool modules, enable the disabled ones" {
    [ "$(complete_words myflec disable "")" = "alpha beta " ]
    [ "$(complete_words myflec enable "")" = "" ]
    fMyflec disable alpha >/dev/null
    [ "$(complete_words myflec disable "")" = "beta " ]
    [ "$(complete_words myflec enable "")" = "alpha " ]
    [ "$(complete_words myflec enable al)" = "alpha " ]
}

@test "submodule and remote offer their actions" {
    [ "$(complete_words myflec submodule "")" = "add update " ]
    [ "$(complete_words myflec remote "")" = "add rm " ]
}

@test "keys-restore offers the .age archives, directories and --force" {
    touch ssh-keys-20260101.tar.gz.age notes.txt
    mkdir archives
    local got
    got=" $(complete_words myflec keys-restore "")"
    [[ "$got" == *" ssh-keys-20260101.tar.gz.age "* ]]
    [[ "$got" == *" archives "* ]]
    [[ "$got" == *" .bashrc.d "* ]] # the way to ~/.local/share/... archives
    [[ "$got" == *" --force "* ]]
    [[ "$got" != *notes.txt* ]]
}
