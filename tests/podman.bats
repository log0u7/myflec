#!/usr/bin/env bats
# Zero-install tools on docker or podman (_myflec_docker_fallback): the
# engine choice and its override, rootless podman's --userns=keep-id, fully
# qualified images, the podman socket of the container tools, and a native
# binary still winning. The docker and podman stand-ins take "run" with the
# options MyFlec passes, check them as the real engines do, and record
# their arguments, one per line.

load helpers

setup() {
    sandbox_home
    cp -r "$REPO/.bashrc.d" "$HOME/.bashrc.d"
    mkdir -p "$TEST_SANDBOX/bin" "$TEST_SANDBOX/sys" "$HOME/project"
    export XDG_RUNTIME_DIR="$TEST_SANDBOX/run" ENGINE_LOG="$TEST_SANDBOX/engine.log"
    mkdir -p "$XDG_RUNTIME_DIR/podman"
    # The host commands the loader and the aliases run, and nothing else:
    # a docker or podman installed on the host stays out of sight
    local c
    for c in grep id mkdir stat; do
        ln -s "$(type -P "$c")" "$TEST_SANDBOX/sys/$c"
    done
}

teardown() {
    rm -rf "$TEST_SANDBOX"
}

# podman stand-in. Like podman, it refuses a bind mount whose source is
# missing, and a short image name: podman would ask which registry to use
# (or fail without a terminal).
fake_podman() {
    cat >"$TEST_SANDBOX/bin/podman" <<'SCRIPT'
#!/bin/sh
[ "${1:-}" = run ] || { echo "Error: podman stand-in: unsupported: $*" >&2; exit 125; }
printf '%s\n' podman "$@" >"$ENGINE_LOG"
shift
while [ $# -gt 0 ]; do
    case "$1" in
    --rm | -i | -t | -it | -ti | --userns=keep-id) ;;
    -e | -w | --security-opt | --entrypoint) shift ;;
    -v)
        [ -e "${2%%:*}" ] || { echo "Error: statfs ${2%%:*}: no such file or directory" >&2; exit 125; }
        shift
        ;;
    -*) echo "Error: podman stand-in: unexpected option: $1" >&2; exit 125 ;;
    *) break ;;
    esac
    shift
