# ~/.bashrc.d/dive.bash
# dive - explore the layers of a container image
# https://github.com/wagoodman/dive
#
# Prefer the native binary when available.
# Falls back to a container run (zero-install, docker or podman) that
# reaches the engine through its API socket. Podman serves it once enabled:
#   systemctl --user enable --now podman.socket

_myflec_docker_fallback dive docker.io/wagoodman/dive --socket -t
