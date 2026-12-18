# ~/.bashrc.d/forge-cli.bash
# gh and glab - official command-line tools for GitHub and GitLab
# https://cli.github.com/  /  https://gitlab.com/gitlab-org/cli

if _myflec_has gh; then
    _myflec_completion gh completion -s bash
    alias ghpr='gh pr'
    alias ghrun='gh run' # no ghci: the Haskell REPL
    alias ghissue='gh issue'
fi

if _myflec_has glab; then
    _myflec_completion glab completion -s bash
    alias glmr='glab mr'
    alias glrun='glab ci'
    alias glissue='glab issue'
fi
