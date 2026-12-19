# ~/.bashrc.d/terraform.bash
# Terraform, OpenTofu and Terragrunt: completion and short aliases
# https://developer.hashicorp.com/terraform/cli  https://opentofu.org/docs/cli/
#
# Completion: each binary completes its own command line (complete -C),
# the line -install-autocomplete would write to ~/.bashrc. Nothing runs at
# shell start. Aliases: the oh-my-zsh terraform, opentofu and terragrunt
# plugin names. tf stays terraform's (TinyFugue's tf is rare); no tt or tg,
# which Treetop and TopGit ship.

if _myflec_has terraform; then
    complete -C "$(type -P terraform)" terraform
    alias tf='terraform'
    alias tfi='terraform init'
    alias tfp='terraform plan'
    alias tfa='terraform apply'
    alias tff='terraform fmt'
    alias tfv='terraform validate'
    alias tfo='terraform output'
fi

if _myflec_has tofu; then
    complete -C "$(type -P tofu)" tofu
    alias tti='tofu init'
    alias ttp='tofu plan'
    alias tta='tofu apply'
    alias ttf='tofu fmt'
    alias ttval='tofu validate' # not ttv: a TV viewer
    alias tto='tofu output'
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
