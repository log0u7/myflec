#!/usr/bin/env bats
# blesh.bash: ble.sh loads right after the core modules, before the tool
# modules that hook into it, and attaches at the first prompt, once the
# loader is done; myflec disable blesh turns all of it off.
#
# The shells run on a terminal: script(1) gives them a pty, as ble.sh
# needs. The ble.sh stand-in records how it was sourced and when it
# attaches; the atuin, starship and fzf stand-ins record their init.

load helpers

setup() {
    command -v script >/dev/null || skip "script (util-linux) is needed for a pty"
    sandbox_home
    cp -r "$REPO/.bashrc.d" "$HOME/.bashrc.d"
    mkdir -p "$TEST_SANDBOX/bin" "$TEST_SANDBOX/sys" "$HOME/.local/share/blesh"
    # the host commands the loader runs, nothing else: a ble.sh, atuin or
    # fzf installed on the host stays out of sight
    local c
    for c in cat grep mkdir mktemp mv tail; do
        ln -s "$(type -P "$c")" "$TEST_SANDBOX/sys/$c"
    done
    LOG="$HOME/ble.log"
    fake_blesh "$HOME/.local/share/blesh/ble.sh"
    fake_tool atuin 'init bash' 'echo "atuin init ble=${BLE_VERSION:-unset}" >>"$HOME/ble.log"'
    fake_tool starship 'init bash' 'echo "starship init" >>"$HOME/ble.log"'
}

teardown() {
    rm -rf "$TEST_SANDBOX"
}

# ble.sh stand-in at $1. Like ble.sh, it takes --attach=attach|prompt|none
# (--noattach), --rcfile=FILE and --norc, refuses anything else, and with
# --attach=prompt (its default) attaches from PROMPT_COMMAND: a new element
# of the array with bash >= 5.1, a prefix of the string before.
fake_blesh() {
    mkdir -p "${1%/*}"
    cat >"$1" <<'BLESH'
_fake_ble_attach=prompt
for _fake_ble_arg in "$@"; do
    case "$_fake_ble_arg" in
    --attach=attach | --attach=prompt | --attach=none) _fake_ble_attach=${_fake_ble_arg#--attach=} ;;
    --noattach) _fake_ble_attach=none ;;
    --rcfile=* | --norc) ;;
    *)
        echo "ble.sh: unrecognized argument '$_fake_ble_arg'" >&2
        return 1
        ;;
    esac
done
echo "source ${BASH_SOURCE[0]#"$HOME"/} $*" >>"$HOME/ble.log"
BLE_VERSION=0.4.0-stand-in
_ble_version=400
ble-attach() { echo "attach" >>"$HOME/ble.log"; BLE_ATTACHED=1; }
ble-import() {
    case "$1" in -d | -f | -q | -C) ;; -*) echo "ble-import: unknown option $1" >&2; return 2 ;; esac
    echo "ble-import $*" >>"$HOME/ble.log"
}
_fake_ble_prompt_attach() { [ -n "${BLE_ATTACHED:-}" ] || ble-attach; }
case "$_fake_ble_attach" in
attach) ble-attach ;;
prompt)
    if ((BASH_VERSINFO[0] * 100 + BASH_VERSINFO[1] >= 501)); then
        PROMPT_COMMAND+=(_fake_ble_prompt_attach)
    else
        PROMPT_COMMAND="_fake_ble_prompt_attach${PROMPT_COMMAND:+;$PROMPT_COMMAND}"
    fi
    ;;
esac
BLESH
}

# fake_tool <name> <args> <init code>: a tool that answers "<args>" (its
# init command) with the code, and refuses any other call
fake_tool() {
    cat >"$TEST_SANDBOX/bin/$1" <<SCRIPT
#!/bin/sh
case "\$*" in
"$2" | "$2 --disable-up-arrow") ;;
*) echo "$1 stand-in: unsupported: \$*" >&2; exit 2 ;;
esac
cat <<'INIT'
$3
INIT
SCRIPT
    chmod +x "$TEST_SANDBOX/bin/$1"
}

