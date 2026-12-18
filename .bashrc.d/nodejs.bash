# ~/.bashrc.d/nodejs.bash

# Larger V8 heap for big builds, unless NODE_OPTIONS is already set
export NODE_OPTIONS="${NODE_OPTIONS:---max-old-space-size=4096}"

# npm global packages: with mise, they belong to the mise Node (or better,
# `mise use -g npm:<package>`: one pinned tool each, whatever the Node).
# A system npm gets a user prefix, so that npm install -g needs no sudo;
# a preset NPM_CONFIG_PREFIX wins.
if ! _myflec_has mise && _myflec_has npm; then
	setup_tool_path "NPM_CONFIG_PREFIX" "${NPM_CONFIG_PREFIX:-$HOME/.npm-global}" "/bin"
fi
[ -d "$HOME/.local/share/pnpm" ] && setup_tool_path "PNPM_HOME" "$HOME/.local/share/pnpm"

# NPM shortcuts
alias ni='npm install'
alias nid='npm install --save-dev'
alias nig='npm install -g'
alias nun='npm uninstall' # not nu: Nushell
alias nud='npm uninstall --save-dev'
alias nug='npm uninstall -g'
alias nr='npm run'
alias ns='npm start'
alias nt='npm test'
alias nb='npm run build'
alias nd='npm run dev'
alias nls='npm list'      # not nl: coreutils
alias no='npm outdated'
alias nup='npm update'
alias nci='npm ci'
alias ncl='npm cache clean --force'

# package.json aliases
alias pkg='cat package.json'
alias pkgl='cat package-lock.json'

# Yarn aliases
alias yi='yarn install'
alias ya='yarn add'
alias yad='yarn add --dev'
alias yr='yarn remove'
alias yrun='yarn run'
alias ys='yarn start'
alias yt='yarn test'
alias yb='yarn build'
alias yd='yarn dev'
alias yout='yarn outdated' # not yo: Yeoman
alias yup='yarn upgrade'
# pnpm aliases
alias pi='pnpm install'
alias pa='pnpm add'
alias pad='pnpm add --save-dev'
alias prm='pnpm remove'   # not pr: coreutils
alias prun='pnpm run'
alias pss='pnpm start'
alias pt='pnpm test'
alias pb='pnpm build'
alias pd='pnpm dev'

# Reinstall node_modules from scratch, at the versions the lockfile pins
# (npm ci, or a frozen pnpm/yarn install). The lockfiles are kept: delete
# one yourself first to re-resolve the dependencies. Deletes nothing
# without a package.json, or without the package manager the lockfile needs.
node-clean() {
	local -a install
	if [ ! -f package.json ]; then
		echo "node-clean: no package.json in $PWD: nothing deleted" >&2
		return 1
	fi
	if [ -f package-lock.json ]; then
		install=(npm ci)
	elif [ -f pnpm-lock.yaml ]; then
		install=(pnpm install --frozen-lockfile)
	elif [ -f yarn.lock ]; then
		install=(yarn install --frozen-lockfile)
	else
		install=(npm install)
	fi
	if ! _myflec_has "${install[0]}"; then
		echo "node-clean: ${install[0]} is not installed: nothing deleted" >&2
		return 1
	fi
	echo "Removing node_modules, then: ${install[*]}"
	rm -rf node_modules && "${install[@]}"
}

# NVM (Node Version Manager) - fallback when mise is not available
if ! _myflec_has mise; then
	export NVM_DIR="$HOME/.nvm"
	[ -s "$NVM_DIR/nvm.sh" ] && \. "$NVM_DIR/nvm.sh"
	[ -s "$NVM_DIR/bash_completion" ] && \. "$NVM_DIR/bash_completion"

	# Switch Node version with NVM
	node-use() {
		if [ -z "$1" ]; then
			nvm list
			return 1
		fi
		nvm use "$1"
	}

	# Install and use a Node version
	node-install() {
		if [ -z "$1" ]; then
			echo "Usage: node-install <version>"
			echo "Example: node-install 18.17.0"
			return 1
		fi
		nvm install "$1"
		nvm use "$1"
	}
fi

# Bash completions for npm (system, NVM or mise-managed alike)
if _myflec_has npm; then
	_myflec_completion npm completion
fi
