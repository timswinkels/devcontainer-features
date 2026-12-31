#!/bin/bash

# Runs for the 'unreachable_repo' scenario. It only gets here if the container starts anyway.

set -e

source dev-container-features-test-lib

check "nothing is left behind" bash -c "[ -z \"\$(ls -A ~/.config/agent-skills)\" ] && ! test -e ~/.agents"
check "it succeeds with a warning" bash -c "agent-skills-update 2>&1 | grep -q 'could not clone https://127.0.0.1:9/skills.git'"
check "it does not print the token" bash -c "! agent-skills-update 2>&1 | grep -q secret-token"

reportResults