# An interactive bash on a pty that runs the command lines $1 (the loader
# first, as ~/.bashrc does), then exits. $2: extra variables (NAME=value).
_pty_shell() {
    # shellcheck disable=SC2086 # $2: words on purpose
    printf '%s\n' '. "$HOME/.bashrc.d/loader"' "$1" exit |
        script -qec "env -i HOME=$HOME PATH=$TEST_SANDBOX/bin:$TEST_SANDBOX/sys TERM=xterm \
            MYFLEC_LANG= MYFLEC_NO_UPDATE_CHECK=1 ${2:-} $BASH --norc --noprofile -i" /dev/null
}

@test "blesh: loaded before atuin, attached at the first prompt after the loader" {
    _pty_shell 'echo "prompt" >>"$HOME/ble.log"' >/dev/null
    [ "$(cat "$LOG")" = "$(printf '%s\n' \
        'source .local/share/blesh/ble.sh --attach=prompt' \
        'atuin init ble=0.4.0-stand-in' \
        'starship init' \
        'attach' \
        'prompt')" ]
}

@test "blesh: fzf takes ble.sh's own integration, not its scripts" {
    fake_tool fzf --bash 'echo "fzf --bash" >>"$HOME/ble.log"'
    _pty_shell '' >/dev/null
    grep -qx 'ble-import -d integration/fzf-completion' "$LOG"
    grep -qx 'ble-import -d integration/fzf-key-bindings' "$LOG"
    ! grep -q 'fzf --bash' "$LOG"
}

@test "blesh: myflec disable blesh turns it all off, enable brings it back" {
    fake_tool fzf --bash 'echo "fzf --bash" >>"$HOME/ble.log"'
    _pty_shell 'fMyflec disable blesh >/dev/null' >/dev/null
    : >"$LOG"
    _pty_shell 'declare -p PROMPT_COMMAND >"$HOME/pc.txt"' >/dev/null
    [ "$(cat "$LOG")" = "$(printf '%s\n' 'atuin init ble=unset' 'fzf --bash' 'starship init')" ]
    [[ "$(cat "$HOME/pc.txt")" != *_fake_ble_* ]]
    _pty_shell 'fMyflec enable blesh >/dev/null' >/dev/null
    : >"$LOG"
    _pty_shell '' >/dev/null
    grep -qx 'source .local/share/blesh/ble.sh --attach=prompt' "$LOG"
    grep -qx 'attach' "$LOG"
}

@test "blesh: myflec reload and reload --full neither load nor attach it again" {
    # on the terminal, as typed: a redirected reload would skip ble.sh anyway
    _pty_shell 'fMyflec reload
fMyflec reload --full
echo "after reloads" >>"$HOME/ble.log"' >/dev/null
    [ "$(grep -c '^source ' "$LOG")" -eq 1 ]
    [ "$(grep -cx attach "$LOG")" -eq 1 ]
    grep -qx 'after reloads' "$LOG"
}

@test "blesh: no terminal, bash -c or a dumb terminal: readline stays" {
    # stdin and stdout not on a terminal
    printf '%s\n' '. "$HOME/.bashrc.d/loader"' exit |
        env -i HOME="$HOME" PATH="$TEST_SANDBOX/bin:$TEST_SANDBOX/sys" TERM=xterm MYFLEC_LANG= \
            MYFLEC_NO_UPDATE_CHECK=1 "$BASH" --norc --noprofile -i >/dev/null 2>&1
    # bash -i -c, on a terminal
    script -qec "env -i HOME=$HOME PATH=$TEST_SANDBOX/bin:$TEST_SANDBOX/sys TERM=xterm \
        MYFLEC_LANG= MYFLEC_NO_UPDATE_CHECK=1 $BASH --norc --noprofile -i -c '. ~/.bashrc.d/loader'" \
        /dev/null >/dev/null
    _pty_shell '' TERM=dumb >/dev/null
    ! grep -q '^source ' "$LOG"
    [ "$(grep -c '^atuin init ble=unset$' "$LOG")" -eq 3 ]
}

