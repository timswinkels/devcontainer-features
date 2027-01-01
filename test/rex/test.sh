#!/bin/bash

# Runs against an auto-generated devcontainer.json that includes the 'rex'
# feature with no options (connection: ssh, server on, terminfo on).
#
# Run it locally with:
#   devcontainer features test -f rex --skip-scenarios -i mcr.microsoft.com/devcontainers/base:ubuntu .

set -e

source dev-container-features-test-lib

status_json() { rex --autostart=false server status --json; }

check "rex is on the PATH" bash -c "command -v rex"
check "rex runs" rex version
check "server is running" rex --autostart=false server status
check "server runs as the remote user" bash -c "ps -o user= -p \$(pgrep -f '[r]ex server run' | head -n 1) | grep -qx \"\$(id -un)\""
check "server outlived postStartCommand" bash -c "[ \"\$(ps -o ppid= -p \$(pgrep -f '[r]ex server run' | head -n 1) | tr -d ' ')\" = 1 ]"
check "socket in the user's state dir" test -S "$HOME/.local/state/rex/run/server.sock"
check "no TCP listener in ssh mode" bash -c "! rex --autostart=false server status --json | grep -q '\"transport\": *\"tcp\"'"
check "terminfo entry installed" test -f /usr/share/terminfo/x/xterm-rex
check "SSH setting installed" test -s /etc/ssh/ssh_config.d/50-rex.conf
check "terminals get TERM=xterm-rex" bash -c "rex terminfo status | grep -q 'given TERM=xterm-rex'"
check "server log readable" bash -c "rex --autostart=false server logs | grep -q 'Rex server ready'"

reportResults