done
case "${1:-}" in
*/*) registry="${1%%/*}" ;;
*) registry="" ;;
esac
case "$registry" in
*.* | *:* | localhost) ;;
*) echo "Error: short-name resolution enforced but cannot prompt without a TTY: \"${1:-}\"" >&2; exit 125 ;;
esac
SCRIPT
    chmod +x "$TEST_SANDBOX/bin/podman"
}

# docker stand-in: docker resolves short names on Docker Hub, and creates
# a missing bind mount source
fake_docker() {
    cat >"$TEST_SANDBOX/bin/docker" <<'SCRIPT'
#!/bin/sh
[ "${1:-}" = run ] || { echo "docker stand-in: unsupported: $*" >&2; exit 125; }
printf '%s\n' docker "$@" >"$ENGINE_LOG"
shift
while [ $# -gt 0 ]; do
    case "$1" in
    --rm | -i | -t | -it | -ti) ;;
    -e | -w | -v | --user | --group-add | --entrypoint) shift ;;
    -*) echo "unknown flag: $1" >&2; exit 125 ;;
    *) break ;;
    esac
    shift
done
[ -n "${1:-}" ] || { echo '"docker run" requires at least 1 argument.' >&2; exit 125; }
SCRIPT
    chmod +x "$TEST_SANDBOX/bin/docker"
}

# A native tool, found on PATH; never run by these tests
fake_native() {
    printf '#!/bin/sh\necho "%s stand-in: not run here" >&2\nexit 2\n' "$1" \
        >"$TEST_SANDBOX/bin/$1"
    chmod +x "$TEST_SANDBOX/bin/$1"
}

# The loader in a clean shell with the stand-ins, then the command line $1
# in $HOME/project; MYFLEC_CONTAINER_ENGINE passes through
_myflec_run() {
    env -i HOME="$HOME" PATH="$TEST_SANDBOX/bin:$TEST_SANDBOX/sys" \
        XDG_RUNTIME_DIR="$XDG_RUNTIME_DIR" ENGINE_LOG="$ENGINE_LOG" \
        MYFLEC_CONTAINER_ENGINE="${MYFLEC_CONTAINER_ENGINE:-}" \
        MYFLEC_LANG= MYFLEC_NO_UPDATE_CHECK=1 \
        "$BASH" --norc --noprofile -c '. "$HOME/.bashrc.d/loader"
            cd "$HOME/project" && eval "$1"' _ "$1"
}

@test "engine: docker when installed, else podman, else no alias" {
    fake_docker
    fake_podman
    run _myflec_run 'yq .a f.yml'
    [ "$status" -eq 0 ]
    [ "$(head -1 "$ENGINE_LOG")" = docker ]
    rm "$TEST_SANDBOX/bin/docker"
    run _myflec_run 'yq .a f.yml'
    [ "$status" -eq 0 ]
    [ "$(head -1 "$ENGINE_LOG")" = podman ]
    rm "$TEST_SANDBOX/bin/podman"
    run _myflec_run 'type -t yq lazydocker || echo none'
    [ "$output" = none ]
}

@test "override: MYFLEC_CONTAINER_ENGINE picks the engine, and only that one" {
    fake_docker
    fake_podman
    MYFLEC_CONTAINER_ENGINE=podman run _myflec_run 'yq .a f.yml'
    [ "$status" -eq 0 ]
    [ "$(head -1 "$ENGINE_LOG")" = podman ]
    rm "$TEST_SANDBOX/bin/podman"
    MYFLEC_CONTAINER_ENGINE=podman run _myflec_run 'type -t yq || echo none'
    [ "$output" = none ]
    MYFLEC_CONTAINER_ENGINE=nerdctl run _myflec_run 'type -t yq || echo none'
    [ "$output" = none ]
}

@test "podman: keep-id instead of --user, no SELinux label, \$PWD on /work" {
    fake_podman
    run _myflec_run 'yq -i .a=1 f.yml'
    [ "$status" -eq 0 ]
    [ "$(cat "$ENGINE_LOG")" = "$(printf '%s\n' podman run --rm -i --userns=keep-id \
        --security-opt label=disable -e HOME=/tmp -v "$HOME/project:/work" -w /work \
        docker.io/mikefarah/yq:4 -i .a=1 f.yml)" ]
}

@test "podman: every zero-install tool runs with a fully qualified image" {
    fake_podman
    make_socket "$XDG_RUNTIME_DIR/podman/podman.sock"
    run _myflec_run 'for n in $(compgen -a); do
        case "${BASH_ALIASES[$n]}" in
        *"podman run "*) eval "$n" || echo "refused: $n"; echo "$n" ;;
        esac
    done'
    echo "$output" # shown when the test fails
    [ "$status" -eq 0 ]
    [ "${lines[*]}" = "ctop dive glow jq lazydocker mdq sherlock yq" ]
}

@test "podman: ctop, dive and lazydocker get the user's podman socket" {
    fake_podman
    make_socket "$XDG_RUNTIME_DIR/podman/podman.sock"
    run _myflec_run lazydocker
    [ "$status" -eq 0 ]
    [ "$(cat "$ENGINE_LOG")" = "$(printf '%s\n' podman run --rm -i --userns=keep-id \
        --security-opt label=disable -t \
        -v "$XDG_RUNTIME_DIR/podman/podman.sock:/var/run/docker.sock" \
        -v "$HOME/.config/lazydocker:/.config/jesseduffield/lazydocker" \
        docker.io/lazyteam/lazydocker)" ]
    [ -d "$HOME/.config/lazydocker" ]
    run _myflec_run 'dive alpine:3'
    [ "$status" -eq 0 ]
    [ "$(cat "$ENGINE_LOG")" = "$(printf '%s\n' podman run --rm -i --userns=keep-id \
        --security-opt label=disable -t \
        -v "$XDG_RUNTIME_DIR/podman/podman.sock:/var/run/docker.sock" \
        docker.io/wagoodman/dive alpine:3)" ]
}

@test "podman: without its socket, a tool says what to enable and stops" {
    fake_podman
    run _myflec_run 'ctop'
    [ "$status" -ne 0 ]
    [[ "$output" == *"ctop: no podman socket at $XDG_RUNTIME_DIR/podman/podman.sock"* ]]
    [[ "$output" == *"systemctl --user enable --now podman.socket"* ]]
    [ ! -e "$ENGINE_LOG" ]
    run _myflec_run lazydocker
    [ "$status" -ne 0 ]
    [ ! -e "$ENGINE_LOG" ]
    [ ! -e "$HOME/.config/lazydocker" ]
}

@test "docker: unchanged, ctop runs as root on the socket, lazydocker as you" {
    fake_docker
    run _myflec_run 'ctop; alias lazydocker'
    [ "$status" -eq 0 ]
    grep -qxE -- '-t|-it|-ti' "$ENGINE_LOG"
    grep -qx /var/run/docker.sock:/var/run/docker.sock "$ENGINE_LOG"
    ! grep -qx -- --user "$ENGINE_LOG"
    [[ "$output" == *'--user "$(id -u):$(id -g)" --group-add "$(stat -c %g /var/run/docker.sock)"'* ]]
}

@test "a native binary wins over the container, whatever the engine" {
    fake_docker
    fake_podman
    fake_native yq
    fake_native lazydocker
    run _myflec_run 'type -t yq lazydocker'
    [ "${lines[*]}" = "file file" ]
    MYFLEC_CONTAINER_ENGINE=podman run _myflec_run 'type -t yq lazydocker'
    [ "${lines[*]}" = "file file" ]
}
