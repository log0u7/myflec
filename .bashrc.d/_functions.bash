# ~/.bashrc.d/_functions.bash

# Helper export variable and add to PATH without duplicates
setup_tool_path() {
    local var_name="$1"
    local var_value="$2"
    local bin_subpath="${3:-""}"  # Optional, e.g., "/bin"

    # Export the variable
    export "$var_name"="$var_value"

    # Add to PATH without duplicates
    local full_path="$var_value$bin_subpath"
    case ":$PATH:" in
        *":$full_path:"*) ;;
        *) export PATH="$full_path:$PATH" ;;
    esac
}

# Zero-install fallback: when <tool> has no native binary, alias it to a
# container run of <image>, fully qualified (docker.io/...) so that podman
# never prompts for a registry:
#   _myflec_docker_fallback <tool> <image> [--socket] [--config <dir>] [<option>...]
# Engine: MYFLEC_CONTAINER_ENGINE (docker or podman) when set, else docker
# when installed, else podman. The container runs as the caller, so the
# files it writes stay yours: docker --user, rootless podman
# --userns=keep-id (and no SELinux label, which would block the mounts).
# $PWD is mounted on /work (pipes work too), unless:
#   --socket        the tool drives the engine (ctop, dive): its API socket
#                   goes on /var/run/docker.sock instead. Podman's is the
#                   user socket, checked at each run (_myflec_podman_socket)
#   --config <dir>  state kept in ${XDG_CONFIG_HOME:-~/.config}/<tool>,
#                   mounted on <dir>, created on first run
#   <option>        passed to the run as is (-t: a terminal UI)
# Returns 0 when the tool is usable (native or container), 1 otherwise.
# The expressions in single quotes expand when the alias runs.
# shellcheck disable=SC2016
_myflec_docker_fallback() {
    local tool="$1" image="$2" engine="${MYFLEC_CONTAINER_ENGINE:-}"
    local socket="" config="" opts="" user="" pre="" sock=/var/run/docker.sock
    local cfg='"${XDG_CONFIG_HOME:-$HOME/.config}/'"$tool"'"'
    shift 2
    _myflec_has "$tool" && return 0
    if [ -z "$engine" ]; then
        engine=podman
        _myflec_has docker && engine=docker
    fi
    case "$engine" in
    docker | podman) _myflec_has "$engine" || return 1 ;;
    *) return 1 ;;
    esac
    while [ $# -gt 0 ]; do
        case "$1" in
        --socket) socket=1 ;;
        --config) config="${2:-}" && shift ;;
        *) opts="$opts $1" ;;
        esac
        shift
    done

    if [ "$engine" = podman ]; then
        user='--userns=keep-id --security-opt label=disable'
    elif [ -z "$socket" ] || [ -n "$config" ]; then
        user='--user "$(id -u):$(id -g)"'
        # a caller outside the socket's group reaches it through --group-add
        [ -n "$socket" ] && user="$user --group-add \"\$(stat -c %g $sock)\""
    fi # else docker's root: it reaches the socket, and writes no host file

    if [ -z "$socket" ]; then
        opts=' -e HOME=/tmp -v "$PWD":/work -w /work'"$opts"
    else
        if [ "$engine" = podman ]; then
            printf -v sock '%q' "${XDG_RUNTIME_DIR:-/run/user/$EUID}/podman/podman.sock"
            pre="_myflec_podman_socket $tool $sock && "
        fi
        opts="$opts -v $sock:/var/run/docker.sock"
    fi
    if [ -n "$config" ]; then
        pre="${pre}mkdir -p $cfg && "
        opts="$opts -v $cfg:$config"
    fi
    # shellcheck disable=SC2139 # expand tool/image now, $PWD at call time
    alias "$tool=$pre$engine run --rm -i${user:+ $user}$opts $image"
}

# Run-time check of the podman API socket a container tool needs (see
# _myflec_docker_fallback --socket): it exists once podman.socket is on.
_myflec_podman_socket() {
    [ -S "$2" ] && return 0
    printf '%s: no podman socket at %s\n' "$1" "$2" >&2
    printf 'Enable it once: systemctl --user enable --now podman.socket\n' >&2
    return 1
}

# Source the completion script that "<tool> <args...>" prints, from a
# cache: running the tool at every shell start is slow (npm: ~100 ms, gh
# and glab: ~40 ms each). The cache, under ~/.cache/myflec/completions,
# is rebuilt when the tool resolves to another binary or a newer one;
# a failed run caches nothing. Delete the directory to force a rebuild.
_myflec_completion() {
    local _tool="$1" _bin _cache _line=""
    shift
    _bin="$(type -P "$_tool")" || return 0
    _cache="${XDG_CACHE_HOME:-$HOME/.cache}/myflec/completions/$_tool.bash"
    [ -r "$_cache" ] && IFS= read -r _line <"$_cache"
    if [ "$_line" != "# $_bin" ] || [ "$_bin" -nt "$_cache" ]; then
        mkdir -p "${_cache%/*}" || return 0
        if { printf '# %s\n' "$_bin" && "$_bin" "$@" 2>/dev/null; } >"$_cache.$$"; then
            mv -f "$_cache.$$" "$_cache"
        else
            rm -f "$_cache.$$"
            return 0
        fi
    fi
    # shellcheck source=/dev/null
    . "$_cache"
}

# Make and CD dir.
fMkcd() {
    mkdir -p "$1" && cd "$1" || return
}

# Quick file extraction (compound .tar.* suffixes before the single ones)
fExtract() {
    if [ -f "$1" ]; then
        case "$1" in
            *.tar.bz2) tar xjf "$1" ;;
            *.tar.gz) tar xzf "$1" ;;
            *.tar.xz | *.txz) tar xJf "$1" ;;
            *.tar.zst | *.tzst) tar --zstd -xf "$1" ;;
            *.bz2) bunzip2 "$1" ;;
            *.rar) unrar x "$1" ;;
            *.gz) gunzip "$1" ;;
            *.xz) unxz "$1" ;;
            *.zst) unzstd "$1" ;;
            *.tar) tar xf "$1" ;;
            *.tbz2) tar xjf "$1" ;;
            *.tgz) tar xzf "$1" ;;
            *.zip) unzip "$1" ;;
            *.Z) uncompress "$1" ;;
            *.7z) 7z x "$1" ;;
            *)
                echo "Unsupported format: $1" >&2
                return 1
                ;;
        esac
    else
        echo "$1 is not a valid file" >&2
        return 1
    fi
}

# GPG Symetric Cipher
fSimpleGpgFileCipher(){
  local vFile
  for vFile in "$@"; do
    [[ -s "$vFile" ]] && gpg -c "$vFile"
  done
}

# GPG Uncipher
fSimpleGpgFileUncipher(){
  local vFile
  for vFile in "$@"; do
    [[ -s "$vFile" ]] && gpg "$vFile"
  done
}

# calc w/ bc
fCalc()
{
    if [[ -z "$*" ]]; then bc -q; else bc <<< "$*"; fi
}

# Host names and aliases of the SSH config (~/.ssh/config and config.d)
# matching a pattern: every name of a "Host a b c" line, and HostName values
fSearchHosts()
{
    if [[ -z "$*" ]]; then return 1; fi
    local f
    for f in ~/.ssh/config ~/.ssh/config.d/*; do
        [ -f "$f" ] || continue
        grep -iE '^[[:space:]]*host(name)?[[:space:]]' "$f"
    done | awk '{ for (i = 2; i <= NF; i++) print $i }' | grep -i -- "$*" | sort -u
}

