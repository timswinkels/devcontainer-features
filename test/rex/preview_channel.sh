#!/bin/bash

# Runs for the 'preview_channel' scenario: rex from the preview channel.

set -e

source dev-container-features-test-lib

check "rex is on the PATH" bash -c "command -v rex"
check "rex runs" rex version
check "server is running" rex --autostart=false server status

reportResults
