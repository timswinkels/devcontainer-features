#!/bin/bash

# Runs for the 'alpine' scenario: musl build on Alpine 3.21.

set -e

source dev-container-features-test-lib

check "rex runs" rex version
check "server is running" rex --autostart=false server status
check "terminfo entry installed" test -f /usr/share/terminfo/x/xterm-rex

reportResults
