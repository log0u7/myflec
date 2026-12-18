# ~/.bashrc.d/mise.bash
# mise - polyglot version manager, task runner, env loader
# https://mise.jdx.dev/

if _myflec_has mise; then
    eval "$(mise activate bash)"

    # Short aliases
    alias mi='mise'
    alias miu='mise use'
    alias mii='mise install'
    alias mir='mise run'
    alias mil='mise list'
    alias mig='mise use -g'
    alias miex='mise exec --' # not mix: Elixir's build tool
    alias mie='mise env'
    alias mit='mise tasks'
    alias miv='mise version'
    alias miup='mise upgrade'
    alias mils='mise ls'
    alias miw='mise where'

    # Completion
    _myflec_completion mise completion bash
fi
