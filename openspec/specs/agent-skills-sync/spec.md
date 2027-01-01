# agent-skills-sync Specification

## Purpose

Gets a git repo with agent skills into a dev container, keeps it up to date, and links its content for the user's coding agents, without ever getting in the way of the container or the user's own files.

## Requirements

### Requirement: Runs on every attach
The feature SHALL run `agent-skills-update` as the remote user through `postAttachCommand`. The build SHALL NOT access the repo.

#### Scenario: New container
- **WHEN** a container with a `repo` is created
- **THEN** the skills are linked once `devcontainer up` returns

#### Scenario: Running container
- **WHEN** `devcontainer up` runs again on a running container after a push to the repo
- **THEN** the pushed change is in the container

### Requirement: Repo selection
The script SHALL use `AGENT_SKILLS_REPO`, else the `repo` option, else the origin of the clone that is already there. With none of these it SHALL create nothing.

#### Scenario: Variable and option
- **WHEN** both are set
- **THEN** the variable is used

#### Scenario: Another repo than the clone
- **WHEN** the configured URL differs from the origin of the clone
- **THEN** the clone keeps its origin and is updated from there, and a warning says how to switch

#### Scenario: Two attaches at once
- **WHEN** two runs start at the same moment
- **THEN** the clone has no uncommitted changes afterwards, and all skills are linked

### Requirement: Private repos
The script SHALL use the git and SSH setup of the container, and SHALL include the host keys of github.com and gitlab.com. It SHALL NOT wait for input, and SHALL leave out credentials when it prints an http or https URL, also in git's errors.

#### Scenario: SSH with an agent
- **WHEN** the container has an ssh-agent with access to a private GitHub repo and no `known_hosts`
- **THEN** the repo is cloned

#### Scenario: Space in the URL
- **WHEN** an http or https URL has a space in it, which git refuses
- **THEN** the script says so without printing the URL, and doesn't use it

#### Scenario: Refused token
- **WHEN** the URL is `https://<token>@host/...` and the server refuses the token
- **THEN** the output has git's error, without the token

### Requirement: Shared skills
Every folder in `skills/` that has a `SKILL.md` SHALL be linked in `~/.agents/skills`.

#### Scenario: Folder without SKILL.md
- **WHEN** `skills/drafts/` has no `SKILL.md`
- **THEN** it isn't linked

### Requirement: Files per agent
For each agent in the `agents` option, the script SHALL link that agent's files into its config folder, and SHALL follow `CLAUDE_CONFIG_DIR`, `CODEX_HOME` and `XDG_CONFIG_HOME`:
- `claude`: the skills, `agents/*.md` and `claude/CLAUDE.md`
- `codex`: `codex/agents/*.toml` and `codex/AGENTS.md`
- `opencode`: `opencode/agents/*.md` and `opencode/AGENTS.md`

An unknown agent SHALL fail the build with a message that lists the accepted names.

#### Scenario: No agents set
- **WHEN** `agents` is empty
- **THEN** only the shared skills are linked

#### Scenario: Unknown agent
- **WHEN** `agents` is `claude,cursor`
- **THEN** the build fails, and the message names `cursor`

### Requirement: Existing files are safe
The script SHALL only remove links that point into its clone, and SHALL NOT replace anything. It SHALL NOT pull while the clone has uncommitted changes.

#### Scenario: Name already taken
- **WHEN** a skill, subagent or instructions file with the same name exists
- **THEN** it is kept, with a warning

#### Scenario: Removed from the repo
- **WHEN** a skill is deleted in the repo
- **THEN** its link is removed on the next run

### Requirement: Never blocks a start
The script SHALL exit 0 on every error, with a warning that names the cause.

#### Scenario: Server not reachable
- **WHEN** the repo can't be reached
- **THEN** `devcontainer up` succeeds, and no partial clone is left behind
