#!/bin/bash

# Runs for the 'clone_on_start' scenario: postAttachCommand clones the repo from the option.

set -e

source dev-container-features-test-lib

check "the skill is there after the start" grep -q one "$HOME/.agents/skills/one/SKILL.md"
check "the clone belongs to the remote user" test -O "$HOME/.config/agent-skills/repo"
check "the variable wins over the option" bash -c "rm -rf ~/.config/agent-skills && bash make-repo.sh /tmp/other && AGENT_SKILLS_REPO=/tmp/other agent-skills-update && grep -q first ~/.agents/skills/two/SKILL.md"

reportResults
