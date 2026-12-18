#!/usr/bin/env bats
# Language modules: the environment they set, and what they leave alone.

load helpers

setup() {
    sandbox_home
}

teardown() {
    rm -rf "$TEST_SANDBOX"
}

# Source $MODULE in a clean bash (no mise on PATH), then run $CHECK.
# TOOLS_PATH, when set, is the whole PATH the module sees: fake tools only.
_in_module() {
    export REPO MODULE CHECK TOOLS_PATH
    PATH=/usr/bin:/bin bash --norc --noprofile -c '
        PATH="${TOOLS_PATH:-$PATH}"
        _myflec_has() { command -v "$1" >/dev/null 2>&1; }
        . "$REPO/.bashrc.d/_functions.bash"
        . "$REPO/.bashrc.d/$MODULE"
        eval "$CHECK"' 2>/dev/null
}

# go stand-in: `go env NAME...` only, with the defaults of the real one
fake_go() {
    mkdir -p "$TEST_SANDBOX/bin"
    cat >"$TEST_SANDBOX/bin/go" <<'EOF'
#!/bin/sh
[ "$1" = env ] || { echo "go stand-in: only 'go env', not: $*" >&2; exit 2; }
shift
for v in "$@"; do
    case "$v" in
    GOPATH) echo "${GOPATH:-$HOME/go}" ;;
    GOBIN) echo "${GOBIN:-}" ;;
    *) echo "go stand-in: unknown variable $v" >&2; exit 2 ;;
    esac
done
EOF
    chmod +x "$TEST_SANDBOX/bin/go"
}

# mise stand-in: on PATH only, the module never runs it
fake_mise() {
    mkdir -p "$TEST_SANDBOX/bin"
    printf '#!/bin/sh\necho "mise stand-in: not run here: $*" >&2\nexit 2\n' >"$TEST_SANDBOX/bin/mise"
    chmod +x "$TEST_SANDBOX/bin/mise"
}

@test "go: a system go gets its go install directory on PATH, never GOROOT" {
    unset GOROOT GOPATH GOBIN
    fake_go
    TOOLS_PATH="$TEST_SANDBOX/bin" MODULE=go.bash \
        CHECK='echo "${GOROOT:-unset}|$GOPATH|$GOBIN|$PATH"' run _in_module
    [ "$output" = "unset|$HOME/go|$HOME/go/bin|$HOME/go/bin:$TEST_SANDBOX/bin" ]
}

@test "go: a preset GOBIN is kept and put on PATH" {
    unset GOROOT GOPATH
    export GOBIN=/opt/gobin
    fake_go
    TOOLS_PATH="$TEST_SANDBOX/bin" MODULE=go.bash CHECK='echo "$GOBIN|$PATH"' run _in_module
    [ "$output" = "/opt/gobin|/opt/gobin:$TEST_SANDBOX/bin" ]
}

@test "go: without go, or with mise managing it, nothing is set" {
    unset GOROOT GOPATH GOBIN
    local check='echo "${GOROOT:-unset}|${GOPATH:-unset}|${GOBIN:-unset}|$PATH"'
    TOOLS_PATH="$TEST_SANDBOX/bin" MODULE=go.bash CHECK="$check" run _in_module
    [ "$output" = "unset|unset|unset|$TEST_SANDBOX/bin" ]
    fake_go
    fake_mise
    TOOLS_PATH="$TEST_SANDBOX/bin" MODULE=go.bash CHECK="$check" run _in_module
    [ "$output" = "unset|unset|unset|$TEST_SANDBOX/bin" ]
}

@test "go: gopath and gocd ask go, even when mise leaves GOPATH unset" {
    unset GOROOT GOPATH GOBIN
    fake_go
    fake_mise
    mkdir -p "$HOME/go/src/demo"
    TOOLS_PATH="$TEST_SANDBOX/bin" MODULE=go.bash \
        CHECK='shopt -s expand_aliases; eval gopath; gocd demo >/dev/null && pwd' run _in_module
    [ "${lines[0]}" = "$HOME/go" ]
    [ "${lines[1]}" = "$HOME/go/src/demo" ]
}

@test "rust: a preset CARGO_HOME is kept" {
    export CARGO_HOME=/opt/cargo
    MODULE=rust.bash CHECK='echo "$CARGO_HOME"' run _in_module
    [ "$output" = /opt/cargo ]
}

@test "nodejs: a preset NODE_OPTIONS is kept" {
    export NODE_OPTIONS=--no-warnings
    MODULE=nodejs.bash CHECK='echo "$NODE_OPTIONS"' run _in_module
    [ "$output" = --no-warnings ]
}

@test "rust: rustc and cargo themselves are never aliased" {
    MODULE=rust.bash CHECK='alias rustc 2>/dev/null || echo "rustc plain"; alias cargo 2>/dev/null || echo "cargo plain"' run _in_module
    [ "${lines[0]}" = "rustc plain" ]
    [ "${lines[1]}" = "cargo plain" ]
}

# npm stand-in: `npm completion bash` only, the call nodejs.bash makes
fake_npm() {
    mkdir -p "$TEST_SANDBOX/bin"
    printf '#!/bin/sh\n[ "$1 $2" = "completion bash" ] || { echo "npm stand-in: unsupported: $*" >&2; exit 2; }\n' >"$TEST_SANDBOX/bin/npm"
    chmod +x "$TEST_SANDBOX/bin/npm"
}

@test "nodejs: with mise, npm keeps its own prefix" {
    unset NPM_CONFIG_PREFIX
    fake_npm
    fake_mise
    TOOLS_PATH="$TEST_SANDBOX/bin" MODULE=nodejs.bash \
        CHECK='echo "${NPM_CONFIG_PREFIX:-unset}|$PATH"' run _in_module
    [ "$output" = "unset|$TEST_SANDBOX/bin" ]
}

@test "nodejs: a system npm gets the user prefix, a preset one wins" {
    unset NPM_CONFIG_PREFIX
    fake_npm
    TOOLS_PATH="$TEST_SANDBOX/bin" MODULE=nodejs.bash \
        CHECK='echo "$NPM_CONFIG_PREFIX|$PATH"' run _in_module
    [ "$output" = "$HOME/.npm-global|$HOME/.npm-global/bin:$TEST_SANDBOX/bin" ]
    export NPM_CONFIG_PREFIX=/opt/npm
    TOOLS_PATH="$TEST_SANDBOX/bin" MODULE=nodejs.bash \
        CHECK='echo "$NPM_CONFIG_PREFIX|$PATH"' run _in_module
    [ "$output" = "/opt/npm|/opt/npm/bin:$TEST_SANDBOX/bin" ]
}
