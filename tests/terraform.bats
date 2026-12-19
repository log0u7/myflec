#!/usr/bin/env bats
# terraform.bash: terraform, tofu and terragrunt complete themselves
# (complete -C on the binary, nothing run at startup); the tf aliases run
# terraform or tofu, picked at each call (MYFLEC_TF, the project's lock
# file, else the one installed, tofu first).

load helpers

setup() {
    sandbox_home
    mkdir -p "$TEST_SANDBOX/bin" "$TEST_SANDBOX/proj"
    export REPO
}

teardown() {
    rm -rf "$TEST_SANDBOX"
}

# Source terraform.bash in a clean bash whose PATH holds the stand-ins
# only (a terraform of the host stays out), from the project dir, then
# run $1
_in_module() {
    cd "$TEST_SANDBOX/proj" || return
    PATH="$TEST_SANDBOX/bin" "$BASH" --norc --noprofile -c '
        _myflec_has() { command -v "$1" >/dev/null 2>&1; }
        . "$REPO/.bashrc.d/_functions.bash"
        . "$REPO/.bashrc.d/terraform.bash"
        '"$1" 2>&1
}

# $1 stand-in: under complete -C, bash runs it with the command line in
# COMP_LINE and it prints the matching subcommands; run as a command, it
# prints its name and arguments
fake_tool() {
    cat >"$TEST_SANDBOX/bin/$1" <<SCRIPT
#!/bin/sh
if [ -z "\${COMP_LINE:-}" ]; then echo "$1 \$*"; exit 0; fi
for c in apply init output plan validate; do
    case "$1 \$c" in "\$COMP_LINE"*) echo "\$c" ;; esac
done
SCRIPT
    chmod +x "$TEST_SANDBOX/bin/$1"
}

# A .terraform.lock.hcl whose provider comes from registry $2, in dir $1
lock_from() {
    mkdir -p "$1"
    printf 'provider "%s/hashicorp/null" {\n  version = "3.2.3"\n}\n' "$2" \
        >"$1/.terraform.lock.hcl"
}

@test "terraform: without terraform, tofu and terragrunt, it is silent and defines nothing" {
    run "$BASH" --norc --noprofile -c '
        PATH="$1"
        _myflec_has() { command -v "$1" >/dev/null 2>&1; }
        . "$REPO/.bashrc.d/_functions.bash"
        before="$(alias -p; complete -p; declare -F)"
        . "$REPO/.bashrc.d/terraform.bash"
        [ "$before" = "$(alias -p; complete -p; declare -F)" ] && echo unchanged
    ' _ "$TEST_SANDBOX/bin"
    [ "$output" = unchanged ]
}

@test "terraform: completes itself through its binary; the tf aliases run it" {
    fake_tool terraform
    run _in_module 'complete -p terraform; alias tf tfi tfp tfa tff tfv tfo
        _myflec_tf plan -out x'
    [ "$status" -eq 0 ]
    [ "${lines[0]}" = "complete -C '$TEST_SANDBOX/bin/terraform' terraform" ]
    [ "${lines[1]}" = "alias tf='_myflec_tf'" ]
    [ "${lines[2]}" = "alias tfi='_myflec_tf init'" ]
    [ "${lines[3]}" = "alias tfp='_myflec_tf plan'" ]
    [ "${lines[4]}" = "alias tfa='_myflec_tf apply'" ]
    [ "${lines[5]}" = "alias tff='_myflec_tf fmt'" ]
    [ "${lines[6]}" = "alias tfv='_myflec_tf validate'" ]
    [ "${lines[7]}" = "alias tfo='_myflec_tf output'" ]
    [ "${lines[8]}" = "terraform plan -out x" ]
}

@test "terraform: the registered command completes a command line, as bash runs it" {
    fake_tool terraform
    run _in_module '
        read -r -a spec < <(complete -p terraform)
        eval "cmd=${spec[2]}"
        COMP_LINE="terraform pl" COMP_POINT=12 "$cmd" terraform pl terraform'
    [ "$status" -eq 0 ]
    [ "$output" = plan ]
}

