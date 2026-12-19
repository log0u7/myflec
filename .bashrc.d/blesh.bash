# ~/.bashrc.d/blesh.bash
# ble.sh - Bash Line Editor: syntax highlighting, autosuggestions, menus
# https://github.com/akinomyoga/ble.sh
#
# Purpose: replace readline with ble.sh in interactive shells, when it is
# installed. MyFlec never downloads it.
#
# Usage: install the ble.sh build README pins (Tools), then open a new
# shell. Its own settings go in ~/.blerc. Turn it off: myflec disable blesh
#
# Internals: the loader sources this module right after the core modules,
# before the other tool modules: atuin, the fzf bindings and starship find
# ble.sh there and use its hooks. --attach=prompt: ble.sh takes over the
# line editor at the first prompt, once the loader and the rest of
# ~/.bashrc are done. A ble.sh already loaded (BLE_VERSION: a reload, or
# your own bashrc) is left as is. ble.sh needs a terminal: a shell run with
# -c, without a tty or in a dumb terminal (Emacs shell-mode) keeps
# readline. First found: make install (XDG data dir) or ble.sh --install
# ~/.local/share, mise (github:akinomyoga/ble.sh, the last version by name:
# nightly), make install PREFIX=/usr/local, a distro package (Debian, Arch).

if [[ $- == *i* && -t 0 && -t 1 && ${TERM:-dumb} != dumb &&
    -z ${BASH_EXECUTION_STRING+set} && -z ${BLE_VERSION-} ]]; then
    _myflec_blesh_mise=("${MISE_DATA_DIR:-${XDG_DATA_HOME:-$HOME/.local/share}/mise}"/installs/github-akinomyoga-ble-sh/*/ble.sh)
    for _myflec_blesh in \
        "${XDG_DATA_HOME:-$HOME/.local/share}/blesh/ble.sh" \
        "$HOME/.local/share/blesh/ble.sh" \
        "${_myflec_blesh_mise[-1]}" \
        /usr/local/share/blesh/ble.sh \
        /usr/share/blesh/ble.sh; do
        if [ -r "$_myflec_blesh" ]; then
            # shellcheck source=/dev/null
            source -- "$_myflec_blesh" --attach=prompt
            break
        fi
    done
    unset _myflec_blesh _myflec_blesh_mise
fi
