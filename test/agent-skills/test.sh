#!/bin/bash

# Runs against an auto-generated devcontainer.json that includes the 'agent-skills' feature with no
# options. It makes its own repo, so it needs no network.
#
# Run it locally with:
#   devcontainer features test -f agent-skills --skip-scenarios -i mcr.microsoft.com/devcontainers/base:ubuntu .

set -e

source dev-container-features-test-lib

clone="$HOME/.config/agent-skills/repo"
skills="$HOME/.agents/skills"
export AGENT_SKILLS_REPO=/tmp/origin

commit() { git -C /tmp/origin add . && git -C /tmp/origin commit -qm "$1"; }
update() { agent-skills-update > /tmp/update.log 2>&1; }

check "nothing is created without a repo" bash -c "! test -e ~/.config/agent-skills && ! test -e ~/.agents"
check "says how to set a repo" bash -c "AGENT_SKILLS_REPO= agent-skills-update | grep -q AGENT_SKILLS_REPO"

bash make-repo.sh /tmp/origin
check "first run" update
check "skills are linked" bash -c "grep -q first $skills/one/SKILL.md && grep -q first $skills/two/SKILL.md"
check "a folder without SKILL.md is not linked" test ! -e "$skills/no-skill"
check "no files for agents that were not asked for" bash -c "! test -e ~/.claude && ! test -e ~/.codex && ! test -e ~/.config/opencode"

echo "second version" > /tmp/origin/skills/one/SKILL.md
mkdir /tmp/origin/skills/three && echo new > /tmp/origin/skills/three/SKILL.md
rm -r /tmp/origin/skills/two
commit second
check "second run" update
check "a changed skill is updated" grep -q second "$skills/one/SKILL.md"
check "a new skill is linked" test -e "$skills/three/SKILL.md"
check "the link of a removed skill is gone" test ! -L "$skills/two"

echo edited > "$clone/skills/one/SKILL.md"
echo "third version" > /tmp/origin/skills/three/SKILL.md
commit third
check "run with an uncommitted edit" update
check "the edit is kept" grep -q edited "$skills/one/SKILL.md"
check "nothing is pulled over it" grep -q new "$skills/three/SKILL.md"
check "it says so" grep -q "uncommitted changes" /tmp/update.log
git -C "$clone" checkout -q .

rm "$skills/one" && mkdir "$skills/one" && echo mine > "$skills/one/SKILL.md"
ln -s /nowhere "$skills/foreign"
check "run with an own skill of the same name" update
check "the own skill is kept" grep -q mine "$skills/one/SKILL.md"
check "it says so" grep -q "$skills/one already exists" /tmp/update.log
check "a link of something else is kept" test -L "$skills/foreign"

check "without a repo it updates the clone that is there" bash -c "unset AGENT_SKILLS_REPO; agent-skills-update | grep -q 'Agent skills: 1 linked'"

export AGENT_SKILLS_REPO=https://user:secret-token@127.0.0.1:9/other.git
check "run with another repo" update
check "the clone keeps its address" test "$(git -C "$clone" config remote.origin.url)" = /tmp/origin
check "it says how to switch" grep -q "is a clone of /tmp/origin, not of https://127.0.0.1:9/other.git" /tmp/update.log
export AGENT_SKILLS_REPO=/tmp/origin

echo ignored > "$clone/.git/info/exclude" && touch "$clone/skills/three/ignored"
git -C /tmp/origin rm -qr skills/three && git -C /tmp/origin commit -qm "no three"
check "run after removing a skill that has ignored files" update
check "its link is gone" test ! -L "$skills/three"

rm -rf "$clone" "$skills"
for i in $(seq 20); do mkdir -p "/tmp/origin/skills/many-$i" && echo many > "/tmp/origin/skills/many-$i/SKILL.md"; done
commit many
agent-skills-update & agent-skills-update & wait
check "two runs at once leave the clone clean" test -z "$(git -C "$clone" status --porcelain)"
check "two runs at once link everything" test "$(find -L "$skills" -name SKILL.md | wc -l)" -eq 21

printf '#!/bin/sh\necho "$@" > /tmp/ssh.log\nexit 1\n' > /tmp/fake-ssh && chmod +x /tmp/fake-ssh
printf '[core]\n\tsshCommand = /tmp/fake-ssh\n' > /tmp/included && git config --global include.path /tmp/included
rm -rf "$clone"
check "run with an SSH URL" bash -c "AGENT_SKILLS_REPO=ssh://git@127.0.0.1/x.git agent-skills-update"
check "it uses the SSH command from the git config and never asks for input" grep -q "BatchMode=yes" /tmp/ssh.log

rm -rf "$clone" && mkdir "$clone"
check "a folder that is not a clone is left alone" bash -c "agent-skills-update 2>&1 | grep -q 'not a git repo' && test -d $clone"

reportResults
