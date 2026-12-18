# ~/.bashrc.d/python.bash
# Python and Pip aliases with dynamic virtual environment management.
# Everything calls python3: Debian and Ubuntu ship no 'python' command
# (outside a venv or mise), python3 exists everywhere.

# PYTHONHOME breaks embedded interpreters: vim/neovim link the system
# libpython but then load the foreign stdlib, whose lib-dynload is
# incomplete in mise/pyenv builds (asyncio -> _contextvars -> crash).
# Mise shims and venvs never need it: drop it.
if [ -n "${PYTHONHOME:-}" ]; then
	echo "myflec: unsetting PYTHONHOME (breaks embedded python: vim, vdebug)" >&2
	unset PYTHONHOME
fi

# Python basics
alias py='python3'           # Default to Python 3
alias py3='python3'          # Explicit Python 3
alias ipy='ipython'          # Launch IPython
alias pyv='python3 --version' # Show Python version
alias pywhich='type -a python3' # Find Python executables

# Pip package management (fallback when mise is not available)
if ! _myflec_has mise; then
	alias pipi='pip install'                        # Install package
	alias pips='pip show'                           # Show package details
	alias pipu='pip uninstall'                      # Uninstall package
	alias pipl='pip list'                           # List installed packages
	alias pipup='pip install --upgrade'             # Upgrade package
	alias pipreq='pip freeze > requirements.txt'    # Generate requirements file
	alias pipinst='pip install -r requirements.txt' # Install from requirements file
	alias pipcache='pip cache purge'                # Clear pip cache
fi

# Virtual environments with argument
venv() {
	if [ -z "$1" ]; then
		echo "Usage: venv <env_name>"
		return 1
	fi
	python3 -m venv "$1" && echo "Virtual environment '$1' created."
}

# not act: nektos/act, which runs GitHub Actions locally
venvact() {
	if [ -z "$1" ]; then
		echo "Usage: venvact <env_name>"
		return 1
	fi
	source "$1/bin/activate" && echo "Activated virtual environment '$1'."
}

deact() {
	if type deactivate &>/dev/null; then
		deactivate && echo "Virtual environment deactivated."
	else
		echo "No virtual environment active."
	fi
}

# Deletes a virtual environment only: a directory with a pyvenv.cfg (the
# file venv, virtualenv and uv all write), so that a typo deletes nothing
venvdel() {
	if [ -z "${1:-}" ]; then
		echo "Usage: venvdel <env_name>"
		return 1
	fi
	if [ ! -f "$1/pyvenv.cfg" ]; then
		echo "venvdel: '$1' is not a virtual environment (no pyvenv.cfg): nothing deleted" >&2
		return 1
	fi
	rm -rf "$1" && echo "Virtual environment '$1' deleted."
}

# uv - fast Python package manager (optional, via mise or standalone)
if _myflec_has uv; then
	alias uvvenv='uv venv'     # Create virtual environment
	alias uvpip='uv pip'       # Pip wrapper
	alias uvsync='uv sync'     # Sync from pyproject.toml
	alias uvrun='uv run'       # Run in venv
	alias uvadd='uv add'       # Add dependency
	alias uvremove='uv remove' # Remove dependency
	alias uvlock='uv lock'     # Lock dependencies
fi

# poetry - Python dependency manager (optional, via mise or standalone)
if _myflec_has poetry; then
	alias po='poetry'                                                       # Short alias
	alias poi='poetry install'                                              # Install dependencies
	alias poa='poetry add'                                                  # Add dependency
	alias por='poetry run'                                                  # Run in venv
	alias posh='poetry shell'                                               # Spawn venv shell
	alias poe='poetry export -f requirements.txt --output requirements.txt' # Export to requirements
	alias porem='poetry remove'                                             # Remove dependency
	alias polock='poetry lock'                                              # Lock dependencies
	alias pobump='poetry version'                                           # Bump version
fi

# Running & debugging
alias pyrun='python3 main.py'    # Run main.py
alias pydebug='python3 -m pdb'   # Start Python debugger
alias pytime='python3 -m timeit' # Run time performance tests

# Miscellaneous
alias pydeps='pipdeptree'                     # Show dependency tree
alias pycclean="find . -name '*.pyc' -delete" # Remove Python cache files (not pyclean: Debian's)
alias pyshell='python3 -m code'               # Start interactive Python shell