@test "terraform: tf runs tofu when tofu alone is installed" {
    fake_tool tofu
    run _in_module 'complete -p tofu; _myflec_tf init'
    [ "$status" -eq 0 ]
    [ "${lines[0]}" = "complete -C '$TEST_SANDBOX/bin/tofu' tofu" ]
    [ "${lines[1]}" = "tofu init" ]
}

@test "terraform: with both installed, tf runs tofu unless MYFLEC_TF says terraform" {
    fake_tool terraform
    fake_tool tofu
    run _in_module '_myflec_tf plan; MYFLEC_TF=terraform _myflec_tf plan
        MYFLEC_TF=tofu _myflec_tf plan'
    [ "$status" -eq 0 ]
    [ "${lines[0]}" = "tofu plan" ]
    [ "${lines[1]}" = "terraform plan" ]
    [ "${lines[2]}" = "tofu plan" ]
}

@test "terraform: MYFLEC_TF naming a missing or unknown tool fails, running nothing" {
    fake_tool tofu
    run _in_module 'MYFLEC_TF=terraform _myflec_tf plan; echo "rc=$?"
        MYFLEC_TF=terrafrom _myflec_tf plan; echo "rc=$?"'
    [ "${lines[0]}" = "tf: MYFLEC_TF=terraform, but terraform is not installed" ]
    [ "${lines[1]}" = "rc=1" ]
    [ "${lines[2]}" = "tf: MYFLEC_TF must be terraform or tofu, not 'terrafrom'" ]
    [ "${lines[3]}" = "rc=1" ]
}

@test "terraform: the project's lock file picks the tool that initialized it" {
    fake_tool terraform
    fake_tool tofu
    lock_from "$TEST_SANDBOX/proj" registry.terraform.io
    lock_from "$TEST_SANDBOX/proj/infra" registry.opentofu.org
    run _in_module '_myflec_tf plan; _myflec_tf -chdir=infra plan
        MYFLEC_TF=tofu _myflec_tf plan'
    [ "$status" -eq 0 ]
    [ "${lines[0]}" = "terraform plan" ]
    [ "${lines[1]}" = "tofu -chdir=infra plan" ]
    # MYFLEC_TF wins over the lock file
    [ "${lines[2]}" = "tofu plan" ]
}

@test "terraform: a lock file naming a tool that is not installed falls back" {
    fake_tool tofu
    lock_from "$TEST_SANDBOX/proj" registry.terraform.io
    run _in_module '_myflec_tf plan'
    [ "$status" -eq 0 ]
    [ "$output" = "tofu plan" ]
}

@test "terraform: tf completes through the binary it runs" {
    fake_tool terraform
    fake_tool tofu
    run _in_module '
        COMP_LINE="tf pl" COMP_POINT=5 _myflec_tf_complete tf pl tf
        printf "%s\n" "${COMPREPLY[@]}"
        complete -p tf'
    [ "$status" -eq 0 ]
    [ "${lines[0]}" = plan ]
    [ "${lines[1]}" = "complete -F _myflec_tf_complete tf" ]
}

@test "terraform: terragrunt completes itself and gets its aliases; no tt, tg or tt* names" {
    fake_tool tofu
    fake_tool terragrunt
    run _in_module 'complete -p terragrunt; alias tgi tgp tga tgv tgo
        for n in tt tg ttv tti ttp tta ttf ttval tto; do alias "$n" 2>/dev/null; done; echo end'
    [ "$status" -eq 0 ]
    [ "${lines[0]}" = "complete -C '$TEST_SANDBOX/bin/terragrunt' terragrunt" ]
    [ "${lines[1]}" = "alias tgi='terragrunt init'" ]
    [ "${lines[2]}" = "alias tgp='terragrunt plan'" ]
    [ "${lines[3]}" = "alias tga='terragrunt apply'" ]
    [ "${lines[4]}" = "alias tgv='terragrunt validate'" ]
    [ "${lines[5]}" = "alias tgo='terragrunt output'" ]
    [ "${lines[6]}" = end ]
}
