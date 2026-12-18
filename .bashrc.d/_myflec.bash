# ~/.bashrc.d/_myflec.bash
# myflec - single entry point: modules, deploy, update, backup and restore.
#
# Purpose: verify that all MyFlec modules are present, reload them without
# opening a new shell, deploy the repo to $HOME safely, and version the live
# configuration in a git bare repo (~/.dotfiles), all through one command.
#
# Usage:
#   myflec                          -> show help
#   myflec status [--modules]       -> state summary (--modules: the loaded modules)
#   myflec reload [--full]          -> re-source modules (--full: the whole loader)
#   myflec enable|disable <module>... -> load or skip tool modules (kept on disk)
#   myflec deploy [-C repo] [--yes] -> install into $HOME (dry run, confirm, backup, checks)
#   myflec update [-C repo] [--yes] -> update ~/.bashrc.d, keeping local changes
#   myflec uninstall [-C repo] [--yes] -> remove MyFlec (dry run, confirm, backup)
#   (deploy/update fetch MyFlec online by default; -C or MYFLEC_REPO: local clone)
#   myflec init <url> [<url>...]    -> create the backup repo (first URL = origin)
#   myflec add <path>...            -> start tracking files in the backup
#   myflec rm <path>...             -> stop tracking files (kept on disk)
#   myflec submodule add <url> <path> -> track an embedded git repo
#   myflec submodule update         -> init and update embedded repos
#   myflec backup [message]         -> add -u, commit, push to every remote
#   myflec restore <url>            -> restore live state (and submodules)
#   myflec sync                     -> pull --rebase the backup repo
#   myflec changes                  -> short status of tracked files
#   myflec files                    -> list tracked files
#   myflec remote [add|rm <url>]    -> list, add or remove push targets
#   myflec keys-backup [message]    -> seal ~/.ssh in an age archive, commit, push
#   myflec keys-restore <archive>   -> decrypt a keys archive into $HOME
#   myflec help                     -> show help
#
# Internals:
#   Core module (_*.bash), loads after _functions.bash, before _shopts.bash.
#   The alias myflec=fMyflec lives in _aliases.bash and resolves at call time.
#   deploy uses the repo myflec.exclude.lst rules; deploy and update read a
#   git repo: the online cache ~/.cache/myflec/repo or a local clone. The backup commands delegate
#   to the _dotfiles.bash toolbox, whose dotfiles-* functions stay available
#   for compatibility. 'myflec backup --init' is kept as an alias of 'init'.

fMyflec() {
	local _cmd="${1:-help}"
	local _dir="${MYFLEC_DIR:-$HOME/.bashrc.d}"

	case "$_cmd" in
	status)
		case "${2:-}" in
		"" | --modules) _myflec_status "$_dir" "${2:-}" ;;
		*) _myflec_need 0 1 "status [--modules]" ;;
		esac
		;;
	reload)
		case "${2:-}" in
		"") _myflec_reload "$_dir" ;;
		--full) _myflec_reload_full "$_dir" ;;
		*) _myflec_need 0 1 "reload [--full]" ;;
		esac
		;;
	enable | disable)
		shift
		_myflec_toggle "$_cmd" "$_dir" "$@"
		;;
	deploy)
		shift
		_myflec_deploy "$@"
		;;
	update)
		shift
		_myflec_update "$@"
		;;
	uninstall)
		shift
		_myflec_uninstall "$@"
		;;
	init)
		shift
		dotfiles-init "$@"
		;;
	add)
		shift
		_myflec_add "$@"
		;;
	rm)
		shift
		_myflec_rm "$@"
		;;
	submodule)
		shift
		_myflec_submodule "$@"
		;;
	backup)
		shift
		_myflec_backup "$@"
		;;
	restore)
		shift
		_myflec_restore "$@"
		;;
	sync)
		dotfiles-sync
		;;
	changes)
		dotfiles-status
		;;
	files)
		dotfiles-list
		;;
	remote)
		shift
		_myflec_remote "$@"
		;;
	keys-backup)
		shift
		_keysbackup_run "$@"
		;;
	keys-restore)
		shift
		_keysbackup_extract "$@"
		;;
	help | --help | -h | "")
		_myflec_help
		;;
	*)
		echo "myflec: unknown subcommand '$_cmd'" >&2
		echo "Run 'myflec help' for usage." >&2
		return 1
		;;
	esac
}

_myflec_help() {
	cat <<'EOF'
Usage: myflec <command>

Modules:
  status [--modules]      State summary; add the loaded modules list
  reload [--full]         Re-source modules (--full: the whole loader)
  enable <module>...      Load tool modules again (undo disable)
  disable <module>...     Stop loading tool modules: their files stay, and
                          update keeps them current (list: ~/.config/myflec/disabled)

Install and update (MyFlec -> $HOME, online by default):
  deploy [-C repo] [--yes]
                          Install everything: dry run, confirm, backup, checks
  update [-C repo] [--yes]
                          Update ~/.bashrc.d only; files you changed are kept
                          (new version: <file>.myflec-new)
                          -C <clone> or MYFLEC_REPO: use a local clone
  uninstall [-C repo] [--yes]
                          Remove MyFlec: the loader hook, the files it
                          shipped, its cache and state; your own modules
                          stay. Dry run, confirm, backup of all it removes

Backup ($HOME <-> git, bare repo at ~/.dotfiles):
  init <url> [<url>...]   Create the backup repo (extra URLs = push targets)
  add <path>...           Start tracking files
  rm <path>...            Stop tracking files (they stay on disk)
  submodule add <url> <path>
                          Track an embedded git repo (e.g. a project in $HOME)
  submodule update        Init and update embedded repos
  backup [message]        Commit tracked changes and push to every remote
  restore <url>           Clone a backup repo into $HOME (with submodules)
  sync                    Pull (rebase) the latest backup
  changes                 Short status of tracked files
  files                   List tracked files
  remote                  List remotes and push targets
  remote add <url>        Add a push target
  remote rm <url>         Remove a push target

SSH keys (age-encrypted archive of ~/.ssh):
  keys-backup [message]   Seal ~/.ssh in a dated age archive, then commit
                          and push it like 'myflec backup'. Needs
                          KEYSBACKUP_RECIPIENT in the config file (see
                          keys-backup.conf.example). The age private key
                          must never be committed: keep a copy outside
                          the machine it protects.
  keys-restore <archive> [--force]
                          Decrypt and extract a keys archive into $HOME
                          (existing files kept without --force)

  help                    Show this help

Notes:
  - 'dot' is plain git on the backup repo, for anything else (log, diff).
  - deploy never transfers the identity templates (.ssh/, .gitconfig,
    .gitconfig.d): they stay in myflec.exclude.lst.
  - Use 'myflec reload --full' after changing the loader or _myflec.bash.
  - New shells tell you when an update is available (checked in the
    background once a day); MYFLEC_NO_UPDATE_CHECK=1 turns it off.
EOF
}

