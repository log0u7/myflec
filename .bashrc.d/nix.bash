# ~/.bashrc.d/nix.bash
# Nix, the flakes CLI: short aliases, and the completion Nix ships
# https://nix.dev/manual/nix/stable/command-ref/new-cli/nix

if _myflec_has nix; then
    # nix develop, build, run and shell are often nd, nb, nr and ns, which
    # MyFlec gives to npm (nodejs.bash)
    alias nxd='nix develop'
    alias nxb='nix build'
    alias nxr='nix run'
    alias nxs='nix shell'
    alias nfu='nix flake update'

    # Completion: Nix installs it in the share/ of its profile, ~/.nix-profile
    # (or its XDG place) for a single-user install, the default profile for a
    # multi-user one. bash-completion often finds it on first Tab, and the
    # script needs it: load it here only with bash-completion, and not twice.
    if declare -F _init_completion >/dev/null && ! complete -p nix >/dev/null 2>&1; then
        for _myflec_nix in "$HOME/.nix-profile" \
            "${XDG_STATE_HOME:-$HOME/.local/state}/nix/profile" \
            /nix/var/nix/profiles/default; do
            if [ -r "$_myflec_nix/share/bash-completion/completions/nix" ]; then
                . "$_myflec_nix/share/bash-completion/completions/nix"
                break
            fi
        done
        unset _myflec_nix
    fi
fi
