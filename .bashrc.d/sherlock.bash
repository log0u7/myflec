# ~/.bashrc.d/sherlock.bash
# sherlock - find a username across social networks
# https://github.com/sherlock-project/sherlock
#
# Prefer the native binary when available.
# Falls back to a container run (zero-install, docker or podman) as the
# caller: the result files (<user>.txt) land in the current directory.

_myflec_docker_fallback sherlock docker.io/sherlock/sherlock -t
