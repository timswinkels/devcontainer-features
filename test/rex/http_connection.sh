#!/bin/bash

# Runs for the 'http_connection' scenario: connection is http on the default port. At the end it also
# checks the start command when another process has the port.

set -e

source dev-container-features-test-lib

check "server is running" rex --autostart=false server status
check "anonymous TCP listener on 7297" bash -c "rex --autostart=false server status | grep -q 'listener: :7297 at .*(tcp, anonymous)'"
check "HTTP listener answers" rex -S http://127.0.0.1:7297 ls
check "Unix socket still works" rex --autostart=false ls

# Keep this last: it stops the Rex server.
check "server stops" rex --autostart=false server stop
socat TCP-LISTEN:7297,fork,reuseaddr /dev/null > /dev/null 2>&1 &
listener=$!
check "another process has port 7297" timeout 10 bash -c "until ss -Hltnp 'sport = :7297' | grep -q 'pid=$listener,'; do sleep 0.2; done"
check "start command fails" bash -c "! /usr/local/share/rex-feature/start-server.sh > /tmp/start.log 2>&1"
check "error names the port" grep -q 'could not start .* on port 7297' /tmp/start.log
check "error points at the log" grep -q 'rex server logs' /tmp/start.log
kill "$listener"

reportResults
