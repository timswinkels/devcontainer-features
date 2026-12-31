#!/bin/bash

# Runs for the 'all_agents' scenario: claude, codex and opencode, in their default folders.

set -e

source dev-container-features-test-lib

bash make-repo.sh /tmp/origin
export AGENT_SKILLS_REPO=/tmp/origin

check "runs" agent-skills-update
check "shared skills" test -e "$HOME/.agents/skills/one/SKILL.md"
check "claude skills" test -e "$HOME/.claude/skills/one/SKILL.md"
check "claude subagent" grep -qx claude "$HOME/.claude/agents/reviewer.md"
check "claude instructions" grep -qx claude "$HOME/.claude/CLAUDE.md"
check "codex subagent" grep -qx codex "$HOME/.codex/agents/reviewer.toml"
check "codex instructions" grep -qx codex "$HOME/.codex/AGENTS.md"
check "opencode subagent" grep -qx opencode "$HOME/.config/opencode/agents/reviewer.md"
check "opencode instructions" grep -qx opencode "$HOME/.config/opencode/AGENTS.md"

git -C /tmp/origin rm -q claude/CLAUDE.md agents/reviewer.md
git -C /tmp/origin commit -qm removed
rm "$HOME/.codex/AGENTS.md" && echo mine > "$HOME/.codex/AGENTS.md"
check "runs again" agent-skills-update
check "links of removed files are gone" bash -c "! test -L ~/.claude/CLAUDE.md && ! test -L ~/.claude/agents/reviewer.md"
check "own instructions are kept" grep -qx mine "$HOME/.codex/AGENTS.md"

reportResults
