# ~/.bashrc.d/terraform.bash
# Terraform, OpenTofu and Terragrunt: completion and short aliases
# https://developer.hashicorp.com/terraform/cli  https://opentofu.org/docs/cli/
#
# Purpose: one set of aliases for terraform and tofu, which replace each
# other: tf runs the right one for the current project.
#
# Usage: tf, tfi, tfp, tfa, tff, tfv, tfo (init, plan, apply, fmt,
# validate, output). At each call, tf runs:
#   1. MYFLEC_TF (terraform or tofu) when it is set;
#   2. else the tool that initialized the project: its .terraform.lock.hcl
#      names the registry the providers came from (registry.opentofu.org
#      for tofu, registry.terraform.io for terraform), in the current
#      directory or the one -chdir= gives;
#   3. else the one installed, tofu when both are.
# `tf version` tells which one runs. Terragrunt picks its own (--tf-path).
#
# Internals: each binary completes its own command line (complete -C), the
# line -install-autocomplete would write to ~/.bashrc; tf completes through
# the binary it would run. Nothing runs at shell start. Alias names: the
# oh-my-zsh terraform and terragrunt plugins. No tt or tg, which Treetop
# and TopGit ship.

if _myflec_has terraform || _myflec_has tofu; then
    _myflec_has terraform && complete -C "$(type -P terraform)" terraform
    _myflec_has tofu && complete -C "$(type -P tofu)" tofu

    # Print the binary tf runs from directory $1 (see Usage above)
    _myflec_tf_bin() {
        local _lock="${1:-.}/.terraform.lock.hcl" _t=
        case "${MYFLEC_TF:-}" in
        '') ;;
        terraform | tofu)
            if type -P "$MYFLEC_TF" >/dev/null; then
                printf '%s\n' "$MYFLEC_TF"
                return 0
            fi
            echo "tf: MYFLEC_TF=$MYFLEC_TF, but $MYFLEC_TF is not installed" >&2
            return 1
            ;;
        *)
            echo "tf: MYFLEC_TF must be terraform or tofu, not '$MYFLEC_TF'" >&2
            return 1
            ;;
        esac
        if [ -f "$_lock" ]; then
            local _hcl
            _hcl="$(<"$_lock")"
            if [[ $_hcl == *registry.opentofu.org/* ]]; then
                _t=tofu
            elif [[ $_hcl == *registry.terraform.io/* ]]; then
                _t=terraform
            fi
            if [ -n "$_t" ] && type -P "$_t" >/dev/null; then
                printf '%s\n' "$_t"
                return 0
            fi
        fi
        for _t in tofu terraform; do
            if type -P "$_t" >/dev/null; then
                printf '%s\n' "$_t"
                return 0
            fi
        done
        echo "tf: neither tofu nor terraform is installed" >&2
        return 1
    }

    _myflec_tf() {
        local _dir=. _bin
        case "${1:-}" in -chdir=*) _dir="${1#-chdir=}" ;; esac
        _bin="$(_myflec_tf_bin "$_dir")" || return 1
        command "$_bin" "$@"
    }

    # Complete tf as the binary it runs: its own completer reads the
    # command line with tf replaced by the binary's name
    _myflec_tf_complete() {
        local _bin _line _prev="$3"
        _bin="$(_myflec_tf_bin 2>/dev/null)" || return 0
        _line="$_bin${COMP_LINE#"$1"}"
        [ "$_prev" = "$1" ] && _prev="$_bin"
        mapfile -t COMPREPLY < <(COMP_LINE="$_line" \
            COMP_POINT=$((COMP_POINT + ${#_bin} - ${#1})) \
            "$(type -P "$_bin")" "$_bin" "$2" "$_prev")
    }
    complete -F _myflec_tf_complete tf

    alias tf='_myflec_tf'
    alias tfi='_myflec_tf init'
    alias tfp='_myflec_tf plan'
    alias tfa='_myflec_tf apply'
    alias tff='_myflec_tf fmt'
    alias tfv='_myflec_tf validate'
    alias tfo='_myflec_tf output'
fi

# Terragrunt's shortcuts for these commands work in every version
# (oh-my-zsh spells them terragrunt run -- <command>, Terragrunt 0.73+)
if _myflec_has terragrunt; then
    complete -C "$(type -P terragrunt)" terragrunt
    alias tgi='terragrunt init'
    alias tgp='terragrunt plan'
    alias tga='terragrunt apply'
    alias tgv='terragrunt validate'
    alias tgo='terragrunt output'
fi
