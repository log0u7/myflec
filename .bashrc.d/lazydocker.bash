# ~/.bashrc.d/lazydocker.bash
# lazydocker - terminal UI for containers, images and compose projects
# https://github.com/jesseduffield/lazydocker
#
# Prefer the native binary when available.
# Falls back to a container run (zero-install, docker or podman) that
# reaches the engine through its API socket. Podman serves it once enabled:
#   systemctl --user enable --now podman.socket
# The config persists in ${XDG_CONFIG_HOME:-~/.config}/lazydocker, owned
# by you: the container runs as the caller.

_myflec_docker_fallback lazydocker docker.io/lazyteam/lazydocker --socket \
    --config /.config/jesseduffield/lazydocker -t
