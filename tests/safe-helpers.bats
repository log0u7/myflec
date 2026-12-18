#!/usr/bin/env bats
# Helpers that delete files: venvdel (python.bash) deletes a virtual
# environment only, node-clean (nodejs.bash) removes node_modules only,
# keeps the lockfiles and reinstalls the versions they pin.

load helpers

setup() {
    sandbox_home
    mkdir -p "$TEST_SANDBOX/bin" "$TEST_SANDBOX/work"
    # the only system command the helpers run, apart from the stand-ins
    ln -s "$(type -P rm)" "$TEST_SANDBOX/bin/rm"
    cd "$TEST_SANDBOX/work" || return
}

teardown() {
    rm -rf "$TEST_SANDBOX"
}

# Load $MODULE in a clean bash, then run "$@" in the current directory
# with the sandbox bin as the whole PATH: the stand-ins and rm only.
_helper() {
    export REPO MODULE TEST_SANDBOX
    PATH=/usr/bin:/bin bash --norc --noprofile -c '
        _myflec_has() { command -v "$1" >/dev/null 2>&1; }
        . "$REPO/.bashrc.d/_functions.bash"
        . "$REPO/.bashrc.d/$MODULE"
        PATH="$TEST_SANDBOX/bin"
        "$@"' _helper "$@"
}

# Package manager stand-in: fake_pm <name> <args...> accepts that one
# call only, and records it in $TEST_SANDBOX/calls
fake_pm() {
    local name="$1"
    shift
    cat >"$TEST_SANDBOX/bin/$name" <<EOF
#!/bin/sh
[ "\$*" = "$*" ] || { echo "$name stand-in: only '$name $*', not: \$*" >&2; exit 2; }
echo "$name \$*" >>"$TEST_SANDBOX/calls"
EOF
    chmod +x "$TEST_SANDBOX/bin/$name"
}

@test "venvdel: a directory that is not a venv is kept, status 1" {
    mkdir -p project/src
    MODULE=python.bash run _helper venvdel project
    [ "$status" -eq 1 ]
    [[ "$output" == *"not a virtual environment"* ]]
    [ -d project/src ]
}

@test "venvdel: a venv (pyvenv.cfg) is deleted" {
    mkdir -p .venv/bin
    echo "home = /usr/bin" >.venv/pyvenv.cfg
    MODULE=python.bash run _helper venvdel .venv
    [ "$status" -eq 0 ]
    [ ! -e .venv ]
}

@test "node-clean: without package.json, nothing is deleted, status 1" {
    fake_pm npm install
    mkdir node_modules
    touch package-lock.json yarn.lock pnpm-lock.yaml
    MODULE=nodejs.bash run _helper node-clean
    [ "$status" -eq 1 ]
    [ -d node_modules ] && [ -f package-lock.json ] && [ -f yarn.lock ] && [ -f pnpm-lock.yaml ]
    [ ! -e "$TEST_SANDBOX/calls" ]
}

@test "node-clean: removes node_modules, keeps package-lock.json, runs npm ci" {
    fake_pm npm ci
    mkdir -p node_modules/left-pad
    echo '{}' >package.json
    echo '{"lockfileVersion": 3}' >package-lock.json
    MODULE=nodejs.bash run _helper node-clean
    [ "$status" -eq 0 ]
    [ ! -e node_modules ]
    [ "$(cat package-lock.json)" = '{"lockfileVersion": 3}' ]
    [ "$(cat "$TEST_SANDBOX/calls")" = "npm ci" ]
}

@test "node-clean: pnpm and yarn lockfiles get a frozen install, none gets npm install" {
    echo '{}' >package.json
    touch pnpm-lock.yaml
    fake_pm pnpm install --frozen-lockfile
    MODULE=nodejs.bash run _helper node-clean
    [ "$status" -eq 0 ] && [ -f pnpm-lock.yaml ]
    rm pnpm-lock.yaml
    touch yarn.lock
    fake_pm yarn install --frozen-lockfile
    MODULE=nodejs.bash run _helper node-clean
    [ "$status" -eq 0 ] && [ -f yarn.lock ]
    rm yarn.lock
    fake_pm npm install
    MODULE=nodejs.bash run _helper node-clean
    [ "$status" -eq 0 ]
    [ "$(cat "$TEST_SANDBOX/calls")" = "pnpm install --frozen-lockfile
yarn install --frozen-lockfile
npm install" ]
}

@test "node-clean: without the package manager the lockfile needs, nothing is deleted" {
    fake_pm npm install
    mkdir node_modules
    echo '{}' >package.json
    touch pnpm-lock.yaml
    MODULE=nodejs.bash run _helper node-clean
    [ "$status" -eq 1 ]
    [[ "$output" == *"pnpm"* ]]
    [ -d node_modules ] && [ -f pnpm-lock.yaml ]
    [ ! -e "$TEST_SANDBOX/calls" ]
}
