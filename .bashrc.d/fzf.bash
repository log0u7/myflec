# ~/.bashrc.d/fzf.bash
# fzf - fuzzy finder (Ctrl-R, Ctrl-T, Alt-C)
# https://github.com/junegunn/fzf

if _myflec_has fzf; then
    # Key bindings and completion: fzf >= 0.48 prints them (fzf --bash);
    # older packaged versions (Ubuntu 24.04 ships 0.44) install them as a
    # file instead.
    if _myflec_fzf="$(fzf --bash 2>/dev/null)"; then
        eval "$_myflec_fzf"
    else
        for _myflec_fzf in \
            /usr/share/doc/fzf/examples/key-bindings.bash \
            /usr/share/fzf/shell/key-bindings.bash \
            /usr/share/fzf/key-bindings.bash; do
            if [ -r "$_myflec_fzf" ]; then
                . "$_myflec_fzf"
                break
            fi
        done
    fi
    unset _myflec_fzf

    # Use fd (if available) as the default file search command for fzf
    if _myflec_has fd; then
        export FZF_DEFAULT_COMMAND='fd --type f --hidden --follow --exclude .git'
        export FZF_CTRL_T_COMMAND="$FZF_DEFAULT_COMMAND"
    fi

    # Previews: bat (if available) for files, lsd (else ls) for directories
    if _myflec_has bat; then
        export FZF_CTRL_T_OPTS="--preview 'bat -n --color=always {}'"
    fi
    export FZF_ALT_C_OPTS="--preview 'lsd --tree {} 2>/dev/null || ls {}'"
fi
