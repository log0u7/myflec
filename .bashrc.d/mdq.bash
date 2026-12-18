# ~/.bashrc.d/mdq.bash
# mdq - jq for Markdown: query/filter markdown sections by selectors
# https://github.com/yshavit/mdq
#
# Prefer the native binary when available (install: cargo install mdq).
# Falls back to a container run (zero-install, docker or podman) when not installed.
# Supports pipes: cat file.md | mdq '# usage'
# Limitation (container fallback): only files in the current directory ($PWD) are accessible.

# yshavit/mdq tags carry no v (0.10.0). Its image starts ./mdq, relative to
# its working directory /, which -w /work moves: the entrypoint is absolute.
if _myflec_docker_fallback mdq docker.io/yshavit/mdq:0.10.0 --entrypoint /mdq; then
    alias md-query='mdq'
fi
