#!/bin/bash

# Runs for the 'curl_without_certificates' scenario: the image has curl but no CA certificates.

set -e

source dev-container-features-test-lib

check "rex runs" rex version
check "server is running" rex --autostart=false server status
check "certificates installed" test -s /etc/ssl/certs/ca-certificates.crt

reportResults
