# ~/.bashrc.d/yq.bash
# yq - portable command-line YAML/JSON processor
# https://github.com/mikefarah/yq
#
# Prefer the native binary (installed via mise) when available.
# Falls back to a container run (zero-install, docker or podman) when not installed.
# Supports pipes (echo '...' | yq ...) and files in $PWD.

_myflec_docker_fallback yq docker.io/mikefarah/yq:4
