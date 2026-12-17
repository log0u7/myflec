# ~/.bashrc.d/fnox.bash
# fnox - secrets management (age, cloud KMS, 1Password, Bitwarden, Vault, ...)
# https://fnox.jdx.dev/

if _myflec_has fnox; then
    # Shell integration: before each prompt, fnox's hook loads the secrets
    # of the fnox.toml found in the current directory (or a parent) and
    # unloads them when you leave the project. It prepends itself to
    # PROMPT_COMMAND once, so the hook order stays fnox -> direnv.
    eval "$(fnox activate bash 2>/dev/null)"

    # Short aliases
    alias fn='fnox'
    alias fns='fnox set'
    alias fng='fnox get'
    alias fnl='fnox list'
    alias fnd='fnox remove'
    alias fne='fnox exec --'
    alias fnx='fnox exec --'
    alias fnedit='fnox edit'

    # Completion
    eval "$(fnox completion bash 2>/dev/null)"
fi
