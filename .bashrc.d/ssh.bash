# ~/.bashrc.d/ssh.bash

# SSH agent: myflec only wires the shell env. The agent lifecycle belongs
# to the host:
#   - SSH_AUTH_SOCK already exported (GUI keyring, WSL agent, platform
#     unit): keep it, nothing to do here.
#   - systemd user session: point shells at the fixed socket; the agent
#     itself is a user unit (one-time install, see SSH.md).
#   - keychain installed: let it start or reattach the agent (idempotent,
#     pidfiles under ~/.keychain); no keys passed here, load them with
#     fSshAdd on demand.
#   - none of the above (no systemd, no keychain): GUI keyring on a
#     desktop host, or install keychain on a headless one.
if [ -z "${SSH_AUTH_SOCK:-}" ] && [ -n "${XDG_RUNTIME_DIR:-}" ] && \
    [ -S "$XDG_RUNTIME_DIR/ssh-agent.socket" ]; then
    export SSH_AUTH_SOCK="$XDG_RUNTIME_DIR/ssh-agent.socket"
elif _myflec_has keychain; then
    # --nogui: the spelling every keychain accepts (2.x only knows it, 3.x
    # keeps it as an alias of --no-gui)
    eval "$(keychain --eval --nogui --quiet)"
fi

# Resolve the agent wiring the cascade picks: read-only, no side effects
# (myflec status reuses it). Echoes one of:
#   "platform agent (SSH_AUTH_SOCK kept)" | "systemd socket" |
#   "keychain" | "none"
_myflec_ssh_agent_state() {
    if [ -n "${SSH_AUTH_SOCK:-}" ]; then
        echo "platform agent (SSH_AUTH_SOCK kept)"
    elif [ -n "${XDG_RUNTIME_DIR:-}" ] && \
        [ -S "$XDG_RUNTIME_DIR/ssh-agent.socket" ]; then
        echo "systemd socket"
    elif _myflec_has keychain; then
        echo "keychain"
    else
        echo "none"
    fi
}

# ssh-add
fSshAdd(){
    [[ -n "$*" ]] && ssh-add ~/.ssh/"$*";
}

# ssh-keygen: an ed25519 keypair per email, named <domain>_<user>_<type>
# (see the key naming convention in SSH.md); --rsa adds the legacy rsa4096
# pair for servers that cannot do ed25519. An existing key is never
# overwritten.
fSshKeygen(){
    local types="ed25519"
    if [ "${1:-}" = "--rsa" ]; then
        types="ed25519 rsa4096"
        shift
    fi
    if [[ -z "$*" ]]; then
        echo "Usage: fSshKeygen [--rsa] <email>" >&2
        return 1
    fi
    local email="$*" user domain type key
    if [[ ! $email =~ ^[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}$ ]]; then
        echo "$email is not a valid email" >&2
        return 1
    fi
    user=${email%@*}
    domain=${email#*@}
    # A fresh account has no ~/.ssh yet: ssh-keygen -f would fail
    mkdir -p "$HOME/.ssh" && chmod 700 "$HOME/.ssh" || return
    for type in $types; do
        key="${domain}_${user}_${type}"
        if [ -f "$HOME/.ssh/$key" ]; then
            echo "$key keypair already exists"
        elif [ "$type" = rsa4096 ]; then
            ssh-keygen -q -t rsa -b 4096 -a 100 -C "$email" -f "$HOME/.ssh/$key" || return
        else
            ssh-keygen -q -t ed25519 -a 100 -C "$email" -f "$HOME/.ssh/$key" || return
        fi
    done
}

# Aliases
alias sshadd=fSshAdd
alias sshkg=fSshKeygen
