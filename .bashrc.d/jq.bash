# ~/.bashrc.d/jq.bash
# jq - lightweight and flexible command-line JSON processor
# https://jqlang.github.io/jq/
#
# Prefer the native binary (installed via mise) when available.
# Falls back to a container run (zero-install, docker or podman) when not installed.
# Supports pipes (echo '...' | jq ...) and files in $PWD.

_myflec_docker_fallback jq ghcr.io/jqlang/jq:1.7.1
