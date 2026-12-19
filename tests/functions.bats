#!/usr/bin/env bats
# _functions.bash: setup_tool_path, _myflec_docker_fallback, the completion
# cache, and the extract, mkcd, calc and searchhosts helpers.

load helpers

setup() {
    sandbox_home
    mkdir -p "$TEST_SANDBOX/bin"
    # shellcheck disable=SC1090
    . "$REPO/.bashrc.d/_functions.bash"
}

teardown() {
    rm -rf "$TEST_SANDBOX"
}

@test "setup_tool_path exports the variable and prepends the dir once" {
    PATH="/usr/bin:/bin"
    setup_tool_path TOOL_HOME "$TEST_SANDBOX/tool"
    setup_tool_path TOOL_HOME "$TEST_SANDBOX/tool"
    [ "$TOOL_HOME" = "$TEST_SANDBOX/tool" ]
    [ "$PATH" = "$TEST_SANDBOX/tool:/usr/bin:/bin" ]
}

@test "setup_tool_path prepends the bin subdirectory" {
    PATH="/usr/bin:/bin"
    setup_tool_path TOOL_HOME "$TEST_SANDBOX/tool" /bin
    [ "$TOOL_HOME" = "$TEST_SANDBOX/tool" ]
    [ "$PATH" = "$TEST_SANDBOX/tool/bin:/usr/bin:/bin" ]
}

@test "setup_tool_path leaves a dir already in PATH where it is" {
    PATH="/usr/bin:$TEST_SANDBOX/tool:/bin"
    setup_tool_path TOOL_HOME "$TEST_SANDBOX/tool"
    [ "$PATH" = "/usr/bin:$TEST_SANDBOX/tool:/bin" ]
}

@test "docker fallback keeps the native binary, even with docker present" {
    printf '#!/bin/sh\n' >"$TEST_SANDBOX/bin/nativetool"
    printf '#!/bin/sh\n' >"$TEST_SANDBOX/bin/docker"
    chmod +x "$TEST_SANDBOX/bin/nativetool" "$TEST_SANDBOX/bin/docker"
    PATH="$TEST_SANDBOX/bin:$PATH"
    # called in this shell, not through run: an alias it defined stays here
    _myflec_docker_fallback nativetool fake/image
    run alias nativetool
    [ "$status" -ne 0 ]
}

@test "docker fallback aliases an absent tool to a docker run as the caller" {
    printf '#!/bin/sh\n' >"$TEST_SANDBOX/bin/docker"
    chmod +x "$TEST_SANDBOX/bin/docker"
    PATH="$TEST_SANDBOX/bin:$PATH"
    _myflec_docker_fallback absenttool fake/image
    run alias absenttool
    [ "$status" -eq 0 ]
    [[ "$output" == *"docker run --rm"*"--user"*"fake/image"* ]]
}

# A tool that counts its runs and prints a completion script
fake_completer() {
    printf '#!/bin/sh\necho run >>"%s"\necho '"'"'complete -W "alpha beta" fakecomp'"'"'\n' \
        "$TEST_SANDBOX/runs" >"$TEST_SANDBOX/bin/fakecomp"
    chmod +x "$TEST_SANDBOX/bin/fakecomp"
}

@test "completion cache: generated once, reused, rebuilt for a newer binary" {
    fake_completer
    PATH="$TEST_SANDBOX/bin:$PATH"
    _myflec_completion fakecomp completion bash
    _myflec_completion fakecomp completion bash
    [ "$(wc -l <"$TEST_SANDBOX/runs")" -eq 1 ]
    complete -p fakecomp | grep -q 'alpha beta'
    touch -d '+1 minute' "$TEST_SANDBOX/bin/fakecomp"
    _myflec_completion fakecomp completion bash
    [ "$(wc -l <"$TEST_SANDBOX/runs")" -eq 2 ]
}

@test "completion cache: another binary of the same name rebuilds it" {
    fake_completer
    PATH="$TEST_SANDBOX/bin:$PATH"
    _myflec_completion fakecomp completion bash
    mkdir -p "$TEST_SANDBOX/bin2"
    cp -p "$TEST_SANDBOX/bin/fakecomp" "$TEST_SANDBOX/bin2/fakecomp"
    touch -d '-1 day' "$TEST_SANDBOX/bin2/fakecomp"
    PATH="$TEST_SANDBOX/bin2:$PATH"
    _myflec_completion fakecomp completion bash
    [ "$(wc -l <"$TEST_SANDBOX/runs")" -eq 2 ]
}

@test "completion cache: a failed run caches nothing, a missing tool is skipped" {
    printf '#!/bin/sh\nexit 1\n' >"$TEST_SANDBOX/bin/broken"
    chmod +x "$TEST_SANDBOX/bin/broken"
    PATH="$TEST_SANDBOX/bin:$PATH"
    _myflec_completion broken completion bash
    [ ! -e "$XDG_CACHE_HOME/myflec/completions/broken.bash" ]
    run _myflec_completion no-such-tool completion bash
    [ "$status" -eq 0 ]
}

