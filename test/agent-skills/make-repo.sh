#!/bin/bash

# Makes a git repo with files for every agent, for the tests. usage: make-repo.sh <folder>

set -e

mkdir -p "$1"
cd "$1"
git init -q -b main
git config user.name test
git config user.email test@example.com
mkdir -p skills/one skills/two skills/no-skill agents claude codex/agents opencode/agents
echo "first version" > skills/one/SKILL.md
echo "first version" > skills/two/SKILL.md
echo "not a skill" > skills/no-skill/notes.md
echo claude > agents/reviewer.md
echo claude > claude/CLAUDE.md
echo codex > codex/agents/reviewer.toml
echo codex > codex/AGENTS.md
echo opencode > opencode/agents/reviewer.md
echo opencode > opencode/AGENTS.md
echo "about this repo" > CLAUDE.md
echo "about this repo" > AGENTS.md
git add .
git commit -qm first
