# Shared setup of the bats suite: `load helpers` in a test file.
# shellcheck shell=bash

# Repository root: the tests run against the working tree.
# shellcheck disable=SC2034 # used by the test files
REPO="$(cd "$BATS_TEST_DIRNAME/.." && pwd)"

# Sandbox $HOME (and the XDG dirs under it). python3 is resolved first: a
# version manager shim (mise, pyenv) can stop working once HOME moves.
sandbox_home() {
    PYTHON3="$(python3 -c 'import sys; print(sys.executable)' 2>/dev/null || true)"
    TEST_SANDBOX="$(mktemp -d)"
    export HOME="$TEST_SANDBOX"
    export XDG_CONFIG_HOME="$HOME/.config" XDG_STATE_HOME="$HOME/.local/state"
    export XDG_CACHE_HOME="$HOME/.cache" MYFLEC_NO_UPDATE_CHECK=1
}

# Git identity of the sandbox, isolated from the user and system configs.
sandbox_git() {
    export GIT_CONFIG_GLOBAL="$HOME/.gitconfig" GIT_CONFIG_NOSYSTEM=1
    git config --global user.name "MyFlec Test"
    git config --global user.email "test@example.invalid"
    git config --global init.defaultBranch main
}

# The shared helpers the loader provides (the tool guard, XDG paths...):
# the loader's own definitions, never a copy, also for child shells.
# shellcheck source=../.bashrc.d/loader
_MYFLEC_HELPERS_ONLY=1 . "$REPO/.bashrc.d/loader"
export -f _myflec_has _myflec_path

# A ~/.bashrc.d of the loader, _myflec.bash and two tool modules, alpha and
# beta, each defining an alias of its name
sandbox_modules() {
    mkdir -p "$HOME/.bashrc.d"
    cp "$REPO/.bashrc.d/loader" "$REPO/.bashrc.d/_myflec.bash" "$HOME/.bashrc.d/"
    printf '%s\n' "alias alpha='echo alpha'" >"$HOME/.bashrc.d/alpha.bash"
    printf '%s\n' "alias beta='echo beta'" >"$HOME/.bashrc.d/beta.bash"
}

# Create a unix socket file at $1 (skips the test without python3).
make_socket() {
    [ -n "$PYTHON3" ] || skip "python3 unavailable: cannot create a unix socket file"
    "$PYTHON3" -c 'import socket, sys; socket.socket(socket.AF_UNIX).bind(sys.argv[1])' "$1"
}
