#!/usr/bin/env bats
# myflec doctor: a read-only health check of a real install (install.sh),
# run in a new interactive shell of the sandbox, as a user would. Every
# FAIL or WARN cause that can be faked here, and the healthy case.

load helpers

setup() {
    sandbox_home
    sandbox_git
    FAKEBIN="$TEST_SANDBOX/fakebin"
    mkdir -p "$FAKEBIN"
    fake_ssh
    fake_age
    # the stock Debian/Ubuntu ~/.bashrc, in short
    cat >"$HOME/.bashrc" <<'EOF'
case $- in
    *i*) ;;
      *) return;;
esac
HISTCONTROL=ignoreboth
EOF
    cp "$HOME/.bashrc" "$TEST_SANDBOX/stock"
    # install.sh, detached from the terminal (setsid, stdin /dev/null)
    PATH="$FAKEBIN:$PATH" setsid -w bash "$REPO/install.sh" -C "$REPO" --yes \
        </dev/null >"$TEST_SANDBOX/install.log" 2>&1
    # the key the ssh stand-in resolves for both forges
    mkdir -p "$HOME/.ssh"
    touch "$HOME/.ssh/id_ed25519"
}

teardown() {
    rm -rf "$TEST_SANDBOX"
}

# ssh stand-in: 'ssh -G <host>' only, printing what OpenSSH resolves without
# a config file (its default identity files); anything else is refused
fake_ssh() {
    cat >"$FAKEBIN/ssh" <<'EOF'
#!/bin/sh
if [ "$#" -ne 2 ] || [ "$1" != -G ]; then
    echo "ssh stand-in: only 'ssh -G <host>', not: $*" >&2
    exit 255
fi
printf 'host %s\nuser %s\nhostname %s\nport 22\n' "$2" "$(id -un)" "$2"
printf 'identityfile ~/.ssh/id_rsa\nidentityfile ~/.ssh/id_ecdsa\nidentityfile ~/.ssh/id_ed25519\n'
EOF
    chmod +x "$FAKEBIN/ssh"
}

# age stand-in: on PATH only, the doctor never runs it
fake_age() {
    printf '#!/bin/sh\necho "age stand-in: not run here: $*" >&2\nexit 2\n' >"$FAKEBIN/age"
    chmod +x "$FAKEBIN/age"
}

# mise stand-in at $1: the two calls mise.bash makes; activation defines a
# mise function wrapping the binary, as the real one does
fake_mise() {
    mkdir -p "$1"
    cat >"$1/mise" <<'EOF'
#!/bin/sh
case "$1 $2" in
"activate bash") echo 'mise() { command mise "$@"; }' ;;
"completion bash") ;;
*) echo "mise stand-in: unsupported: $*" >&2; exit 2 ;;
esac
EOF
    chmod +x "$1/mise"
}

# A new interactive shell of the sandbox: ~/.bashrc loads MyFlec as at a
# login (--norc: no system-wide rc, which may print), shell code $1 runs,
# then the myflec under test is loaded and shell code $2 runs. The tools
# on PATH: the stand-ins, then the system's ($EXTRA_PATH first, if set).
in_shell() {
    env -i HOME="$HOME" PATH="${EXTRA_PATH:+$EXTRA_PATH:}$FAKEBIN:/usr/bin:/bin" TERM=dumb \
        XDG_CONFIG_HOME="$XDG_CONFIG_HOME" XDG_STATE_HOME="$XDG_STATE_HOME" \
        XDG_CACHE_HOME="$XDG_CACHE_HOME" MYFLEC_NO_UPDATE_CHECK=1 GIT_CONFIG_NOSYSTEM=1 \
        setsid -w bash --norc -i -c \
        '. ~/.bashrc; eval "$2"; . "$1/.bashrc.d/_myflec.bash"; eval "$3"' \
        _ "$REPO" "$1" "$2" </dev/null 2>/dev/null
}

