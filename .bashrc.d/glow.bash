# ~/.bashrc.d/glow.bash
# glow - render markdown in the terminal
# https://github.com/charmbracelet/glow
#
# Prefer the native binary (installed via mise) when available.
# Falls back to a container run (zero-install, docker or podman) when not installed.
# Limitation (container fallback): only files in the current directory ($PWD) are accessible.

# charmcli/glow publishes minor tags (v3.1), no major one (no v3)
if _myflec_docker_fallback glow docker.io/charmcli/glow:v3.1; then
	alias md='glow'
fi
