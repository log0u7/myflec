# ~/.bashrc.d/atuin.bash
# atuin - sync, search, and backup shell history with encryption
# https://atuin.sh/
#
# Purpose: enhanced shell history with fuzzy search and optional sync.
#
# Usage: press Ctrl-R to search history interactively. Up-arrow history search
# requires a preexec provider (bash-preexec or ble.sh). Without one, up-arrow
# is disabled but Ctrl-R still works. To enable up-arrow, install bash-preexec:
#   curl https://raw.githubusercontent.com/rcaloras/bash-preexec/master/bash-preexec.sh \
#     -o ~/.bash-preexec.sh
#
# Internals: ble.sh (BLE_VERSION; blesh.bash loads it before this module,
# so atuin's init uses its hooks) or an already loaded bash-preexec
# (bash_preexec_imported, or __bp_imported for older releases) is the
# preexec provider, detected the way atuin does; otherwise bash-preexec is
# sourced when found, before `atuin init bash`. bash-preexec is never
# stacked on ble.sh, which has its own integration. If no provider is present,
# atuin is initialized with --disable-up-arrow to degrade gracefully (no
# keybinding warning at shell startup). If both atuin and fzf are loaded, atuin
# keeps Ctrl-R: fzf.bash, loaded later, leaves it alone (fzf 0.66+).

if _myflec_has atuin && [[ $- == *i* ]]; then
    # Source bash-preexec unless a preexec provider is already loaded.
    if [ -z "${BLE_VERSION:-}${bash_preexec_imported:-}${__bp_imported:-}" ]; then
        for _atuin_bp in \
            "$HOME/.bash-preexec.sh" \
            /usr/share/bash-preexec/bash-preexec.sh; do
            if [ -r "$_atuin_bp" ]; then
                # shellcheck source=/dev/null
                source "$_atuin_bp"
                break
            fi
        done
        unset _atuin_bp
    fi

    if [ -n "${BLE_VERSION:-}${bash_preexec_imported:-}${__bp_imported:-}" ]; then
        # preexec provider available: full integration (Ctrl-R + up-arrow).
        eval "$(atuin init bash)"
    else
        # No preexec provider: disable up-arrow to avoid startup warning.
        # Ctrl-R search remains functional.
        eval "$(atuin init bash --disable-up-arrow)"
    fi
fi
