#!/bin/bash

# Runs for the 'alpine' scenario: BusyBox tools instead of GNU ones, and no git or ssh.

set -e

source dev-container-features-test-lib

bash make-repo.sh /tmp/origin
export AGENT_SKILLS_REPO=/tmp/origin

check "tools are from BusyBox" bash -c "readlink -f \$(command -v ln) | grep -q busybox"
check "runs" agent-skills-update
check "runs again" agent-skills-update
check "shared skills" test -e "$HOME/.agents/skills/one/SKILL.md"
check "claude" bash -c "test -e ~/.claude/skills/one/SKILL.md && test -e ~/.claude/agents/reviewer.md && test -e ~/.claude/CLAUDE.md"

reportResults