# Show a path under $HOME as ~/...
_myflec_tilde() {
	# shellcheck disable=SC2088 # a literal ~ for display
	case "$1" in
	"$HOME"/*) printf '~/%s\n' "${1#"$HOME"/}" ;;
	*) printf '%s\n' "$1" ;;
	esac
}

# Pluralize a count: "1 core" / "7 cores". Third arg = irregular plural.
_myflec_plural() {
	local _n="$1" _one="$2" _many="${3:-${2}s}"
	if [ "$_n" -eq 1 ]; then
		echo "$_n $_one"
	else
		echo "$_n $_many"
	fi
}

_myflec_status() {
	local _dir="$1" _show_modules="${2:-}"
	local _f _name _kind _core=0 _tools=0
	local _total_aliases=${#_MYFLEC_ALIASES[@]}

	# update: the installed commit vs the background update check
	local _state_dir="${XDG_STATE_HOME:-$HOME/.local/state}/myflec"
	local _base="" _update="up to date"
	[ -r "$_state_dir/deployed" ] && _base="$(<"$_state_dir/deployed")"
	if [ -n "$_base" ] && [ -r "$_state_dir/update-check" ]; then
		local _b _h _n
		read -r _b _h _n <"$_state_dir/update-check" 2>/dev/null || true
		if [ "${_b:-}" = "$_base" ] && [ "${_n:-0}" -gt 0 ] 2>/dev/null; then
			_update="$_n change(s) available, run: myflec update"
		fi
	fi

	# agent: the cascade resolution (ssh.bash)
	local _agent="none"
	declare -F _myflec_ssh_agent_state >/dev/null && _agent="$(_myflec_ssh_agent_state)"

	# dotfiles: the bare backup repo state, through _dot_git (a bare repo
	# has no work tree of its own: plain git status cannot see changes)
	local _dot_state="not initialized"
	if declare -F _dot_git >/dev/null && [ -d "$_DOTFILES_DIR" ]; then
		local _targets _clean="clean"
		_targets=$(_dot_git remote -v 2>/dev/null | grep -c ' (push)$')
		[ -n "$(_dot_git status --porcelain 2>/dev/null)" ] && _clean="dirty"
		_dot_state="$(_myflec_tilde "$_DOTFILES_DIR") ($(_myflec_plural "$_targets" "push target"), $_clean)"
	fi

	# keysbackup: the archive state via the module own config loader
	local _kb="unconfigured"
	if declare -F _keysbackup_load_config >/dev/null; then
		_keysbackup_load_config
		# shellcheck disable=SC2154 # _keysbackup_* set by _keysbackup_load_config
		if [ -n "${_keysbackup_recipient:-}" ]; then
			# The archives sort by name (ssh-keys-YYYYMMDD.tar.gz.age), and the
			# date comes from the name: after a restore (a checkout), every
			# file has the checkout time. The file time is the fallback only.
			local -a _arch=()
			local _last _date
			[ -d "$_keysbackup_dest" ] && _arch=("$_keysbackup_dest"/*.age)
			if [ -e "${_arch[0]:-}" ]; then
				_last="${_arch[${#_arch[@]} - 1]}"
				_date="${_last##*/ssh-keys-}"
				_date="${_date%%.*}"
				if [[ $_date =~ ^[0-9]{8}$ ]]; then
					_date="${_date:0:4}-${_date:4:2}-${_date:6:2}"
				else
					_date="$(date -r "$_last" +%Y-%m-%d)"
				fi
				_kb="$(_myflec_plural "${#_arch[@]}" archive) (last $_date)"
			else
				_kb="ready (no archive yet)"
			fi
		fi
	fi

	# counts
	while IFS= read -r _f; do
		_name="$(basename "$_f" .bash)"
		case "$_name" in
		_*) _core=$((_core + 1)) ;;
		*) _tools=$((_tools + 1)) ;;
		esac
	done < <(_myflec_modules "$_dir")
	local _disabled=0
	while IFS= read -r _f; do
		_disabled=$((_disabled + 1))
	done < <(_myflec_modules "$_dir" --disabled)

	# version: the installed commit described by the online cache, else by
	# the local clone (the cache HEAD may be newer than what is installed)
	local _version="" _src
	if [ -n "$_base" ]; then
		for _src in "${XDG_CACHE_HOME:-$HOME/.cache}/myflec/repo" "${MYFLEC_REPO:-}"; do
			if [ -n "$_src" ] && [ -d "$_src" ]; then
				_version=$(git -C "$_src" describe --tags "$_base" 2>/dev/null) && break
			fi
		done
	fi
	echo "MyFlec ${_version:+$_version }($(_myflec_tilde "$_dir"))"
	echo ""
	printf "%-16s%s\n" "update" "$_update"
	local _off_note=""
	if [ "$_disabled" -gt 0 ]; then _off_note=", $_disabled disabled"; fi
	printf "%-16s%s (%s, %s%s)\n" "modules" "$((_core + _tools))" \
		"$(_myflec_plural "$_core" core)" "$(_myflec_plural "$_tools" tool)" "$_off_note"
	printf "%-16s%s defined\n" "aliases" "$_total_aliases"
	printf "%-16s%s\n" "agent" "$_agent"
	printf "%-16s%s\n" "dotfiles" "$_dot_state"
	printf "%-16s%s\n" "keysbackup" "$_kb"

	if [ -n "$_show_modules" ]; then
		echo ""
		while IFS= read -r _f; do
			_name="$(basename "$_f" .bash)"
			case "$_name" in
			_*) _kind=core ;;
			*) _kind=tool ;;
			esac
			printf "%s  %s\n" "$_kind" "${_name#_}"
		done < <(_myflec_modules "$_dir")
		while IFS= read -r _f; do
			printf "tool  %s (disabled)\n" "$(basename "$_f" .bash)"
		done < <(_myflec_modules "$_dir" --disabled)
	fi
}

