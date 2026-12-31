# Proposal

## Why

Agent skills live in a git repo, but every new dev container starts without them. The dotfiles solve this with a function in `dc.zsh` that clones the repo through `docker exec`. That only works with those dotfiles, only for Claude Code, and has no tests.

A feature can do the same for any container, any repo and more agents.

## What Changes

- Add a new feature `src/agent-skills` (`ghcr.io/timswinkels/devcontainer-features/agent-skills`), version `1.0.0`.
- At build time it installs a script, `agent-skills-update`, and the tools it needs: git, an SSH client and CA certificates.
- `postAttachCommand` runs that script on every `devcontainer up`. It clones or pulls the repo and links its content into the agents' config folders.
- Add a `repo` option, and the variable `AGENT_SKILLS_REPO` that wins over it.
- Add an `agents` option for the files that differ per agent: `claude`, `codex` and `opencode`.
- Add docs, tests, and `agent-skills` in the CI test matrix.
- Follow-up after the first release, outside this repo: replace `_dc_claude_skills` in `devcontainer-dotfiles` with this feature.

## Capabilities

### New Capabilities

- `agent-skills-sync`: Getting the repo into the container and keeping its links up to date: when it runs, which repo, what is linked where, and what is never touched.
- `agent-skills-feature-quality`: Feature metadata, user docs, and the tests and CI that guard the behavior.

### Modified Capabilities

None.

## Impact

- New: `src/agent-skills/`, `test/agent-skills/`
- Changed: `README.md`, `.github/workflows/test.yaml`