# myflec doctor in a new shell, after the shell code $1 (optional)
doctor() {
    in_shell "${1:-}" 'fMyflec doctor'
}

# The output line of a check: mark and label padded as doctor prints them
has_line() {
    local _line
    _line="$(printf '%-6s%-16s%s' "$1" "$2" "$3")"
    [[ "$output" == *"$_line"* ]] || {
        echo "no line: $_line"
        echo "in: $output"
        return 1
    }
}

@test "doctor: a healthy install, no warning, status 0" {
    run doctor
    [ "$status" -eq 0 ]
    [ "${lines[0]}" = "MyFlec doctor (~/.bashrc.d)" ]
    has_line OK hook "~/.bashrc sources the loader"
    has_line OK version "$(head -c 7 "$XDG_STATE_HOME/myflec/deployed") (update check off)"
    has_line OK modules "the loader and "
    has_line OK tools ""
    has_line OK PATH "no ~/bin or ~/.local/bin to add"
    has_line OK completions ""
    has_line OK "ssh github.com" "~/.ssh/id_ed25519"
    has_line OK "ssh gitlab.com" "~/.ssh/id_ed25519"
    has_line OK "git identity" "MyFlec Test <test@example.invalid>"
    has_line INFO dotfiles "no backup repo"
    [[ "$output" != *"disabled"* ]]
    has_line INFO keysbackup "not configured"
    [[ "$output" != *WARN* && "$output" != *FAIL* ]]
    [ "${lines[-1]}" = "No problem found." ]
}

@test "doctor: a module that fails bash -n is a failure, status 1" {
    echo 'if then' >"$HOME/.bashrc.d/zz-broken.bash"
    run doctor
    [ "$status" -eq 1 ]
    has_line FAIL modules "syntax error in zz-broken.bash (see: bash -n <file>)"
    [ "${lines[-1]}" = "1 failure, 0 warnings." ]
}

@test "doctor: a broken disabled module is a warning, disabled modules are info" {
    echo 'if then' >"$HOME/.bashrc.d/zz-broken.bash"
    mkdir -p "$XDG_CONFIG_HOME/myflec"
    printf '%s\n' docker zz-broken >"$XDG_CONFIG_HOME/myflec/disabled"
    run doctor
    [ "$status" -eq 0 ]
    has_line WARN modules "syntax error in zz-broken.bash, disabled,"
    has_line INFO disabled "docker, zz-broken"
    [[ "$output" != *FAIL* ]]
    # every module file is checked: the disabled ones count
    local _all
    _all="$(find "$HOME/.bashrc.d" -name '*.bash' | wc -l)"
    printf '%s\n' docker >"$XDG_CONFIG_HOME/myflec/disabled"
    rm "$HOME/.bashrc.d/zz-broken.bash"
    run doctor
    has_line OK modules "the loader and $((_all - 1)) modules pass bash -n"
}

@test "doctor: no loader hook in ~/.bashrc is a failure" {
    cp "$TEST_SANDBOX/stock" "$HOME/.bashrc"
    # MyFlec loaded by hand, as README Troubleshooting says
    run doctor '. ~/.bashrc.d/loader'
    [ "$status" -eq 1 ]
    has_line FAIL hook "~/.bashrc does not source the loader,"
    # a commented-out hook is no hook either
    printf '%s\n' '# . ~/.bashrc.d/loader' >>"$HOME/.bashrc"
    run doctor '. ~/.bashrc.d/loader'
    [ "$status" -eq 1 ]
    has_line FAIL hook "~/.bashrc does not source the loader,"
}

@test "doctor: no loader in ~/.bashrc.d is a failure" {
    run doctor 'rm ~/.bashrc.d/loader'
    [ "$status" -eq 1 ]
    has_line FAIL modules "no loader in ~/.bashrc.d: myflec update"
}

