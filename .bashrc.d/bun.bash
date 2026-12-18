# ~/.bashrc.d/bun.bash
# Bun: JavaScript runtime, package manager, bundler and test runner
# https://bun.sh/docs/cli

# The official installer puts bun in ~/.bun/bin and adds that to PATH at the
# end of ~/.bashrc, after MyFlec: add it here when bun is not on PATH yet (a
# preset BUN_INSTALL wins). A bun from mise needs nothing.
if ! _myflec_has bun && [ -x "${BUN_INSTALL:-$HOME/.bun}/bin/bun" ]; then
    setup_tool_path "BUN_INSTALL" "${BUN_INSTALL:-$HOME/.bun}" "/bin"
fi

if _myflec_has bun; then
    # bun completions prints the script of the shell named by SHELL, which
    # may be zsh or fish when bash is not the login shell: ask for bash's
    SHELL=bash _myflec_completion bun completions

    alias bx='bunx'
    alias ba='bun add'
    alias bad='bun add -d'
    alias brm='bun remove'
    alias bin='bun install' # not bi: bundle install (ruby.bash)
    alias brun='bun run'    # not br: bottlerocket's X10 command
    alias bt='bun test'     # bun's test runner, not the "test" script
fi
