# ~/.bashrc.d/ruby.bash
# Ruby: gem and bundler aliases, the oh-my-zsh ruby and bundler plugin names
# https://bundler.io/
#
# Rubies, and the commands of their gems, come from mise (or rbenv, or the
# distribution): MyFlec sets no GEM_HOME. Neither gem nor bundle prints a
# completion script. No Rails aliases: rails has its own short commands
# (rails c, s, g, t, db), and the usual names are real commands (rc, rs,
# rt, rr).

if _myflec_has gem; then
    alias gein='gem install'
    alias geun='gem uninstall'
    alias geli='gem list'
fi

if _myflec_has bundle; then
    alias be='bundle exec'
    alias bi='bundle install'
    alias bu='bundle update'
    alias bout='bundle outdated'
fi
