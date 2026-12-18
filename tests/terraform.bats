#!/usr/bin/env bats
# terraform.bash: terraform, tofu and terragrunt complete themselves
# (complete -C on the binary, nothing run at startup), and their aliases.

load helpers

setup() {
    sandbox_home
    mkdir -p "$TEST_SANDBOX/bin"
    export REPO
}

teardown() {
    rm -rf "$TEST_SANDBOX"
}

# Source terraform.bash in a clean bash whose PATH holds the stand-ins
# only (a terraform of the host stays out), then run $1
_in_module() {
    PATH="$TEST_SANDBOX/bin" "$BASH" --norc --noprofile -c '
        _myflec_has() { command -v "$1" >/dev/null 2>&1; }
        . "$REPO/.bashrc.d/_functions.bash"
        . "$REPO/.bashrc.d/terraform.bash"
        '"$1" 2>&1
}

# $1 stand-in: under complete -C, bash runs it with the command line in
# COMP_LINE and it prints the matching subcommands; any other run fails
fake_self_completer() {
    cat >"$TEST_SANDBOX/bin/$1" <<SCRIPT
#!/bin/sh
[ -n "\${COMP_LINE:-}" ] || { echo "$1 stand-in: only completes, not: \$*" >&2; exit 2; }
for c in apply init output plan validate; do
    case "$1 \$c" in "\$COMP_LINE"*) echo "\$c" ;; esac
done
SCRIPT
    chmod +x "$TEST_SANDBOX/bin/$1"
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

@test "terraform: completes itself through its binary, and gets the tf aliases" {
    fake_self_completer terraform
    run _in_module 'complete -p terraform; alias tfi tfp tfa tff tfv tfo; alias tf 2>/dev/null || echo "no tf"'
    [ "$status" -eq 0 ]
    [ "${lines[0]}" = "complete -C '$TEST_SANDBOX/bin/terraform' terraform" ]
    [ "${lines[1]}" = "alias tfi='terraform init'" ]
    [ "${lines[2]}" = "alias tfp='terraform plan'" ]
    [ "${lines[3]}" = "alias tfa='terraform apply'" ]
    [ "${lines[4]}" = "alias tff='terraform fmt'" ]
    [ "${lines[5]}" = "alias tfv='terraform validate'" ]
    [ "${lines[6]}" = "alias tfo='terraform output'" ]
    [ "${lines[7]}" = "no tf" ]
}

@test "terraform: the registered command completes a command line, as bash runs it" {
    fake_self_completer terraform
    run _in_module '
        read -r -a spec < <(complete -p terraform)
        eval "cmd=${spec[2]}"
        COMP_LINE="terraform pl" COMP_POINT=12 "$cmd" terraform pl terraform'
    [ "$status" -eq 0 ]
    [ "$output" = plan ]
}

@test "terraform: tofu and terragrunt complete themselves and get their aliases" {
    fake_self_completer tofu
    fake_self_completer terragrunt
    run _in_module 'complete -p tofu terragrunt; alias tti ttp tta ttf ttval tto tgi tgp tga tgv tgo
        for n in tf tt tg ttv tfi; do alias "$n" 2>/dev/null; done; echo end'
    [ "$status" -eq 0 ]
    [ "${lines[0]}" = "complete -C '$TEST_SANDBOX/bin/tofu' tofu" ]
    [ "${lines[1]}" = "complete -C '$TEST_SANDBOX/bin/terragrunt' terragrunt" ]
    [ "${lines[2]}" = "alias tti='tofu init'" ]
    [ "${lines[3]}" = "alias ttp='tofu plan'" ]
    [ "${lines[4]}" = "alias tta='tofu apply'" ]
    [ "${lines[5]}" = "alias ttf='tofu fmt'" ]
    [ "${lines[6]}" = "alias ttval='tofu validate'" ]
    [ "${lines[7]}" = "alias tto='tofu output'" ]
    [ "${lines[8]}" = "alias tgi='terragrunt init'" ]
    [ "${lines[9]}" = "alias tgp='terragrunt plan'" ]
    [ "${lines[10]}" = "alias tga='terragrunt apply'" ]
    [ "${lines[11]}" = "alias tgv='terragrunt validate'" ]
    [ "${lines[12]}" = "alias tgo='terragrunt output'" ]
    # no tf, tt, tg (real commands) nor ttv, and no terraform aliases without terraform
    [ "${lines[13]}" = end ]
}
