# Design

## Context

See proposal.md for the motivation and the specs for the requirements. Facts were checked on 2026-12-31:

- [C] The source of the devcontainer CLI 0.86.1. `postStartCommand` runs once per container start. `postAttachCommand` runs on every `up`, also when the container already runs. Both get the values of `--remote-env` and run as the remote user, after the dotfiles are installed. A lifecycle command that fails makes `up` fail.
- [S] The source of the skills CLI 1.13.1 (`src/agents/definitions.ts`): Codex, opencode, Cursor, Gemini CLI, Copilot and Pi share `~/.agents/skills`. Claude Code uses `$CLAUDE_CONFIG_DIR/skills`.
- [P] A probe with Codex 0.180.0 and opencode 1.19.6: both load skills and subagents through links, and Codex loads a linked `AGENTS.md`.

## Decisions

### D1: Clone at attach, not at build
A build has no ssh-agent and no git login, and a clone in the image would be outdated on the next day. `postAttachCommand` covers container starts and every later `up` [C], so no second hook is needed.

### D2: Plain git instead of the skills CLI
The skills CLI needs Node 22.20 or newer, and only installs skills. Subagents and instructions would need a clone anyway. It also doesn't remove global skills that are gone from the repo. We keep its repo layout, so a repo works with both.

### D3: Links into one clone
Links make an edit in the clone visible at once, and let the user commit it. The clone is in `$XDG_CONFIG_HOME/agent-skills/repo`, because no single agent owns it.

### D4: No token option
Option values end up in the image. Whatever makes `git clone` work in the container also works here.

### D5: Per-agent files only on request
Shared skills need no choice [S]. Subagents and instructions have a different format per agent, so they're read from separate places in the repo and only linked for the agents in the `agents` option.

### D6: Never fail, never overwrite
A failing hook stops `devcontainer up` [C], so the script warns and exits 0. It only removes links that point into its own clone. It also never changes the origin of a clone: that could send a later push to the wrong repo.

## Risks / Trade-offs

- A `docker start` outside the devcontainer tooling runs no hook → documented.
- The user's edits in the clone are lost on a rebuild unless `~/.config` is on a volume → documented.
- Whoever can push to the repo controls the agents in the container → documented. Users should only use a repo they trust.
