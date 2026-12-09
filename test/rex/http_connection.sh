#!/bin/bash

# Runs for the 'http_connection' scenario: connection is http on the default port.

set -e

source dev-container-features-test-lib

check "server is running" rex --autostart=false server status
check "anonymous TCP listener on 7297" bash -c "rex --autostart=false server status | grep -q 'listener: :7297 at .*(tcp, anonymous)'"
check "HTTP listener answers" rex -S http://127.0.0.1:7297 ls
check "Unix socket still works" rex --autostart=false ls

reportResults
