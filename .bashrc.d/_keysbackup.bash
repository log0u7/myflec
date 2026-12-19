# ~/.bashrc.d/_keysbackup.bash
# Encrypted SSH keys backup: age-sealed archive of ~/.ssh, committed and
# pushed through the dotfiles backup repo.
#
# Purpose: private keys have no place in the plaintext dotfiles backup, but
# losing them means re-issuing every identity. This module seals ~/.ssh in a
# dated age archive, then hands the commit/push to the dotfiles toolbox.
#
# Usage: go through the 'myflec' command (_myflec.bash):
#   myflec keys-backup            -> archive, commit and push
#   myflec keys-restore <archive> -> decrypt and extract into $HOME
#
# Configuration: ${XDG_CONFIG_HOME:-$HOME/.config}/myflec/keys-backup.conf
# (see keys-backup.conf.example), every setting overridable by environment:
#   KEYSBACKUP_RECIPIENT  age public key of the recipient (required to back up)
#   KEYSBACKUP_DEST       archive directory inside $HOME
#                         (default: .local/share/myflec/keys-backup)
#   KEYSBACKUP_IDENTITY   age identity file used to restore
#                         (default: ~/.config/age/ssh-keys-backup.key)
#
# The age PRIVATE key is never touched by the backup path: keep it out of
# the backup repo and store a copy outside the machine it protects.

