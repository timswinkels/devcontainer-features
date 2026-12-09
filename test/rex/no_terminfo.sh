#!/bin/bash

# Runs for the 'no_terminfo' scenario: installTerminfo is false.

set -e

source dev-container-features-test-lib

check "rex runs" rex version
check "no terminfo entry installed" bash -c "! test -e /usr/share/terminfo/x/xterm-rex"
check "server is running" rex --autostart=false server status

reportResults