@test "doctor: the Fedora/RHEL loop over ~/.bashrc.d is a warning" {
    printf '%s\n' 'for rc in ~/.bashrc.d/*; do :; done' >>"$HOME/.bashrc"
    run doctor
    [ "$status" -eq 0 ]
    has_line OK hook "~/.bashrc sources the loader"
    has_line WARN hook "~/.bashrc also sources every file of ~/.bashrc.d,"
}

@test "doctor: a missing git identity is a warning, not a failure" {
    git config --global --unset user.email
    run doctor
    [ "$status" -eq 0 ]
    has_line WARN "git identity" "user.name or user.email unset (git config --global)"
    [ "${lines[-1]}" = "0 failures, 1 warning." ]
}

@test "doctor: no existing IdentityFile for a forge is a warning" {
    rm "$HOME/.ssh/id_ed25519"
    run doctor
    [ "$status" -eq 0 ]
    has_line WARN "ssh github.com" "no IdentityFile of 'ssh -G github.com' exists"
    has_line WARN "ssh gitlab.com" "no IdentityFile of 'ssh -G gitlab.com' exists"
}

@test "doctor: the version against the update check" {
    local _base _short
    _base="$(cat "$XDG_STATE_HOME/myflec/deployed")"
    _short="${_base:0:7}"
    echo "$_base $_base 0" >"$XDG_STATE_HOME/myflec/update-check"
    run doctor 'unset MYFLEC_NO_UPDATE_CHECK'
    has_line OK version "$_short, up to date"
    echo "$_base 0123456789abcdef0123456789abcdef01234567 3" >"$XDG_STATE_HOME/myflec/update-check"
    run doctor
    [ "$status" -eq 0 ]
    has_line WARN version "$_short, 3 change(s) available: myflec update"
    # the check of an older version says nothing of this one
    echo "0123456789abcdef0123456789abcdef01234567 $_base 3" >"$XDG_STATE_HOME/myflec/update-check"
    run doctor 'unset MYFLEC_NO_UPDATE_CHECK'
    has_line OK version "$_short (not checked yet)"
    rm "$XDG_STATE_HOME/myflec/deployed"
    run doctor
    [ "$status" -eq 0 ]
    has_line WARN version "unknown: no deploy or update recorded it,"
}

@test "doctor: a .myflec-new file left by update is a warning" {
    cp "$HOME/.bashrc.d/ssh.bash" "$HOME/.bashrc.d/ssh.bash.myflec-new"
    run doctor
    [ "$status" -eq 0 ]
    has_line WARN merge "update left ssh.bash.myflec-new,"
}

@test "doctor: missing optional tools are info, with the modules using them" {
    printf '%s\n' 'if _myflec_has zz-no-such-tool; then :; fi' \
        '# _myflec_has zz-commented-out' >"$HOME/.bashrc.d/zz-mine.bash"
    run doctor
    [ "$status" -eq 0 ]
    [[ "$output" == *"zz-no-such-tool (zz-mine)"* ]]
    [[ "$output" != *zz-commented-out* ]]
    [[ "$output" != *WARN* ]]
    # a missing tool of a disabled module is none of its business
    run doctor 'fMyflec disable zz-mine >/dev/null'
    [[ "$output" != *zz-no-such-tool* ]]
    has_line INFO disabled "zz-mine"
}

@test "doctor: mise found but not activated in this shell is a warning" {
    fake_mise "$TEST_SANDBOX/misebin"
    # installed after the shell started: mise.bash never activated it
    run doctor 'PATH="$HOME/misebin:$PATH"'
    [ "$status" -eq 0 ]
    has_line WARN mise "installed, not activated in this shell: open a new one"
    # on PATH at startup: activated
    EXTRA_PATH="$TEST_SANDBOX/misebin" run doctor
    has_line OK mise "activated"
}

@test "doctor: ~/.local/bin missing from PATH is a warning" {
    # created after the shell started: the loader could not add it
    run doctor 'mkdir -p ~/.local/bin'
    [ "$status" -eq 0 ]
    has_line WARN PATH "~/.local/bin not on PATH: open a new shell"
    # there at startup: on PATH
    run doctor
    has_line OK PATH "~/.local/bin on PATH"
}

