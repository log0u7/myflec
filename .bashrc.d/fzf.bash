# ~/.bashrc.d/fzf.bash
# fzf - fuzzy finder (Ctrl-R, Ctrl-T, Alt-C)
# https://github.com/junegunn/fzf

if _myflec_has fzf; then
    # Ctrl-R stays atuin's when its module set it up (atuin.bash loads
    # first): an empty FZF_CTRL_R_COMMAND keeps fzf's key bindings off it,
    # Ctrl-T and Alt-C stay fzf's. fzf 0.66+ honours it; an older fzf, and
    # ble.sh's fzf integration (it binds C-r itself), still take Ctrl-R.
    if declare -F __atuin_history >/dev/null; then
        # shellcheck disable=SC2034 # read by fzf's key bindings, below
        FZF_CTRL_R_COMMAND=
    fi

    # Key bindings and completion. Under ble.sh 0.4+ (blesh.bash), its own
    # fzf integration, as ble.sh asks (fzf's scripts clash with its line
    # editor), loaded once the prompt is idle. Otherwise fzf >= 0.48 prints
    # them (fzf --bash); older packaged versions (Ubuntu 24.04 ships 0.44)
    # install them as a file instead.
    if [ -n "${BLE_VERSION:-}" ] && [ "${_ble_version:-0}" -ge 400 ]; then
        ble-import -d integration/fzf-completion
        ble-import -d integration/fzf-key-bindings
    elif _myflec_fzf="$(fzf --bash 2>/dev/null)"; then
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