# A directory "pkg" holding one file, archived as $1 in $TEST_SANDBOX/arc
_archive() {
    local _src="$TEST_SANDBOX/src"
    mkdir -p "$_src/pkg" "$TEST_SANDBOX/arc"
    echo content >"$_src/pkg/file"
    case "$1" in
    *.tar.gz) tar -C "$_src" -czf "$TEST_SANDBOX/arc/$1" pkg ;;
    *.tar.xz) tar -C "$_src" -cJf "$TEST_SANDBOX/arc/$1" pkg ;;
    *.tar.zst) tar -C "$_src" --zstd -cf "$TEST_SANDBOX/arc/$1" pkg ;;
    *.tar.bz2) tar -C "$_src" -cjf "$TEST_SANDBOX/arc/$1" pkg ;;
    *.zip) (cd "$_src" && zip -qr "$TEST_SANDBOX/arc/$1" pkg) ;;
    esac
}

@test "extract: tar archives, compound suffixes first (gz, xz, zstd, bz2)" {
    local _a
    for _a in a.tar.gz b.tar.xz c.tar.zst d.tar.bz2; do
        case "$_a" in
        *.zst) command -v zstd >/dev/null || continue ;;
        *.bz2) command -v bzip2 >/dev/null || continue ;;
        esac
        _archive "$_a"
        rm -rf "$TEST_SANDBOX/out" && mkdir "$TEST_SANDBOX/out"
        (cd "$TEST_SANDBOX/out" && fExtract "$TEST_SANDBOX/arc/$_a")
        [ "$(cat "$TEST_SANDBOX/out/pkg/file")" = content ] || {
            echo "not extracted: $_a"
            return 1
        }
    done
}

@test "extract: a single compressed file, an unknown format, a missing file" {
    command -v xz >/dev/null || skip "xz is needed"
    echo content >"$TEST_SANDBOX/single"
    xz "$TEST_SANDBOX/single"
    fExtract "$TEST_SANDBOX/single.xz"
    [ "$(cat "$TEST_SANDBOX/single")" = content ]
    touch "$TEST_SANDBOX/x.unknown"
    run fExtract "$TEST_SANDBOX/x.unknown"
    [ "$status" -eq 1 ]
    [ "$output" = "Unsupported format: $TEST_SANDBOX/x.unknown" ]
    run fExtract "$TEST_SANDBOX/missing.tar.gz"
    [ "$status" -eq 1 ]
    [ "$output" = "$TEST_SANDBOX/missing.tar.gz is not a valid file" ]
}

@test "mkcd: creates the nested directory and enters it" {
    cd "$TEST_SANDBOX"
    fMkcd a/b/c
    [ "$PWD" = "$TEST_SANDBOX/a/b/c" ]
    # an existing one is entered too
    cd "$TEST_SANDBOX"
    fMkcd a/b
    [ "$PWD" = "$TEST_SANDBOX/a/b" ]
}

@test "calc: evaluates its arguments with bc" {
    command -v bc >/dev/null || skip "bc is needed"
    run fCalc '2 + 3 * 4'
    [ "$output" = 14 ]
    run fCalc 'scale=2; 10 / 4'
    [ "$output" = 2.50 ]
    # unquoted, as typed: calc 2 + 3
    run fCalc 2 + 3
    [ "$output" = 5 ]
}

@test "searchhosts: names and HostName values of ~/.ssh/config and config.d, quietly" {
    mkdir -p "$HOME/.ssh/config.d"
    cat >"$HOME/.ssh/config" <<'CONF'
Host bastion bastion-eu
    HostName bastion.company.example
Include config.d/*
CONF
    printf '  host build-01 BUILD-02\n    hostname 10.0.0.7\n' >"$HOME/.ssh/config.d/work"
    # its order follows the locale's sort: compare the sets
    run fSearchHosts bastion
    [ "$status" -eq 0 ]
    [ "$(printf '%s\n' "${lines[@]}" | LC_ALL=C sort)" = $'bastion\nbastion-eu\nbastion.company.example' ]
    # case-insensitive, config.d included, a dir in config.d skipped
    mkdir "$HOME/.ssh/config.d/sub"
    run fSearchHosts build
    [ "$(printf '%s\n' "${lines[@]}" | LC_ALL=C sort)" = $'BUILD-02\nbuild-01' ]
    run fSearchHosts
    [ "$status" -eq 1 ]
    [ -z "$output" ]
}

@test "searchhosts: no config at all is no error" {
    run fSearchHosts anything
    [ -z "$output" ]
}