@test "blesh: a ble.sh you load yourself is left alone" {
    printf '%s\n' 'BLE_VERSION=0.4.0-yours' '. "$HOME/.bashrc.d/loader"' exit |
        script -qec "env -i HOME=$HOME PATH=$TEST_SANDBOX/bin:$TEST_SANDBOX/sys TERM=xterm \
            MYFLEC_LANG= MYFLEC_NO_UPDATE_CHECK=1 $BASH --norc --noprofile -i" /dev/null >/dev/null
    ! grep -q '^source ' "$LOG"
    grep -qx 'atuin init ble=0.4.0-yours' "$LOG"
}

@test "blesh: your install first, else mise's newest, else none" {
    local mise="$HOME/.local/share/mise/installs/github-akinomyoga-ble-sh"
    fake_blesh "$mise/0.4.0-devel3/ble.sh"
    fake_blesh "$mise/0.4.0-devel4/ble.sh"
    _pty_shell '' >/dev/null
    grep -qx 'source .local/share/blesh/ble.sh --attach=prompt' "$LOG"
    mv "$HOME/.local/share/blesh" "$HOME/.local/share/blesh.off"
    : >"$LOG"
    _pty_shell '' >/dev/null
    grep -qx "source ${mise#"$HOME"/}/0.4.0-devel4/ble.sh --attach=prompt" "$LOG"
    [ ! -e /usr/local/share/blesh/ble.sh ] && [ ! -e /usr/share/blesh/ble.sh ] ||
        skip "a system ble.sh is installed"
    mv "$mise" "$mise.off"
    : >"$LOG"
    _pty_shell '' >/dev/null
    ! grep -q '^source ' "$LOG"
}

@test "blesh: a first shell with ble.sh gets an editable ~/.blerc from the default" {
    _pty_shell '' >/dev/null
    [ -f "$HOME/.blerc" ]
    diff "$REPO/.bashrc.d/blerc.default" "$HOME/.blerc"
}

@test "blesh: your ~/.blerc or ~/.config/blesh/init.sh is never replaced" {
    echo 'bleopt color_scheme=mine' >"$HOME/.blerc"
    _pty_shell '' >/dev/null
    [ "$(cat "$HOME/.blerc")" = 'bleopt color_scheme=mine' ]
    rm "$HOME/.blerc"
    mkdir -p "$HOME/.config/blesh"
    echo '# mine' >"$HOME/.config/blesh/init.sh"
    _pty_shell '' >/dev/null
    [ ! -e "$HOME/.blerc" ]
    [ "$(cat "$HOME/.config/blesh/init.sh")" = '# mine' ]
}

@test "blesh: no ble.sh, or no terminal, no ~/.blerc" {
    mv "$HOME/.local/share/blesh" "$HOME/.local/share/blesh.off"
    [ ! -e /usr/local/share/blesh/ble.sh ] && [ ! -e /usr/share/blesh/ble.sh ] ||
        skip "a system ble.sh is installed"
    _pty_shell '' >/dev/null
    [ ! -e "$HOME/.blerc" ]
    mv "$HOME/.local/share/blesh.off" "$HOME/.local/share/blesh"
    printf '%s\n' '. "$HOME/.bashrc.d/loader"' exit |
        env -i HOME="$HOME" PATH="$TEST_SANDBOX/bin:$TEST_SANDBOX/sys" TERM=xterm MYFLEC_LANG= \
            MYFLEC_NO_UPDATE_CHECK=1 "$BASH" --norc --noprofile -i >/dev/null 2>&1
    [ ! -e "$HOME/.blerc" ]
}