# Load the config file when it exists, then apply the environment overrides
# and defaults. Sets _keysbackup_recipient, _keysbackup_dest and
# _keysbackup_identity.
_keysbackup_load_config() {
	# The environment wins: read it before the file, whose assignments then
	# land in locals and never leak into (or overwrite) the shell variables.
	local _env_recipient="${KEYSBACKUP_RECIPIENT:-}" _env_dest="${KEYSBACKUP_DEST:-}"
	local _env_identity="${KEYSBACKUP_IDENTITY:-}"
	local KEYSBACKUP_RECIPIENT="" KEYSBACKUP_DEST="" KEYSBACKUP_IDENTITY=""
	local _conf
	_myflec_path _conf config myflec/keys-backup.conf
	if [ -r "$_conf" ]; then
		. "$_conf"
	fi
	_keysbackup_recipient="${_env_recipient:-$KEYSBACKUP_RECIPIENT}"
	_keysbackup_dest="${_env_dest:-${KEYSBACKUP_DEST:-$HOME/.local/share/myflec/keys-backup}}"
	_keysbackup_identity="${_env_identity:-${KEYSBACKUP_IDENTITY:-$HOME/.config/age/ssh-keys-backup.key}}"
	# A relative archive directory is relative to $HOME, not to the cwd
	case "$_keysbackup_dest" in
	/*) ;;
	*) _keysbackup_dest="$HOME/$_keysbackup_dest" ;;
	esac
	_keysbackup_dest="${_keysbackup_dest%/}"
}

# Prerequisite check: config and tools. The recipient is a public key and
# lives in the config file, but the module stays useless without it: fail
# loudly instead of archiving in clear text.
_keysbackup_require() {
	_keysbackup_load_config
	if [ -z "$_keysbackup_recipient" ]; then
		echo "Error: no age recipient configured for the keys backup." >&2
		echo "Set KEYSBACKUP_RECIPIENT in" >&2
		local _conf
		_myflec_path _conf config myflec/keys-backup.conf
		echo "$_conf" >&2
		echo "(template: keys-backup.conf.example in the MyFlec repository)." >&2
		return 1
	fi
	_keysbackup_need_tools "for the keys backup"
}

# age and tar seal and open the archive: $1 says what needs them
_keysbackup_need_tools() {
	local _tool
	for _tool in age tar; do
		_myflec_has "$_tool" || {
			echo "Error: '$_tool' is required $1." >&2
			return 1
		}
	done
}

# Seal ~/.ssh into a dated age archive inside $HOME. Prints the archive path
# relative to $HOME. Runs in a subshell: pipefail catches a failed tar (a
# broken stream would otherwise encrypt to an empty or partial archive) and
# the 077 umask never leaks into the calling shell. Excluded: known_hosts
# and authorized_keys travel in the plaintext backup, cm-* control sockets
# are runtime state.
_keysbackup_generate() {
	local _out
	_out="$_keysbackup_dest/ssh-keys-$(date +%Y%m%d).tar.gz.age"
	if (
		umask 077 &&
			mkdir -p "$_keysbackup_dest" &&
			set -o pipefail &&
			tar -C "$HOME" \
				--exclude='.ssh/known_hosts' \
				--exclude='.ssh/known_hosts.old' \
				--exclude='.ssh/authorized_keys' \
				--exclude='.ssh/cm-*' \
				-czf - .ssh | age -r "$_keysbackup_recipient" -o "$_out"
	); then
		printf '%s\n' "${_out#"$HOME"/}"
	else
		rm -f "$_out"
		echo "Error: the keys archive could not be created, nothing committed." >&2
		return 1
	fi
}

# myflec keys-backup [message]: archive, track, commit, push.
_keysbackup_run() {
	[ $# -le 1 ] || {
		echo "Usage: myflec keys-backup [message]" >&2
		return 1
	}
	_keysbackup_require || return 1
	_dot_require_repo || return 1
	local _path _msg="${1:-ssh keys backup $(date +%Y-%m-%d)}"
	_path="$(_keysbackup_generate)" || return 1
	echo "Archive: $HOME/$_path"
	# dotfiles-backup commits tracked files only: stage the new archive first.
	# $_path is relative to $HOME: anchor it there (:/), whatever the current
	# directory is (git resolves a plain path against it)
	_dot_git add -- ":/$_path" || return 1
	dotfiles-backup "$_msg"
}

# True when an archive listing ($1, one member per line) only holds .ssh
# and what is under it: no absolute path, no '..' component, nothing else
# of $HOME. The recipient key is public, so a hostile archive is a real
# scenario: keys-backup only ever archives .ssh. grep reads a here-string,
# never a pipe: this runs in the user's shell, and under pipefail a grep -q
# leaving a pipe on its first match kills the writer (SIGPIPE), which
# turned a refusal into a pass.
_keysbackup_safe_listing() {
	grep -Eq '^/|(^|/)\.\.(/|$)' <<<"$1" && return 1
	grep -Evq '^\.ssh(/|$)' <<<"$1" && return 1
	return 0
}

# myflec keys-restore <archive> [--force]: decrypt and extract into $HOME.
# Existing files are never overwritten unless --force is given. Refuses
# archives with members outside .ssh (see _keysbackup_safe_listing).
_keysbackup_extract() {
	# Restore runs on a fresh machine too: no dotfiles repo or recipient
	# needed, only age, tar and the identity file.
	_keysbackup_need_tools "to restore the keys archive" || return 1
	local _usage="Usage: myflec keys-restore <archive> [--force]"
	local _archive="" _force=""
	while [ $# -gt 0 ]; do
		case "$1" in
		--force) _force=1 ;;
		-*)
			echo "myflec keys-restore: unknown option '$1'" >&2
			echo "$_usage" >&2
			return 1
			;;
		*)
			if [ -n "$_archive" ]; then
				echo "myflec keys-restore: unexpected argument '$1'" >&2
				echo "$_usage" >&2
				return 1
			fi
			_archive="$1"
			;;
		esac
		shift
	done
	if [ -z "$_archive" ]; then
		echo "$_usage" >&2
		return 1
	fi
	_keysbackup_load_config
	# The archive as given (absolute, or from the current directory), else
	# relative to $HOME, else a bare name in the archive directory
	if [ ! -f "$_archive" ]; then
		if [ -f "$HOME/$_archive" ]; then
			_archive="$HOME/$_archive"
		elif [ -f "$_keysbackup_dest/$_archive" ]; then
			_archive="$_keysbackup_dest/$_archive"
		fi
	fi
	[ -r "$_archive" ] || {
		echo "Error: cannot read archive '$_archive'" >&2
		return 1
	}
	local _list
	_list="$(age -d -i "$_keysbackup_identity" "$_archive" | tar -tzf -)" || {
		echo "Error: cannot decrypt or list the archive (wrong identity?)" >&2
		return 1
	}
	if ! _keysbackup_safe_listing "$_list"; then
		echo "Error: archive holds paths outside ~/.ssh (absolute, '..' or other files), refusing." >&2
		return 1
	fi
	local _count
	_count="$(printf '%s\n' "$_list" | grep -c .)"
	if [ -z "$_force" ] && ! _myflec_confirm 0 "Extract $_count file(s) from the keys archive into \$HOME?"; then
		echo "myflec keys-restore: aborted."
		return 1
	fi
	local -a _keep=(--skip-old-files)
	[ -n "$_force" ] && _keep=()
	if ! (
		set -o pipefail
		age -d -i "$_keysbackup_identity" "$_archive" | tar -C "$HOME" "${_keep[@]}" -xzf -
	); then
		echo "Error: extraction failed or incomplete, check ~/.ssh." >&2
		return 1
	fi
	echo "Keys restored into \$HOME. Check 'ls -l ~/.ssh' and key permissions."
}
