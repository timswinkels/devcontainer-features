#!/bin/bash

# Runs for the 'http_restart_without_listener' scenario. onCreateCommand starts
# a server without the HTTP listener before the feature's postStartCommand
# runs. The feature must notice and restart it with the listener.

set -e

source dev-container-features-test-lib

check "onCreateCommand started a server" test -s /tmp/rex-first-server.id
check "anonymous TCP listener on 7297" bash -c "rex --autostart=false server status | grep -q 'listener: :7297 at .*(tcp, anonymous)'"
check "server was restarted" bash -c "! rex --autostart=false server status --json | grep '\"instance_id\"' | cmp -s - /tmp/rex-first-server.id"
check "HTTP listener answers" rex -S http://127.0.0.1:7297 ls

reportResults
