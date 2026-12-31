#!/bin/bash

# Runs for the 'slim_image' scenario: an image without git, ssh, CA certificates and Node.

set -e

source dev-container-features-test-lib

bash make-repo.sh /tmp/origin
export AGENT_SKILLS_REPO=/tmp/origin

check "there is no node" bash -c "! command -v node"
check "ssh and CA certificates are installed" bash -c "command -v ssh && test -s /etc/ssl/certs/ca-certificates.crt"
check "runs" agent-skills-update
check "shared skills" test -e "$HOME/.agents/skills/one/SKILL.md"

reportResults
