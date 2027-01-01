#!/bin/bash

# Runs for the 'unreachable_repo' scenario. It only gets here if the container starts anyway.

set -e

source dev-container-features-test-lib

check "nothing is left behind" bash -c "[ -z \"\$(ls -A ~/.config/agent-skills)\" ] && ! test -e ~/.agents"
check "it succeeds with a warning" bash -c "agent-skills-update 2>&1 | grep -q 'could not clone https://127.0.0.1:9/skills.git'"
check "it does not print the token" bash -c "! agent-skills-update 2>&1 | grep -q secret-token"

# git prints a token that is the user name when a server refuses it. The %0a makes git repeat the URL
# without such a server.
export AGENT_SKILLS_REPO=https://secret-token@127.0.0.1:9/skills%0a.git
check "run with a token as the user name" bash -c "agent-skills-update > /tmp/update.log 2>&1"
check "it does not print that token" bash -c "! grep -q secret-token /tmp/update.log"
check "it prints git's error" grep -q "cannot be parsed: https://127.0.0.1:9/skills%0a.git" /tmp/update.log

# A / that isn't encoded as %2F. Git then takes it for the end of the host, and repeats the whole URL.
export AGENT_SKILLS_REPO=https://user:secret/token@127.0.0.1:9/skills.git
check "run with a / in the password" bash -c "agent-skills-update > /tmp/update.log 2>&1"
check "it does not print that password" bash -c "! grep -q secret /tmp/update.log"
check "it still names the repo" grep -q "could not clone https://127.0.0.1:9/skills.git" /tmp/update.log

export AGENT_SKILLS_REPO="https://user:secret/to ken@127.0.0.1:9/skills.git"
check "run with a space in the URL" bash -c "agent-skills-update > /tmp/update.log 2>&1"
check "it only says that there is a space" bash -c "grep -q 'has a space in it' /tmp/update.log && ! grep -qE 'secret|ken@' /tmp/update.log"

reportResults
