#!/bin/bash

# Runs for the 'curl_without_certificates' scenario: the image has curl but no CA certificates. It has no
# ssh client either.

set -e

source dev-container-features-test-lib

check "rex runs" rex version
check "server is running" rex --autostart=false server status
check "certificates installed" test -s /etc/ssl/certs/ca-certificates.crt
check "no ssh client" bash -c "! command -v ssh"
check "terminfo entry installed" test -f /usr/share/terminfo/x/xterm-rex

reportResults