# myflec enable|disable <module>...: the loader skips the tool modules
# listed in ${XDG_CONFIG_HOME:-~/.config}/myflec/disabled, one name per
# line (# comments allowed, see _myflec_disabled_path). Their files stay in
# ~/.bashrc.d and myflec update keeps them current; core modules (_*.bash)
# always load. A wrong name changes nothing.
_myflec_toggle() {
	local _action="$1" _dir="$2" _m _name _list _line _key
	shift 2
	if [ $# -eq 0 ]; then
		echo "Usage: myflec $_action <module>..." >&2
		return 1
	fi
	local -a _names=() _done=() _skip=()
	for _m in "$@"; do
		_name="${_m%.bash}"
		case "$_name" in
		"" | */* | _*)
			echo "myflec $_action: '$_m' is not a tool module (core modules always load)." >&2
			return 1
			;;
		esac
		if [ -e "$_dir/_$_name.bash" ]; then
			echo "myflec $_action: $_name is a core module: it always loads." >&2
			return 1
		fi
		if [ ! -e "$_dir/$_name.bash" ]; then
			echo "myflec $_action: no module '$_name' in $(_myflec_tilde "$_dir")." >&2
			return 1
		fi
		_names+=("$_name")
	done

	_myflec_disabled_path _list
	local -A _is_off=()
	if [ -r "$_list" ]; then
		while IFS= read -r _line || [ -n "$_line" ]; do
			_key="${_line%%#*}"
			_key="${_key//[[:space:]]/}"
			if [ -n "$_key" ]; then _is_off[$_key]=1; fi
		done <"$_list"
	fi

	if [ "$_action" = disable ]; then
		mkdir -p "${_list%/*}" || return 1
		# a list edited by hand may lack its final newline
		if [ -s "$_list" ] && [ -n "$(tail -c 1 "$_list")" ]; then
			echo >>"$_list" || return 1
		fi
		for _name in "${_names[@]}"; do
			if [ -n "${_is_off[$_name]:-}" ]; then
				_skip+=("$_name")
				continue
			fi
			printf '%s\n' "$_name" >>"$_list" || return 1
			_is_off[$_name]=1
			_done+=("$_name")
		done
		if [ ${#_done[@]} -gt 0 ]; then
			echo "Disabled: ${_done[*]}. New shells skip it; 'myflec reload' drops its aliases here."
		fi
		if [ ${#_skip[@]} -gt 0 ]; then echo "Already disabled: ${_skip[*]}."; fi
		return 0
	fi

	local -A _to_enable=()
	for _name in "${_names[@]}"; do
		if [ -n "${_is_off[$_name]:-}" ]; then
			_to_enable[$_name]=1
			_done+=("$_name")
		else
			_skip+=("$_name")
		fi
	done
	if [ ${#_done[@]} -gt 0 ]; then
		# every other line stays, comments included
		local _tmp
		_tmp="$(mktemp "$_list.XXXXXX")" || return 1
		while IFS= read -r _line || [ -n "$_line" ]; do
			_key="${_line%%#*}"
			_key="${_key//[[:space:]]/}"
			if [ -n "$_key" ] && [ -n "${_to_enable[$_key]:-}" ]; then continue; fi
			printf '%s\n' "$_line"
		done <"$_list" >"$_tmp" || {
			rm -f "$_tmp"
			return 1
		}
		mv "$_tmp" "$_list" || return 1
		echo "Enabled: ${_done[*]}. Run 'myflec reload' to load it in this shell."
	fi
	if [ ${#_skip[@]} -gt 0 ]; then echo "Not disabled: ${_skip[*]}."; fi
	return 0
}
# Alias bookkeeping for reload. $1: the alias table ("alias name='value'"
# lines, as 'alias -p' prints them) taken before the modules ran. The
# aliases new or changed since then are MyFlec's (_MYFLEC_ALIASES); the
# definitions they replaced are kept in _MYFLEC_ALIASES_SHADOWED.
_myflec_track_aliases() {
	local _line _name
	local -a _before _changed
	local -A _was=()
	mapfile -t _before <<<"$1"
	for _line in "${_before[@]}"; do
		[ -n "$_line" ] || continue
		_name="${_line#alias }"
		_was["${_name%%=*}"]="$_line"
	done
	mapfile -t _changed < <(alias -p | command grep -vxF -f <(printf '%s\n' "${_before[@]}"))
	_MYFLEC_ALIASES=() _MYFLEC_ALIASES_SHADOWED=()
	for _line in "${_changed[@]}"; do
		_name="${_line#alias }"
		_name="${_name%%=*}"
		_MYFLEC_ALIASES+=("$_name")
		if [ -n "${_was[$_name]:-}" ]; then
			_MYFLEC_ALIASES_SHADOWED+=("${_was[$_name]}")
		fi
	done
}

# Unset MyFlec's aliases, then put back those they had replaced (e.g. ll
# from the stock ~/.bashrc): aliases defined outside MyFlec survive.
_myflec_unset_aliases() {
	local _a
	for _a in "${_MYFLEC_ALIASES[@]}"; do
		unalias "$_a" 2>/dev/null
	done
	for _a in "${_MYFLEC_ALIASES_SHADOWED[@]}"; do
		eval "$_a"
	done
}

_myflec_reload() {
	local _dir="$1" _f _files _before

	_myflec_unset_aliases
	_before="$(alias -p)"
	mapfile -t _files < <(_myflec_modules "$_dir")
	# third-party init code is not always nounset-safe (see the loader)
	local _nounset=""
	case $- in *u*) _nounset=1; set +u ;; esac
	for _f in "${_files[@]}"; do
		source "$_f"
	done
	if [ -n "$_nounset" ]; then set -u; fi
	_myflec_track_aliases "$_before"

	echo "MyFlec reloaded (modules only, hooks preserved)."
}

_myflec_reload_full() {
	local _dir="$1"

	_myflec_unset_aliases
	source "$_dir/loader"

	echo "MyFlec reloaded (full). Note: PROMPT_COMMAND hooks may have accumulated."
	echo "For a clean state, open a new shell."
}

# ---- source: online cache or local clone ---------------------------------
# deploy and update read MyFlec from a git repository: by default an online
# copy kept in ${XDG_CACHE_HOME:-~/.cache}/myflec/repo (bare, without file
# contents until needed), fetched from MYFLEC_URL or the public mirrors in
# turn; with -C <clone> or MYFLEC_REPO, from a local clone instead.

_MYFLEC_MIRRORS="https://github.com/log0u7/myflec.git https://gitlab.com/log0u7/myflec.git"

# Parse "[-C repo] [--yes]" for deploy/update. Sets _repo (empty: online),
# _local (1 for a local clone) and _assume_yes in the caller's scope.
_myflec_repo_args() {
	local _cmd="$1"
	shift
	_repo="" _local=0 _assume_yes=0
	while [ $# -gt 0 ]; do
		case "$1" in
		-C)
			_repo="${2:-}"
			if [ -z "$_repo" ]; then
				echo "myflec $_cmd: -C requires a repo root" >&2
				return 1
			fi
			shift
			;;
		--yes | -y)
			_assume_yes=1
			;;
		*)
			echo "myflec $_cmd: unknown argument '$1'" >&2
			return 1
			;;
		esac
		shift
	done

	_repo="${_repo:-${MYFLEC_REPO:-}}"
	[ -z "$_repo" ] && return 0
	_repo="${_repo%/}"
	_local=1
	if [ ! -f "$_repo/myflec.exclude.lst" ]; then
		echo "myflec $_cmd: no myflec.exclude.lst in '$_repo'" >&2
		echo "Pass -C <repo-root> or set MYFLEC_REPO to a myflec clone." >&2
		return 1
	fi
}

# Online mode: create or refresh the cache from the first reachable mirror,
# then point _repo at it.
_myflec_fetch() {
	local _cache="${XDG_CACHE_HOME:-$HOME/.cache}/myflec/repo" _url
	for _url in ${MYFLEC_URL:-$_MYFLEC_MIRRORS}; do
		echo "Fetching MyFlec from $_url ..."
		if [ -d "$_cache" ]; then
			git -C "$_cache" remote set-url origin "$_url" &&
				git -C "$_cache" fetch -q origin "+refs/heads/main:refs/heads/main" &&
				_repo="$_cache" && return 0
		else
			mkdir -p "${_cache%/*}" &&
				git clone -q --bare --filter=blob:none "$_url" "$_cache" &&
				git -C "$_cache" fetch -q origin "+refs/heads/main:refs/heads/main" &&
				git -C "$_cache" symbolic-ref HEAD refs/heads/main &&
				_repo="$_cache" && return 0
			rm -rf "$_cache"
		fi
	done
	echo "myflec: no mirror reachable (set MYFLEC_URL, or use -C <clone>)." >&2
	return 1
}

# Ask before a change unless --yes was given: _myflec_confirm <yes> <question>
# Reads the terminal, so it also works under "curl ... | bash".
_myflec_confirm() {
	[ "$1" -eq 1 ] && return 0
	local _answer=""
	printf "%s [y/N] " "$2"
	if [ ! -t 0 ] && { exec 3</dev/tty; } 2>/dev/null; then
		read -r _answer <&3
		exec 3<&-
	else
		read -r _answer
	fi
	case "$_answer" in
	[yY] | [yY][eE][sS]) return 0 ;;
	*) return 1 ;;
	esac
}

# Record the commit now installed: the base of the next update
_myflec_record() {
	local _state="${XDG_STATE_HOME:-$HOME/.local/state}/myflec/deployed"
	mkdir -p "${_state%/*}" && git -C "$_repo" rev-parse HEAD >"$_state"
}

# ---- deploy ---------------------------------------------------------------
# Install the whole repo (minus myflec.exclude.lst) into $HOME: dry run,
# confirmation, backup of every overwritten file, then informative checks.

_myflec_deploy() {
	local _repo _local _assume_yes
	_myflec_repo_args deploy "$@" || return 1
	if [ "$_local" -eq 0 ]; then
		_myflec_fetch || return 1
	fi

	local _stamp _backup_dir
	_stamp="$(date +%F-%H%M%S)"
	_backup_dir="${XDG_STATE_HOME:-$HOME/.local/state}/myflec-backup/$_stamp"
	local _stats _count _rc _src="$_repo" _git=0

	# Deploy the committed state only: stray files of a working tree
	# (test artefacts, local tool state) must never reach $HOME.
	if git -C "$_repo" rev-parse --git-dir >/dev/null 2>&1; then
		_git=1
		_src="$(mktemp -d)" || return 1
		if ! git -C "$_repo" archive HEAD | tar -x -C "$_src"; then
			rm -rf "$_src"
			return 1
		fi
		echo "Source: $(git -C "$_repo" log --format='%h (%cs) %s' -1)"
	fi
	# Files and their times only, never the attributes of the directories
	# written into: with -a, rsync would give $HOME, ~/.config and
	# ~/.bashrc.d the mode of the source copy (a 0700 temp dir, or a clone
	# made under umask 002). New files follow the umask.
	local -a _flags=(-rltO --exclude-from "$_src/myflec.exclude.lst")

	echo "Dry run (real target: \$HOME):"
	_stats="$(rsync -vn --stats "${_flags[@]}" "$_src/" "$HOME/")"
	_rc=$?
	echo "$_stats"
	# A failed dry run (rsync missing, unreadable target) is not "nothing
	# to deploy": stop before recording a version that was never installed.
	if [ "$_rc" -ne 0 ]; then
		echo "myflec deploy: dry run failed (rsync exit $_rc), nothing changed." >&2
		[ "$_git" -eq 1 ] && rm -rf "$_src"
		return 1
	fi
	_count="$(sed -n 's/^Number of regular files transferred: \([0-9,]*\)$/\1/p' <<<"$_stats" | tr -d ',')"
	_count="${_count:-0}"

	if [ "$_count" -eq 0 ]; then
		echo "myflec deploy: nothing to deploy."
		[ "$_git" -eq 1 ] && rm -rf "$_src" && _myflec_record
		_myflec_deploy_checks
		return 0
	fi

	if ! _myflec_confirm "$_assume_yes" "Deploy the $_count file(s) above to \$HOME (backup: $_backup_dir)?"; then
		echo "myflec deploy: aborted."
		[ "$_git" -eq 1 ] && rm -rf "$_src"
		return 1
	fi

	rsync "${_flags[@]}" --backup --backup-dir="$_backup_dir" "$_src/" "$HOME/"
	_rc=$?
	[ "$_git" -eq 1 ] && rm -rf "$_src"
	if [ "$_rc" -ne 0 ]; then
		echo "myflec deploy: rsync failed (exit $_rc)" >&2
		return "$_rc"
	fi
	[ "$_git" -eq 1 ] && _myflec_record
	echo "myflec deploy: done. Overwritten files backed up in: $_backup_dir"

	_myflec_deploy_checks
	return 0
}

# Informative checks of the identity setup (never fail the deploy)
_myflec_deploy_checks() {
	local _forge _ident _ident_ok
	for _forge in github.com gitlab.com; do
		_ident_ok=0
		# ssh -G lists several identityfile entries (defaults first, paths
		# possibly starting with a literal ~): pass as soon as ONE exists.
		while IFS= read -r _ident; do
			_ident="${_ident/#\~/$HOME}"
			[ -n "$_ident" ] && [ -f "$_ident" ] && _ident_ok=1 && break
		done < <(ssh -G "$_forge" 2>/dev/null | sed -n 's/^identityfile //p')
		if [ "$_ident_ok" -eq 1 ]; then
			echo "PASS: ssh -G $_forge"
		else
			echo "WARN: ssh -G $_forge (no existing IdentityFile)"
		fi
	done
	if [ -n "$(git config --global user.name 2>/dev/null)" ] &&
		[ -n "$(git config --global user.email 2>/dev/null)" ]; then
		echo "PASS: git identity $(git config --global user.name) <$(git config --global user.email)>"
	else
		echo "WARN: git identity missing (user.name/user.email)"
	fi
}

# ---- update ---------------------------------------------------------------
# Update the live modules (~/.bashrc.d only) from the repo, never overwriting
# a local change. A live file is "pristine" when its exact content is a
# version the repo has shipped at that path (its blob id appears in the
# path history): only pristine files are replaced or removed. Modified files
# are kept; when the repo changed them since the last update (commit recorded
# in $XDG_STATE_HOME/myflec/deployed), the new version is written next to
# them as <file>.myflec-new (not sourced by the loader). Files unknown to the
# repo (your own modules) are never touched.

# True when $2 (blob id) is a version of repo path $1 in the repo history,
# merge results included: -m shows a merge's diff against each parent (a
# merge of two changes to one file makes a version no other commit has).
# grep reads a process substitution, never a pipe: this runs in the user's
# shell, and under pipefail a grep -q leaving a pipe on its first match
# kills git (SIGPIPE), which read as "never shipped" once a path history
# outgrew the pipe buffer.
_myflec_shipped() {
	grep -q " $2 " < <(git -C "$_repo" log -m --format= --raw --no-abbrev -- "$1")
}

# Print one section of a plan (update, uninstall): a title with a count,
# then the names in columns (core modules first). Nothing when it is empty.
_myflec_update_list() {
	local _title="$1" _w=0 _cols _i=0 _n
	shift
	[ $# -eq 0 ] && return 0
	local -a _names
	mapfile -t _names < <(printf '%s\n' "$@" | LC_ALL=C sort)
	for _n in "${_names[@]}"; do
		[ ${#_n} -gt "$_w" ] && _w=${#_n}
	done
	_w=$((_w + 2))
	_cols=$(((${COLUMNS:-80} - 4) / _w))
	[ "$_cols" -lt 1 ] && _cols=1
	printf '  %s (%d)\n' "$_title" "$#"
	for _n in "${_names[@]}"; do
		[ $((_i % _cols)) -eq 0 ] && printf '    '
		_i=$((_i + 1))
		if [ $((_i % _cols)) -eq 0 ] || [ "$_i" -eq "$#" ]; then
			printf '%s\n' "$_n"
		else
			printf "%-${_w}s" "$_n"
		fi
	done
	echo ""
}

# Modified files of ~/.bashrc.d tracked by your backup repo (myflec backup)
# that are not a version shipped by the repo: your own unsaved changes.
# Shipped versions (e.g. left by a previous update) need no saving.
_myflec_update_unsaved() {
	[ -d "$_DOTFILES_DIR" ] || return 0
	local _path _out="" _base=HEAD
	# Changed since the last backup, staged (myflec add) or not, wherever
	# update runs from: diff the work tree against HEAD (the empty tree
	# before the first backup), pathspec anchored at the top ($HOME).
	_dot_git rev-parse -q --verify HEAD >/dev/null ||
		_base="$(_dot_git hash-object -t tree /dev/null)"
	while IFS= read -r _path; do
		[ -f "$HOME/$_path" ] || continue
		_myflec_shipped "$_path" "$(git hash-object "$HOME/$_path")" || _out+="${_path#.bashrc.d/} "
	done < <(_dot_git diff --name-only "$_base" -- ':/.bashrc.d' 2>/dev/null)
	printf '%s' "${_out% }"
}

_myflec_update() {
	local _repo _local _assume_yes
	_myflec_repo_args update "$@" || return 1

	local _live="$HOME/.bashrc.d"
	if [ "$_local" -eq 1 ] && [ "$(cd "$_live" 2>/dev/null && pwd -P)" = "$(cd "$_repo/.bashrc.d" && pwd -P)" ]; then
		echo "myflec update: $_live is the repo itself, use git pull." >&2
		return 1
	fi

	# Your own unsaved changes must be in your backup before anything moves
	local _unsaved
	_unsaved="$(_myflec_update_unsaved)"
	if [ -n "$_unsaved" ]; then
		echo "myflec update: unsaved changes in your backup of ~/.bashrc.d: $_unsaved" >&2
		echo "Save them first with 'myflec backup', then run update again." >&2
		return 1
	fi

	if [ "$_local" -eq 1 ]; then
		echo "Pulling $_repo ..."
		git -C "$_repo" pull --ff-only || {
			echo "myflec update: pull failed, repo left as is." >&2
			return 1
		}
	else
		_myflec_fetch || return 1
	fi

	# Commit of the last update, if still known to the repo
	local _state="${XDG_STATE_HOME:-$HOME/.local/state}/myflec/deployed" _base=""
	[ -r "$_state" ] && _base="$(cat "$_state")"
	git -C "$_repo" cat-file -e "${_base:-none}^{commit}" 2>/dev/null || _base=""

	# Tracked files of HEAD only (no stray file of the working tree)
	local _new
	_new="$(mktemp -d)" || return 1
	git -C "$_repo" archive HEAD .bashrc.d | tar -x -C "$_new" || return 1

	local -a _add=() _upd=() _keep=() _mine=() _del=() _drop=()
	local _f _name _blob
	for _f in "$_new"/.bashrc.d/*; do
		_name="${_f##*/}"
		if [ ! -e "$_live/$_name" ]; then
			_add+=("$_name")
		elif cmp -s "$_f" "$_live/$_name"; then
			continue
		else
			_blob="$(git hash-object "$_live/$_name")"
			if _myflec_shipped ".bashrc.d/$_name" "$_blob"; then
				_upd+=("$_name")
			elif [ -n "$_base" ] && git -C "$_repo" diff --quiet "$_base" HEAD -- ".bashrc.d/$_name"; then
				_mine+=("$_name")
			else
				_keep+=("$_name")
			fi
		fi
	done
	# Removed upstream: drop the live copy only if it is a shipped version
	for _f in "$_live"/*; do
		_name="${_f##*/}"
		[ -f "$_f" ] || continue
		[ -e "$_new/.bashrc.d/$_name" ] && continue
		_blob="$(git hash-object "$_f")"
		if _myflec_shipped ".bashrc.d/$_name" "$_blob"; then
			_del+=("$_name")
		elif git -C "$_repo" log --format=%h -1 -- ".bashrc.d/$_name" | grep -q .; then
			_drop+=("$_name")
		fi
	done

	local _total=$((${#_add[@]} + ${#_upd[@]} + ${#_keep[@]} + ${#_del[@]}))
	if [ "$_total" -eq 0 ]; then
		echo "myflec update: ~/.bashrc.d is up to date ($(git -C "$_repo" log --format=%h -1))."
		_myflec_update_list "Kept, your changes (unchanged upstream)" "${_mine[@]}"
		_myflec_update_list "Kept, your changes (removed upstream)" "${_drop[@]}"
		rm -rf "$_new"
		_myflec_record
		return 0
	fi

	echo ""
	echo "Update ~/.bashrc.d: ${_base:+${_base:0:7} -> }$(git -C "$_repo" log --format='%h (%cs) %s' -1)"
	echo ""
	if [ -n "$_base" ]; then
		echo "  Changes since your version:"
		git -C "$_repo" log --no-merges --format='    %h %s' "$_base..HEAD" -- .bashrc.d | head -n 20
		echo ""
	fi
	_myflec_update_list "New" "${_add[@]}"
	_myflec_update_list "Updated" "${_upd[@]}"
	_myflec_update_list "Removed" "${_del[@]}"
	_myflec_update_list "Kept, your changes (new version saved as <file>.myflec-new)" "${_keep[@]}"
	_myflec_update_list "Kept, your changes (unchanged upstream)" "${_mine[@]}"
	_myflec_update_list "Kept, your changes (removed upstream)" "${_drop[@]}"

	local _backup_dir
	_backup_dir="${XDG_STATE_HOME:-$HOME/.local/state}/myflec-backup/$(date +%F-%H%M%S)/.bashrc.d"
	echo "Backup of replaced and removed files: $_backup_dir"
	if ! _myflec_confirm "$_assume_yes" "Apply?"; then
		echo "myflec update: aborted."
		rm -rf "$_new"
		return 1
	fi

	mkdir -p "$_backup_dir" "$_live" || return 1
	for _name in "${_upd[@]}" "${_del[@]}"; do
		cp -p "$_live/$_name" "$_backup_dir/" || return 1
	done
	for _name in "${_add[@]}" "${_upd[@]}"; do
		cp -p "$_new/.bashrc.d/$_name" "$_live/$_name" || return 1
	done
	for _name in "${_keep[@]}"; do
		cp -p "$_new/.bashrc.d/$_name" "$_live/$_name.myflec-new" || return 1
	done
	for _name in "${_del[@]}"; do
		rm -f "$_live/$_name"
	done
	rm -rf "$_new"
	rmdir "$_backup_dir" "${_backup_dir%/*}" 2>/dev/null
	_myflec_record

	echo "myflec update: done. Open a new shell (exec bash) to load it."
	if [ -d "$_DOTFILES_DIR" ] && [ -n "$(_dot_git status --porcelain -- ':/.bashrc.d' 2>/dev/null)" ]; then
		echo "Your backup tracks ~/.bashrc.d: save this update with myflec backup."
	fi
	[ ${#_keep[@]} -gt 0 ] && echo "Merge your changes with the .myflec-new files, then delete them."
	return 0
}

# ---- uninstall ------------------------------------------------------------
# Remove MyFlec from $HOME: the loader hook of ~/.bashrc (the exact block
# install.sh appends, never a guess), the files of ~/.bashrc.d the repo
# shipped (as shipped or changed by you: path history, as update reads
# it) and the .myflec-new files of update, the known entries of the cache
# and of the state directory. Files the repo never shipped (your own
# modules) stay. A dry run, a confirmation, then a copy of everything it
# removes, and of ~/.bashrc, under myflec-backup/<date>-uninstall/: a
# failed copy stops it before any change. Never touches ~/.dotfiles,
# ~/.ssh, ~/.gitconfig*, ~/.bash_aliases, ~/.config or earlier backups.

# The loader hook install.sh appends to ~/.bashrc: the repo's profile
# file, line for line (tests/uninstall.bats checks that they match)
_myflec_hook() {
	cat <<'EOF'

# include loader
if [ -r ~/.bashrc.d/loader ]; then
    . ~/.bashrc.d/loader
fi
EOF
}

# Find the hook in ~/.bashrc. Sets _hook_from and _hook_to, the lines of
# the block, the blank line install.sh puts before it included (0 and 0
# when ~/.bashrc does not source the loader). Fails when ~/.bashrc sources
# the loader any other way: an edited block, a second one, a line of yours.
_myflec_hook_lines() {
	local _i _j _match _re='^[^#]*bashrc\.d/loader'
	local -a _rc _hook
	_hook_from=0 _hook_to=0
	[ -f "$HOME/.bashrc" ] || return 0
	mapfile -t _rc <"$HOME/.bashrc"
	mapfile -t _hook < <(_myflec_hook)
	# _hook[0] is the blank line; the block is _hook[1] and the lines after
	for ((_i = 0; _i + ${#_hook[@]} - 1 <= ${#_rc[@]}; _i++)); do
		_match=1
		for ((_j = 1; _j < ${#_hook[@]}; _j++)); do
			if [ "${_rc[_i + _j - 1]}" != "${_hook[_j]}" ]; then
				_match=0
				break
			fi
		done
		[ "$_match" -eq 1 ] || continue
		[ "$_hook_to" -eq 0 ] || return 1
		_hook_from=$((_i + 1)) _hook_to=$((_i + ${#_hook[@]} - 1))
		if [ "$_i" -gt 0 ] && [ -z "${_rc[_i - 1]}" ]; then
			_hook_from=$_i
		fi
	done
	for ((_i = 0; _i < ${#_rc[@]}; _i++)); do
		if [ $((_i + 1)) -ge "$_hook_from" ] && [ $((_i + 1)) -le "$_hook_to" ]; then
			continue
		fi
		if [[ ${_rc[_i]} =~ $_re ]]; then
			return 1
		fi
	done
	return 0
}

# The versions that deploy replaced outside ~/.bashrc.d, kept in its
# backups (myflec-backup/<date>/, no suffix): uninstall leaves the files
# deploy installed there (~/.bash_aliases, ~/.config), these are the ones
# from before.
_myflec_uninstall_replaced() {
	local _d
	for _d in "${XDG_STATE_HOME:-$HOME/.local/state}"/myflec-backup/[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]-[0-9][0-9][0-9][0-9][0-9][0-9]; do
		[ -d "$_d" ] || continue
		find "$_d" -path "$_d/.bashrc.d" -prune -o -type f -print | LC_ALL=C sort
	done
}

_myflec_uninstall() {
	local _repo _local _assume_yes
	_myflec_repo_args uninstall "$@" || return 1
	# every path below hangs off $HOME: never a guess at it
	case "$HOME" in
	"" | /)
		echo "myflec uninstall: HOME is '$HOME', refusing." >&2
		return 1
		;;
	esac
	local _live="$HOME/.bashrc.d" _top _hook_from _hook_to
	local _cache="${XDG_CACHE_HOME:-$HOME/.cache}/myflec"
	local _state="${XDG_STATE_HOME:-$HOME/.local/state}/myflec"
	# the entries MyFlec writes there; anything else stays
	local -a _cache_items=(repo completions) _state_items=(deployed update-check update-check.tmp)

	# ~/.bashrc: the block of install.sh exactly, or no hook at all
	if ! _myflec_hook_lines; then
		echo "myflec uninstall: ~/.bashrc sources the loader, but not only through" >&2
		echo "the block install.sh appends: nothing changed. Remove these lines" >&2
		echo "yourself, then run myflec uninstall again:" >&2
		grep -nE '^[^#]*bashrc\.d/loader' "$HOME/.bashrc" | sed 's/^/  /' >&2
		return 1
	fi
	# ~/.bashrc.d of a MyFlec clone (a link to it, or HOME at its root)
	if [ -d "$_live" ] && _top="$(git -C "$_live" rev-parse --show-toplevel 2>/dev/null)" &&
		[ -f "$_top/myflec.exclude.lst" ]; then
		echo "myflec uninstall: $_live is in the MyFlec clone $_top, refusing." >&2
		return 1
	fi

	# ~/.bashrc.d, entry by entry, against the repo's path history
	local -a _entries=() _shipped=() _changed=() _new=() _mine=()
	local _f _name _n
	for _f in "$_live"/* "$_live"/.[!.]* "$_live"/..?*; do
		if [ -e "$_f" ] || [ -L "$_f" ]; then _entries+=("${_f##*/}"); fi
	done
	if [ ${#_entries[@]} -gt 0 ] && [ "$_local" -eq 0 ]; then
		# the online copy as it is (offline too), fetched only when missing
		_repo="$_cache/repo"
		if ! git -C "$_repo" rev-parse -q --verify HEAD >/dev/null 2>&1; then
			_myflec_fetch || {
				rmdir -- "$_cache" 2>/dev/null # left empty by the failed fetch
				echo "myflec uninstall: no MyFlec history to tell its files from yours:" >&2
				echo "connect to the network, or use -C <clone>. Nothing changed." >&2
				return 1
			}
		fi
	fi
	for _name in "${_entries[@]}"; do
		_f="$_live/$_name"
		if [ -d "$_f" ] && [ ! -L "$_f" ]; then
			_mine+=("$_name/")
		elif [[ $_name == *.myflec-new ]]; then
			_new+=("$_name")
		elif [ -z "$(git -C "$_repo" log -1 --format=%h -- ":(literal).bashrc.d/$_name" 2>/dev/null)" ]; then
			_mine+=("$_name")
		elif _myflec_shipped ":(literal).bashrc.d/$_name" "$(git hash-object "$_f" 2>/dev/null)"; then
			_shipped+=("$_name")
		else
			_changed+=("$_name")
		fi
	done
	local -a _cached=() _stated=()
	for _n in "${_cache_items[@]}"; do
		if [ -e "$_cache/$_n" ] || [ -L "$_cache/$_n" ]; then _cached+=("$_n"); fi
	done
	for _n in "${_state_items[@]}"; do
		if [ -e "$_state/$_n" ] || [ -L "$_state/$_n" ]; then _stated+=("$_n"); fi
	done
	if [ "$_hook_to" -eq 0 ] && [ $((${#_shipped[@]} + ${#_changed[@]} + ${#_new[@]} + ${#_cached[@]} + ${#_stated[@]})) -eq 0 ]; then
		echo "myflec uninstall: MyFlec is not installed here, nothing to do."
		return 0
	fi

	# The plan
	local _backup
	_backup="${XDG_STATE_HOME:-$HOME/.local/state}/myflec-backup/$(date +%F-%H%M%S)-uninstall"
	echo "Uninstall MyFlec:"
	echo ""
	if [ "$_hook_to" -gt 0 ]; then
		echo "  ~/.bashrc: remove the loader hook (lines $_hook_from-$_hook_to)"
	else
		echo "  ~/.bashrc: no loader hook, left as it is"
	fi
	echo ""
	_myflec_update_list "Remove, as MyFlec shipped them" "${_shipped[@]}"
	_myflec_update_list "Remove, MyFlec files you changed (your version goes to the backup)" "${_changed[@]}"
	_myflec_update_list "Remove, new versions left by update" "${_new[@]}"
	_myflec_update_list "Keep, your own files: MyFlec never shipped them (~/.bashrc.d stays)" "${_mine[@]}"
	if [ ${#_cached[@]} -gt 0 ]; then
		echo "  $(_myflec_tilde "$_cache"): remove ${_cached[*]}"
	fi
	if [ ${#_stated[@]} -gt 0 ]; then
		echo "  $(_myflec_tilde "$_state"): remove ${_stated[*]}"
	fi
	echo ""
	echo "Backup of all it removes, and of ~/.bashrc: $(_myflec_tilde "$_backup")"
	echo "Never touched: ~/.dotfiles, ~/.ssh, ~/.gitconfig*, ~/.bash_aliases, ~/.config"
	echo "(your settings in ~/.config/myflec too) and the earlier backups."
	if ! _myflec_confirm "$_assume_yes" "Uninstall MyFlec?"; then
		echo "myflec uninstall: aborted, nothing changed."
		return 1
	fi

	# Copy first: a failed copy stops everything, nothing changed yet
	local _p _rel _failed=""
	local -a _remove=()
	for _name in "${_shipped[@]}" "${_changed[@]}" "${_new[@]}"; do
		_remove+=("$_live/$_name")
	done
	for _n in "${_cached[@]}"; do _remove+=("$_cache/$_n"); done
	for _n in "${_stated[@]}"; do _remove+=("$_state/$_n"); done
	if ! mkdir -p "${_backup%/*}" 2>/dev/null || ! mkdir "$_backup" 2>/dev/null; then
		echo "myflec uninstall: cannot create $_backup, nothing changed." >&2
		return 1
	fi
	if [ -f "$HOME/.bashrc" ]; then
		cp -pL "$HOME/.bashrc" "$_backup/.bashrc" || _failed=1
	fi
	for _p in "${_remove[@]}"; do
		_rel="${_p#"$HOME"/}"
		_rel="${_rel#/}"
		{ mkdir -p "$_backup/${_rel%/*}" && cp -a "$_p" "$_backup/$_rel"; } || _failed=1
	done
	if [ -n "$_failed" ]; then
		echo "myflec uninstall: backup incomplete, nothing changed. Check $_backup" >&2
		return 1
	fi

	# ~/.bashrc without the hook, written in place (a link stays a link)
	if [ "$_hook_to" -gt 0 ] && ! sed "${_hook_from},${_hook_to}d" "$_backup/.bashrc" >"$HOME/.bashrc"; then
		echo "myflec uninstall: ~/.bashrc not rewritten: restore it from $_backup/.bashrc" >&2
		return 1
	fi
	# Named paths only: the entries listed above, under fixed directories
	for _name in "${_shipped[@]}" "${_changed[@]}" "${_new[@]}"; do
		rm -f -- "$HOME/.bashrc.d/${_name:?}"
	done
	for _n in "${_cached[@]}"; do
		rm -rf -- "${XDG_CACHE_HOME:-$HOME/.cache}/myflec/${_n:?}"
	done
	for _n in "${_stated[@]}"; do
		rm -f -- "${XDG_STATE_HOME:-$HOME/.local/state}/myflec/${_n:?}"
	done
	rmdir -- "$HOME/.bashrc.d" "${XDG_CACHE_HOME:-$HOME/.cache}/myflec" \
		"${XDG_STATE_HOME:-$HOME/.local/state}/myflec" 2>/dev/null || true

	echo ""
	echo "myflec uninstall: done. Backup: $(_myflec_tilde "$_backup")"
	if [ ${#_mine[@]} -gt 0 ]; then
		echo "Kept in ~/.bashrc.d, loaded by nothing now: ${_mine[*]}"
	fi
	for _p in "$_cache" "$_state"; do
		if [ -e "$_p" ]; then echo "Kept $(_myflec_tilde "$_p"): it holds files uninstall does not know."; fi
	done
	echo "Left as they are: ~/.bash_aliases and ~/.config, where deploy installed"
	echo "files too. The versions deploy replaced there, if any, are in its backups:"
	local -a _old=()
	mapfile -t _old < <(_myflec_uninstall_replaced)
	if [ ${#_old[@]} -gt 0 ]; then
		for _p in "${_old[@]}"; do echo "  $(_myflec_tilde "$_p")"; done
	else
		echo "  none: deploy replaced no file there."
	fi
	if [ -d "${_DOTFILES_DIR:-$HOME/.dotfiles}" ]; then
		echo "Your backup repo is untouched; what it tracks of the files above shows in:"
		# shellcheck disable=SC2016 # $HOME printed as is, to copy and paste
		echo '  git --git-dir=$HOME/.dotfiles --work-tree=$HOME status'
	fi
	echo ""
	echo "Next: open a new shell (exec bash), this one still has MyFlec loaded."
	echo "To reinstall: curl -fsSL https://raw.githubusercontent.com/log0u7/myflec/main/install.sh | bash"
	return 0
}

# ---- backup / restore (delegates to _dotfiles.bash) ----------------------
# Argument checks of init, restore and remote add/rm live in the dotfiles-*
# functions; only the commands implemented here check their own.

# Usage guard: _myflec_need <argc> <min> <usage>
_myflec_need() {
	[ "$1" -ge "$2" ] && return 0
	echo "Usage: myflec $3" >&2
	return 1
}

_myflec_add() {
	_myflec_need $# 1 "add <path>..." || return 1
	_dot_require_repo || return 1
	_dot_git add -- "$@"
}

_myflec_rm() {
	_myflec_need $# 1 "rm <path>..." || return 1
	_dot_require_repo || return 1
	# --cached: stop tracking only, never delete the live file
	_dot_git rm -r --cached --quiet -- "$@" &&
		echo "No longer tracked (files kept on disk): $*"
}

_myflec_submodule() {
	_dot_require_repo || return 1
	case "${1:-}" in
	add)
		_myflec_need $# 3 "submodule add <url> <path>" || return 1
		# submodule commands must run from the top of the work tree
		(cd "$HOME" && _dot_git submodule add -- "$2" "$3")
		;;
	update)
		(cd "$HOME" && _dot_git submodule update --init --recursive)
		;;
	*)
		_myflec_need 0 1 "submodule add <url> <path> | update"
		;;
	esac
}

_myflec_backup() {
	# 'backup --init' kept for compatibility with earlier releases
	if [ "${1:-}" = "--init" ]; then
		shift
		dotfiles-init "$@"
	else
		dotfiles-backup "$@"
	fi
}

_myflec_restore() {
	dotfiles-restore "$@" || return 1
	# Bring back embedded repos (e.g. myflec itself as a submodule)
	if _dot_git ls-files --error-unmatch .gitmodules >/dev/null 2>&1; then
		_myflec_submodule update
	fi
}

_myflec_remote() {
	case "${1:-list}" in
	list) dotfiles-remotes ;;
	add) dotfiles-addbackup "${2:-}" ;;
	rm) dotfiles-removebackup "${2:-}" ;;
	*)
		echo "myflec remote: unknown action '$1' (list, add, rm)" >&2
		return 1
		;;
	esac
}

# ---- update notice ----------------------------------------------------------
# Tell the user, once per interactive shell, that an update is available.
# Never blocks: the shell start only reads a local state file; the network
# check runs detached in the background at most once a day, and its result
# is shown by the next shell (same model as npm update-notifier or glab).
# Skipped outside interactive shells, in CI, with MYFLEC_NO_UPDATE_CHECK set,
# with a local clone (MYFLEC_REPO) and before the first deploy/update.
# Never updates by itself: 'myflec update' shows the plan and asks.

# Background check: count the commits touching .bashrc.d since the installed
# version and store "<installed> <latest> <count>" in the check file.
_myflec_update_check() {
	local _base="$1" _out="$2" _repo="" _n=0
	mkdir -p "${_out%/*}" || return 1
	# Give up on a stalled mirror instead of hanging in the background, and
	# never prompt (an ssh MYFLEC_URL would ask for a passphrase or a host
	# key on the terminal)
	export GIT_TERMINAL_PROMPT=0 GIT_HTTP_LOW_SPEED_LIMIT=1000 GIT_HTTP_LOW_SPEED_TIME=15
	export GIT_SSH_COMMAND="${GIT_SSH_COMMAND:-ssh} -o BatchMode=yes"
	if _myflec_fetch; then
		git -C "$_repo" cat-file -e "$_base^{commit}" 2>/dev/null &&
			_n="$(git -C "$_repo" rev-list --count --no-merges "$_base..HEAD" -- .bashrc.d)"
		printf '%s %s %s\n' "$_base" "$(git -C "$_repo" rev-parse HEAD)" "${_n:-0}" >"$_out.tmp" &&
			mv "$_out.tmp" "$_out"
	elif [ -f "$_out" ]; then
		touch "$_out" # offline: retry tomorrow, keep the last known result
	else
		printf '%s %s 0\n' "$_base" "$_base" >"$_out"
	fi
}

_myflec_update_notice() {
	[[ $- == *i* ]] || return 0
	[ -z "${_MYFLEC_NOTICE_DONE:-}" ] || return 0 # once per shell, not on reload
	_MYFLEC_NOTICE_DONE=1
	[ -z "${MYFLEC_NO_UPDATE_CHECK:-}${CI:-}${MYFLEC_REPO:-}" ] || return 0
	local _dir="${XDG_STATE_HOME:-$HOME/.local/state}/myflec" _base _b _h _n
	[ -r "$_dir/deployed" ] || return 0
	_base="$(<"$_dir/deployed")"
	if [ -r "$_dir/update-check" ] && read -r _b _h _n <"$_dir/update-check" &&
		[ "$_b" = "$_base" ] && [ "${_n:-0}" -gt 0 ]; then
		echo "myflec: update available ($_n change(s) since ${_base:0:7}), run 'myflec update'" >&2
	fi
	if [ -z "$(find "$_dir/update-check" -mmin -1440 2>/dev/null)" ]; then
		(_myflec_update_check "$_base" "$_dir/update-check" </dev/null >/dev/null 2>&1 &)
	fi
	return 0
}

# Bash completion for myflec. The subcommands come from the help text
# (_myflec_help): a command documented there completes with no change
# here. Their arguments: flags, module names for enable and disable (the
# disabled ones, the loaded tool modules), files for add and rm, .age
# archives for keys-restore.
_myflec_complete() {
	local _cur="${COMP_WORDS[COMP_CWORD]}" _prev="${COMP_WORDS[COMP_CWORD - 1]}"
	local _sub="${COMP_WORDS[1]:-}" _dir="${MYFLEC_DIR:-$HOME/.bashrc.d}" _words="" _f
	COMPREPLY=()
	if [ "$COMP_CWORD" -eq 1 ]; then
		_words="$(_myflec_help | sed -n 's/^  \([a-z][a-z-]*\).*/\1/p' | sort -u)"
		mapfile -t COMPREPLY < <(compgen -W "$_words" -- "$_cur")
		return 0
	fi
	case "$_sub" in
	status) [ "$COMP_CWORD" -eq 2 ] && _words="--modules" ;;
	reload) [ "$COMP_CWORD" -eq 2 ] && _words="--full" ;;
	deploy | update | uninstall)
		if [ "$_prev" = -C ]; then
			compopt -o dirnames 2>/dev/null
			return 0
		fi
		_words="-C --yes"
		;;
	enable | disable)
		while IFS= read -r _f; do
			_f="${_f##*/}"
			case "$_f" in _*) continue ;; esac
			_words+=" ${_f%.bash}"
		done < <(if [ "$_sub" = enable ]; then
			_myflec_modules "$_dir" --disabled
		else
			_myflec_modules "$_dir"
		fi)
		;;
	submodule) [ "$COMP_CWORD" -eq 2 ] && _words="add update" ;;
	remote) [ "$COMP_CWORD" -eq 2 ] && _words="add rm" ;;
	add | rm)
		compopt -o default 2>/dev/null
		return 0
		;;
	keys-restore)
		compopt -o filenames 2>/dev/null
		mapfile -t COMPREPLY < <(
			compgen -f -X '!*.age' -- "$_cur"
			compgen -d -- "$_cur"
			compgen -W "--force" -- "$_cur"
		)
		return 0
		;;
	esac
	if [ -n "$_words" ]; then
		mapfile -t COMPREPLY < <(compgen -W "$_words" -- "$_cur")
	fi
	return 0
}
complete -F _myflec_complete myflec fMyflec

_myflec_update_notice
