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
alias gopath='echo $GOPATH'                      # Show Go workspace path
alias gobin='echo $GOBIN'                        # Show Go binary path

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
    cd "$GOPATH/src/$1" && echo "Switched to Go project '$1'."
}

# Go environment setup (fallback when mise is not available). GOROOT only
# for the official tarball in /usr/local/go: a distribution Go (/usr/bin/go)
# finds its own root, and breaks when GOROOT points to a missing tree.
if ! _myflec_has mise; then
    if [ -x /usr/local/go/bin/go ]; then
        setup_tool_path "GOROOT" "/usr/local/go" "/bin"
    fi
    setup_tool_path "GOPATH" "${GOPATH:-$HOME/go}" "/bin"
    export GOBIN="${GOBIN:-$GOPATH/bin}"
fi
