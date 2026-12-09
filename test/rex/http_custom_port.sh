#!/bin/bash

# Runs for the 'http_custom_port' scenario: connection is http on port 7300.

set -e

source dev-container-features-test-lib

check "anonymous TCP listener on 7300" bash -c "rex --autostart=false server status | grep -q 'listener: :7300 at .*(tcp, anonymous)'"
check "HTTP listener answers on 7300" rex -S http://127.0.0.1:7300 ls
check "nothing on 7297" bash -c "! rex --autostart=false server status | grep -q ':7297'"

reportResults
