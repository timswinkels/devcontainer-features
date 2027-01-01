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

# See unreachable_repo.sh. This folder has no clone yet.
export AGENT_SKILLS_REPO=https://secret-token@127.0.0.1:9/skills%0a.git XDG_CONFIG_HOME=/tmp/config
check "run with a token in the URL" bash -c "agent-skills-update > /tmp/update.log 2>&1"
check "it does not print the token" bash -c "! grep -q secret-token /tmp/update.log"
check "it prints git's error" grep -q "cannot be parsed: https://127.0.0.1:9/skills%0a.git" /tmp/update.log
check "nothing is left behind" bash -c "[ -z \"\$(ls -A /tmp/config/agent-skills)\" ]"

reportResults