@test "doctor: stale completion cache entries are a warning" {
    local _cache="$XDG_CACHE_HOME/myflec/completions"
    mkdir -p "$_cache" "$TEST_SANDBOX/tools"
    printf '#!/bin/sh\nexit 0\n' >"$TEST_SANDBOX/tools/zztool"
    chmod +x "$TEST_SANDBOX/tools/zztool"
    printf '# %s\n' "$TEST_SANDBOX/tools/zztool" >"$_cache/zztool.bash"
    printf '# %s\n' "$TEST_SANDBOX/elsewhere/zzmoved" >"$_cache/zzmoved.bash"
    cp "$TEST_SANDBOX/tools/zztool" "$TEST_SANDBOX/tools/zzmoved"
    printf '# /nonexistent/zzgone\n' >"$_cache/zzgone.bash"
    : >"$_cache/zzhalf.bash.12345"
    run doctor 'PATH="$HOME/tools:$PATH"'
    [ "$status" -eq 0 ]
    [[ "$output" == *"WARN  completions     stale: "* ]]
    [[ "$output" == *"zzgone (not installed)"* ]]
    [[ "$output" == *"zzmoved (another binary)"* ]]
    [[ "$output" == *"zzhalf.bash.12345 (leftover)"* ]]
    [[ "$output" == *"rebuild: rm -r ~/.cache/myflec/completions"* ]]
    [[ "$output" != *"zztool ("* ]]
    # the binary upgraded after the cache was written
    touch -d '+1 minute' "$TEST_SANDBOX/tools/zztool"
    run doctor 'PATH="$HOME/tools:$PATH"'
    [[ "$output" == *"zztool (newer binary)"* ]]
}

@test "doctor: the backup repo, its push targets and unpushed commits" {
    git init -q --bare "$TEST_SANDBOX/a.git"
    git init -q --bare "$TEST_SANDBOX/b.git"
    git init -q --bare "$HOME/.dotfiles"
    run doctor
    has_line WARN dotfiles "no remote: the backup stays on this machine"
    rm -rf "$HOME/.dotfiles"
    run in_shell '' "fMyflec init '$TEST_SANDBOX/a.git' '$TEST_SANDBOX/b.git' >/dev/null &&
        printf '*\n!.gitignore\n' >~/.gitignore && fMyflec add .gitignore &&
        fMyflec backup first >/dev/null 2>&1"
    run doctor
    [ "$status" -eq 0 ]
    has_line OK dotfiles "origin $TEST_SANDBOX/a.git,"
    [[ "$output" == *"origin $TEST_SANDBOX/b.git"* ]]
    [[ "$output" != *"not pushed"* ]]
    # a commit that no push carried (a failed push, say)
    git --git-dir="$HOME/.dotfiles" --work-tree="$HOME" commit -q --allow-empty -m second
    run doctor
    has_line WARN dotfiles "1 commit not pushed: dot push"
}

@test "doctor: keys-backup configured, its archive dir ignored by the backup" {
    mkdir -p "$XDG_CONFIG_HOME/myflec"
    echo 'KEYSBACKUP_RECIPIENT="age1test"' >"$XDG_CONFIG_HOME/myflec/keys-backup.conf"
    run doctor
    [ "$status" -eq 0 ]
    has_line WARN keysbackup "no backup repo to push the archives to: myflec init"
    git init -q --bare "$TEST_SANDBOX/a.git"
    in_shell '' "fMyflec init '$TEST_SANDBOX/a.git' >/dev/null"
    printf '%s\n' '*' '!.gitignore' >"$HOME/.gitignore"
    run doctor
    has_line WARN keysbackup "the backup ignores ~/.local/share/myflec/keys-backup,"
    # whitelisted as README "SSH keys backup" says
    printf '%s\n' '!.local/' '!.local/share/' '!.local/share/myflec/' \
        '!.local/share/myflec/keys-backup/' '!.local/share/myflec/keys-backup/*.age' \
        >>"$HOME/.gitignore"
    run doctor
    [ "$status" -eq 0 ]
    has_line OK keysbackup "ready, archives in ~/.local/share/myflec/keys-backup"
}

