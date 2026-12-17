# ~/.bashrc.d/go.bash

# Go aliases (always available - resolve via mise shims or system go)
alias gover='go version'                        # Show Go version
alias gore='go run'                             # Run Go code
alias gob='go build'                            # Build Go project
alias got='go test ./...'                       # Run all tests
alias gobench='go test -bench=.'                # Run benchmarks
alias gomod='go mod tidy'                        # Clean up module dependencies
alias goup='go get -u ./...'                    # Update all dependencies
alias golist='go list -m all'                    # List all modules
alias gorebuild='go clean && go build'           # Clean and rebuild project
alias goclean='go clean -cache'                  # Clear build cache
alias gorunmain='go run main.go'                 # Run main.go
alias goinstall='go install'                     # Install Go binary
alias gofmtw='gofmt -w .'                        # Format Go code in place (gofmt itself untouched)
alias govet='go vet ./...'                       # Static code analysis
alias golint='golangci-lint run'                 # Run Go linter (requires golangci-lint)
alias godo='godoc -http=:6060'                   # Serve Go documentation locally
alias goenv='go env'                             # Show Go environment variables
alias godl='go mod download'                     # Download dependencies
alias gopath='go env GOPATH'                     # Show Go workspace path
alias gobin='go env GOBIN'                       # Show Go binary path (GOBIN)

# Go project management
goinit() {
    if [ -z "$1" ]; then
        echo "Usage: goinit <project_name>"
        return 1
    fi
    mkdir -p "$1" && cd "$1" && go mod init "$1"
    echo "Initialized Go module in '$1'."
}

gocd() {
    if [ -z "$1" ]; then
        echo "Usage: gocd <project_name>"
        return 1
    fi
    local _gopath
    _gopath="$(go env GOPATH)" || return 1
    cd "$_gopath/src/$1" && echo "Switched to Go project '$1'."
}

# Go environment: MyFlec relies on the system and on mise, never on a Go
# tree of its own, so it never sets GOROOT (every go finds its own root).
# With mise, mise manages Go and its paths. Otherwise the distribution's go
# only needs the directory of `go install` on PATH: GOBIN, else
# $GOPATH/bin (GOPATH defaults to ~/go, as in go itself).
if ! _myflec_has mise && _myflec_has go; then
    export GOPATH="${GOPATH:-$HOME/go}"
    setup_tool_path "GOBIN" "${GOBIN:-$GOPATH/bin}"
fi
