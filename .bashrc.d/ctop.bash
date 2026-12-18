# ~/.bashrc.d/ctop.bash
# ctop - top-like monitor for containers
# https://github.com/bcicen/ctop
#
# Prefer the native binary when available.
# Falls back to a container run (zero-install, docker or podman) that
# reaches the engine through its API socket. Podman serves it once enabled:
#   systemctl --user enable --now podman.socket

_myflec_docker_fallback ctop quay.io/vektorlab/ctop:0.7.7 --socket -t
