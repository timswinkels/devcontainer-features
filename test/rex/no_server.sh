#!/bin/bash

# Runs for the 'no_server' scenario: startServer is false.

set -e

source dev-container-features-test-lib

check "rex runs" rex version
check "no server process" bash -c "! pgrep -f '[r]ex server run'"
check "server status reports none" bash -c "! rex --autostart=false server status"

reportResults
