#!/usr/bin/env bats
# The ble.sh build MyFlec is tested with is pinned twice, in the README
# install block and in the one-line install of the blesh.bash header:
# both must name the same archive and the same SHA256.

load helpers

# The archive URL and the SHA256 that file $1 pins, one per line
_pin() {
    grep -oE 'https://github\.com/akinomyoga/ble\.sh/releases/download/[^ ]+\.tar\.xz' "$1"
    grep -oE '"[0-9a-f]{64}  ble\.tar\.xz"' "$1"
}

@test "blesh pin: README and the blesh.bash header pin the same build" {
    run _pin "$REPO/README.md"
    readme="$output"
    run _pin "$REPO/.bashrc.d/blesh.bash"
    [ "${#lines[@]}" -eq 2 ]
    [ "$output" = "$readme" ]
}