@test "doctor: the age private key tracked by the backup is a failure" {
    mkdir -p "$XDG_CONFIG_HOME/myflec" "$XDG_CONFIG_HOME/age"
    echo 'KEYSBACKUP_RECIPIENT="age1test"' >"$XDG_CONFIG_HOME/myflec/keys-backup.conf"
    echo 'AGE-SECRET-KEY-TEST' >"$XDG_CONFIG_HOME/age/ssh-keys-backup.key"
    git init -q --bare "$TEST_SANDBOX/a.git"
    in_shell '' "fMyflec init '$TEST_SANDBOX/a.git' >/dev/null"
    git --git-dir="$HOME/.dotfiles" --work-tree="$HOME" add -f .config/age/ssh-keys-backup.key
    run doctor
    [ "$status" -eq 1 ]
    has_line FAIL keysbackup "the backup tracks your age private key,"
    [[ "$output" == *"~/.config/age/ssh-keys-backup.key,"* ]]
    [[ "$output" == *"myflec rm it, then make a new key"* ]]
}

@test "doctor changes nothing" {
    # every check has something to read: a cache repo, an update check, a
    # backup repo with a remote, keys-backup configured
    git clone -q --bare "$REPO" "$XDG_CACHE_HOME/myflec/repo"
    echo "$(cat "$XDG_STATE_HOME/myflec/deployed") x 2" >"$XDG_STATE_HOME/myflec/update-check"
    mkdir -p "$XDG_CONFIG_HOME/myflec"
    echo 'KEYSBACKUP_RECIPIENT="age1test"' >"$XDG_CONFIG_HOME/myflec/keys-backup.conf"
    git init -q --bare "$TEST_SANDBOX/a.git"
    in_shell '' "fMyflec init '$TEST_SANDBOX/a.git' >/dev/null"
    echo 'if then' >"$HOME/.bashrc.d/zz-broken.bash"
    # shellcheck disable=SC2016 # expanded by the shell under test
    run in_shell '' 'snap() { find ~ -printf "%p %s %T@ %m %l\n" | LC_ALL=C sort; }
        snap; echo "=== doctor"; fMyflec doctor | tail -n 1; snap'
    local _before _summary _after
    _before="$(sed '/^=== doctor$/,$d' <<<"$output")"
    _summary="$(sed -n '/^=== doctor$/{n;p;q}' <<<"$output")"
    _after="$(sed '1,/^=== doctor$/d' <<<"$output" | sed 1d)"
    # the doctor ran every check (the broken module: a failure)
    [[ "$_summary" == "1 failure, "* ]]
    [ -n "$_before" ]
    [ "$_before" = "$_after" ]
}

@test "doctor rejects arguments" {
    run in_shell '' 'fMyflec doctor --fix 2>&1; echo "rc=$?"'
    [ "$output" = $'Usage: myflec doctor\nrc=1' ]
}

@test "deploy ends with the identity checks of doctor" {
    git config --global --unset user.name
    # shellcheck disable=SC1090
    . "$REPO/.bashrc.d/_myflec.bash"
    # in this shell, not in a subshell of run: the counters of the checks
    # must stay local to deploy
    PATH="$FAKEBIN:$PATH" fMyflec deploy -C "$REPO" --yes >"$TEST_SANDBOX/deploy.out" 2>&1
    output="$(cat "$TEST_SANDBOX/deploy.out")"
    has_line OK "ssh github.com" "~/.ssh/id_ed25519"
    has_line WARN "git identity" "user.name or user.email unset (git config --global)"
    [ -z "${_warn+set}" ] && [ -z "${_fail+set}" ]
}
