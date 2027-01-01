#!/bin/bash

# Checks that each feature refuses bad option values. A failing build can't be a scenario of
# 'devcontainer features test', so this runs each install.sh in a throwaway container instead.
# It needs Docker.
#
# It is in _global because the devcontainer CLI takes every other entry in test/ for a feature.
#
# Run it with:
#   test/_global/bad-values.sh

set -u

src="$(cd "$(dirname "$0")/../../src" && pwd)" || exit 1
failures=0

# usage: refuses <feature> <start of the error> <OPTION=value>...
refuses() {
    local feature="$1" error="$1 feature: $2" options=() option output status
    shift 2
    for option in "$@"; do options+=(-e "$option"); done

    # Without a network, a value that slips through can't install anything.
    output="$(docker run --rm --network none -v "$src:/src:ro" "${options[@]}" \
        debian:bookworm-slim sh "/src/$feature/install.sh" 2>&1)"
    status=$?

    # The error must be the last line: a script that goes on after it fails later without a network.
    if [ "$status" -ne 0 ] && [[ "${output##*$'\n'}" == "$error"* ]]; then
        echo "PASS: $feature refuses $*"
    else
        echo "FAIL: $feature with $* must stop with the error \"$error\". Exit code $status, output:"
        printf '%s\n' "$output" | sed 's/^/    /'
        failures=$((failures + 1))
    fi
}

refuses rex "unknown channel 'nightly'" CHANNEL=nightly
refuses rex "unknown connection 'tcp'" CONNECTION=tcp
refuses rex "httpPort '0' is not a port number" CONNECTION=http HTTPPORT=0
refuses rex "httpPort '65536' is not a port number" CONNECTION=http HTTPPORT=65536
refuses rex "httpPort 'web' is not a port number" CONNECTION=http HTTPPORT=web

refuses neovim "unknown version 'latest'" VERSION=latest
refuses neovim "unknown version '0.11'" VERSION=0.11
refuses neovim "version '0.10.3' is too old" VERSION=0.10.3

refuses agent-skills "unknown agent 'cursor'" AGENTS=claude,cursor

if [ "$failures" -gt 0 ]; then
    echo "$failures failed"
    exit 1
fi
echo "All bad values are refused"
