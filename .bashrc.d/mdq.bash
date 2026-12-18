# ~/.bashrc.d/mdq.bash
# mdq - jq for Markdown: query/filter markdown sections by selectors
# https://github.com/yshavit/mdq
#
# Prefer the native binary when available (install: cargo install mdq).
# Falls back to a container run (zero-install, docker or podman) when not installed.
# Supports pipes: cat file.md | mdq '# usage'
# Limitation (container fallback): only files in the current directory ($PWD) are accessible.

if _myflec_docker_fallback mdq docker.io/yshavit/mdq:v0.10.0; then
    alias md-query='mdq'
fi
