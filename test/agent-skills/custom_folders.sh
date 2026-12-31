#!/bin/bash

# Runs for the 'custom_folders' scenario: every config folder is moved with its variable.

set -e

source dev-container-features-test-lib

bash make-repo.sh /tmp/origin
export AGENT_SKILLS_REPO=/tmp/origin

check "runs" agent-skills-update
check "clone" test -d "$HOME/custom/config/agent-skills/repo/.git"
check "claude" bash -c "test -e ~/custom/claude/skills/one/SKILL.md && test -e ~/custom/claude/agents/reviewer.md && test -e ~/custom/claude/CLAUDE.md"
check "codex" bash -c "test -e ~/custom/codex/agents/reviewer.toml && test -e ~/custom/codex/AGENTS.md"
check "opencode" bash -c "test -e ~/custom/config/opencode/agents/reviewer.md && test -e ~/custom/config/opencode/AGENTS.md"
check "nothing in the default folders" bash -c "! test -e ~/.claude && ! test -e ~/.codex && ! test -e ~/.config/opencode"

reportResults
