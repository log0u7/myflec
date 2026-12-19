# MyFlec demo tape
# Source of the terminal demo GIF.
# Regenerate: vhs assets/demo.tape, from the repository root.
# Requires: mise, native tools, vhs 2, ffmpeg, Hack Nerd Font (see .github/workflows/demo.yml)
# The demo runs in a throwaway HOME, with MyFlec installed there by install.sh
# from this checkout, and in a throwaway clone: it never touches your HOME or
# this checkout, apart from writing assets/demo.gif.
Output assets/demo.gif

Set Shell bash
Set FontSize 14
Set FontFamily "Hack Nerd Font"
Set Width 900
Set Height 520
Set TypingSpeed 25ms
Set Theme "Dracula"
Set Padding 20
Set PlaybackSpeed 0.8

# Bootstrap (hidden). The tools stay those of the real HOME (mise, the
# bash-preexec copy); XDG and MyFlec overrides are dropped so nothing is
# written outside the throwaway HOME, and CI too (set by GitHub Actions, it
# turns the update check of myflec status off). Then: a real install, the git identity
# templates (never deployed), a clone of this repo, a work repo, a backup
# repo with two local push targets, and a first myflec status that fetches
# the online copy, so the one on screen only refreshes it.
Hide
Type@5ms `export DEMO_REPO="${GITHUB_WORKSPACE:-$PWD}" LC_ALL=C.UTF-8 MYFLEC_LANG=` Enter
Type@5ms `export MISE_CONFIG_DIR="${MISE_CONFIG_DIR:-$HOME/.config/mise}" MISE_DATA_DIR="${MISE_DATA_DIR:-$HOME/.local/share/mise}"` Enter
Type@5ms `export MISE_STATE_DIR="${MISE_STATE_DIR:-$HOME/.local/state/mise}" MISE_CACHE_DIR="${MISE_CACHE_DIR:-$HOME/.cache/mise}"` Enter
Type@5ms "unset XDG_CONFIG_HOME XDG_DATA_HOME XDG_STATE_HOME XDG_CACHE_HOME MYFLEC_REPO MYFLEC_URL CI" Enter
Type@5ms `preexec="$HOME/.bash-preexec.sh"; export HOME="$(mktemp -d)"; cd` Enter
Type@5ms `cp "$preexec" ~/ 2>/dev/null; bash "$DEMO_REPO/install.sh" -C "$DEMO_REPO" --yes >/dev/null 2>&1` Enter
Type@5ms `ln -s "$DEMO_REPO/.gitconfig" ~/.gitconfig; ln -s "$DEMO_REPO/.gitconfig.d" ~/.gitconfig.d` Enter
Type@5ms `git clone -q "$DEMO_REPO" ~/myflec; git init -q ~/projets/work/app` Enter
Type@5ms "git init -q --bare ~/remotes/github.git; git init -q --bare ~/remotes/gitlab.git" Enter
Type@5ms `printf '%s\n' '*' '!.gitignore' '!.bashrc.d/' '!.bashrc.d/**' > ~/.gitignore` Enter
Type@5ms "echo '# My own module: loaded with the others, kept by myflec update' > ~/.bashrc.d/my.bash" Enter
Type@5ms "source ~/.bashrc.d/loader" Enter
Type@5ms "myflec init ~/remotes/github.git ~/remotes/gitlab.git >/dev/null && myflec add ~/.gitignore ~/.bashrc.d" Enter
Type@5ms "myflec backup 'first backup' >/dev/null 2>&1; tldr --update >/dev/null 2>&1" Enter
Type@5ms "myflec status >/dev/null 2>&1" Enter
Sleep 12s
Type "clear" Enter
Sleep 300ms
Show

# 1. MYFLEC_DEBUG: module loading, your own my.bash among them
Type "MYFLEC_DEBUG=1 bash -c '. ~/.bashrc.d/loader'" Enter
Sleep 4s
Ctrl+l
Sleep 300ms

# 2. myflec version, then status: the state at a glance, the update line
# checked online at once
Type "myflec version" Enter
Sleep 1500ms
Type "myflec status" Enter
Sleep 4s
Ctrl+l
Sleep 300ms

# 3. Backup: a change in ~/.bashrc.d, committed and pushed to every remote
Type `echo "alias gs='git status'" >> ~/.bashrc.d/my.bash` Enter
Sleep 300ms
Type "myflec changes" Enter
Sleep 1500ms
Type "myflec backup 'add alias gs'" Enter
Sleep 3s
Ctrl+l
Sleep 300ms

# Into the throwaway clone of this repo (hidden)
Hide
Type "cd ~/myflec && clear" Enter
Sleep 500ms
Show

# 4. lsd: directory tree
Type "lt --depth 2" Enter
Sleep 2s
Ctrl+l
Sleep 300ms

# 5. bat: syntax highlighting
Type "catp .gitconfig" Enter
Sleep 2s
Ctrl+l
Sleep 300ms

# 6. ripgrep: fast search
Type `rg "includeIf" .gitconfig` Enter
Sleep 2s

# 7. git identity: chosen by the directory (includeIf)
Type "git config user.email" Enter
Sleep 1s
Type "cd ~/projets/work/app && git config user.email" Enter
Sleep 2s
Type "cd ~/myflec" Enter
Ctrl+l
Sleep 300ms

# 8. tldr: simplified man pages
Type "tldr tar" Enter
Sleep 2s
Ctrl+l
Sleep 300ms

# 9. git: modified, staged and untracked changes, shown with delta
Type "echo '# demo change for delta' >> README.md" Enter
Sleep 200ms
Type "echo '# demo module' > .bashrc.d/demo.bash" Enter
Sleep 200ms
Type "echo 'alias lt=' >> .bashrc.d/lsd.bash" Enter
Sleep 200ms
Type "git st" Enter
Sleep 1s
Type "git add README.md" Enter
Sleep 200ms
Type "git dc" Enter
Sleep 2s
Type "git diff" Enter
Sleep 3s
Ctrl+l
Sleep 300ms

# 10. lazygit: staged, unstaged and untracked all visible (no cleanup: the
# clone is thrown away)
Type "lgit" Enter
Sleep 4s
Type "q" Enter
Sleep 1s
Ctrl+l
Sleep 300ms

# 11. glow: markdown render (piped, no pager needed)
Type "echo '# MyFlec Demo' | glow -" Enter
Sleep 2s
Ctrl+l
Sleep 300ms

# Finale
Type "echo 'MyFlec - My Favorite Linux Environment Configuration'" Enter
Sleep 1s
