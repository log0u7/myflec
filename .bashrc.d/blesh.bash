# ~/.bashrc.d/blesh.bash
# ble.sh - Bash Line Editor: syntax highlighting, autosuggestions, menus
# https://github.com/akinomyoga/ble.sh
#
# Purpose: replace readline with ble.sh in interactive shells, when it is
# installed. MyFlec never downloads it.
#
# Usage: install the ble.sh build MyFlec is tested with (README, Tools),
# checked by its SHA256, into ~/.local/share/blesh, then open a new shell:
#   (cd "$(mktemp -d)" && curl -fsSLo ble.tar.xz https://github.com/akinomyoga/ble.sh/releases/download/nightly/ble-nightly-20261031%2B1529427.tar.xz && echo "d80197ac0733872d1795134df8cd252d07f49813996312da0e40827e9abc451c  ble.tar.xz" | sha256sum -c - && tar -xJf ble.tar.xz --strip-components=1 && bash ble.sh --install ~/.local/share)
# Nothing to add to ~/.bashrc. Its own settings go in ~/.blerc: the first
# shell that loads ble.sh without one writes it from blerc.default (next to
# this module), then it is yours to edit, never replaced. Turn it
# off: myflec disable blesh; remove it: rm -rf ~/.local/share/blesh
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
            # No ble.sh settings yet (~/.blerc, or ~/.config/blesh/init.sh,
            # the two files ble.sh reads): start ~/.blerc from blerc.default,
            # shipped next to this module. Written once, never over a file:
            # noclobber makes the creation fail if one appears meanwhile.
            _myflec_blesh_rc="${BASH_SOURCE[0]%/*}/blerc.default"
            if [ ! -e "$HOME/.blerc" ] && [ ! -e "${XDG_CONFIG_HOME:-$HOME/.config}/blesh/init.sh" ] &&
                [ -r "$_myflec_blesh_rc" ] &&
                (set -C && printf '%s\n' "$(<"$_myflec_blesh_rc")" >"$HOME/.blerc") 2>/dev/null; then
                echo "myflec: ~/.blerc created from ~/.bashrc.d/blerc.default (ble.sh settings, yours to edit)." >&2
            fi
            # shellcheck source=/dev/null
            source -- "$_myflec_blesh" --attach=prompt
            break
        fi
    done
    unset _myflec_blesh _myflec_blesh_mise _myflec_blesh_rc
fi
