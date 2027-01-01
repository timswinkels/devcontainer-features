
# Agent skills from a git repo (agent-skills)

Clones a git repo with your agent skills when you open the container, keeps it up to date, and links the skills for Claude Code, Codex, opencode and other coding agents.

## Example Usage

```json
"features": {
    "ghcr.io/timswinkels/devcontainer-features/agent-skills:1": {}
}
```

## Options

| Options Id | Description | Type | Default Value |
|-----|-----|-----|-----|
| repo | Git URL of the repo with your skills in skills/<name>/. The environment variable AGENT_SKILLS_REPO wins over it. This value ends up in the image, so don't put a password or token in it. | string | - |
| agents | Agents that also get their own files from the repo, such as subagents and global instructions: claude, codex and opencode, separated by commas. Claude Code needs this for skills too. | string | - |

## About this feature

Keep your agent skills in one git repo, and get them in every dev container. The feature clones the repo when the container starts, and links what's in it into the config folders of your coding agents.

- **At build time** it only installs the script `agent-skills-update`, plus `git`, an SSH client and CA certificates if they're missing. It doesn't need Node.
- **On every `devcontainer up`**, and every time VS Code attaches, that script clones or pulls the repo and updates the links. This also happens when the container is already running.

Only use a repo you trust. Your agents follow the instructions in it, and skills can contain scripts.

## What gets linked

Only `skills/<name>/SKILL.md` is needed. The [skills CLI](https://www.skills.sh) reads the same layout, so one repo works with both.

| In your repo | Linked to | When |
| --- | --- | --- |
| `skills/<name>/` | `~/.agents/skills/`, which Codex, opencode, Cursor, Gemini CLI, Copilot and Pi read | always |
| `skills/<name>/`, `agents/*.md`, `claude/CLAUDE.md` | `$CLAUDE_CONFIG_DIR`, or `~/.claude` | `agents` has `claude` |
| `codex/agents/*.toml`, `codex/AGENTS.md` | `$CODEX_HOME`, or `~/.codex` | `agents` has `codex` |
| `opencode/agents/*.md`, `opencode/AGENTS.md` | `$XDG_CONFIG_HOME/opencode`, or `~/.config/opencode` | `agents` has `opencode` |

- Claude Code doesn't read `~/.agents/skills`, so it needs `"agents": "claude"` to see the skills at all.
- A `CLAUDE.md` or `AGENTS.md` in the root of the repo is not linked, because that's normally about the repo itself.
- A file or skill that's already there is never replaced. You get a warning instead.
- When you delete something from the repo, its link goes too.

## Setting the repo

Use the `repo` option for a repo that everybody on the project can read:

```jsonc
"features": {
    "ghcr.io/timswinkels/devcontainer-features/agent-skills:1": {
        "repo": "https://github.com/you/your-skills",
        "agents": "claude,codex"
    }
}
```

For your personal repo, set the variable `AGENT_SKILLS_REPO` instead. It wins over the option, and it keeps the URL out of the image and the project's files. With the devcontainer CLI:

```sh
devcontainer up --workspace-folder . --remote-env AGENT_SKILLS_REPO=git@github.com:you/your-skills.git
```

Without either, the feature updates the clone it already has, or does nothing.

## Private repos

If `git clone <url>` works in the container without asking for anything, the feature works too:

- **SSH URL:** the container needs your ssh-agent. VS Code shares it by itself. With the devcontainer CLI, mount its socket and set `SSH_AUTH_SOCK`. The host keys of github.com and gitlab.com are included. For another server, add its key to `~/.ssh/known_hosts` or `/etc/ssh/ssh_known_hosts`.
- **HTTPS URL:** the container needs a git login, for example from `gh auth setup-git`. VS Code shares the one from your computer.

Don't put a password or token in the URL: it's stored in the clone, and with the `repo` option also in the image.

VS Code hasn't been tested. The devcontainer CLI has.

## Updating and editing

The clone is in `~/.config/agent-skills/repo`, or in `$XDG_CONFIG_HOME` if that's set. The links point into it, so you can edit a skill there, commit and push.

- Run `agent-skills-update` to pull right away.
- While the clone has uncommitted changes, it isn't updated.
- **Push your changes before you rebuild the container**, or put `~/.config` on a volume. Otherwise they're gone.
- To switch to another repo, push your changes, remove the clone and start the container again. The feature never changes the address of a clone that's already there.

## Good to know

- **A problem never stops the container from starting.** The script warns and carries on, and gives up on a server after 2 minutes. If you don't see your skills, run `devcontainer up` again, with the same `--remote-env` if you use one, and read its output.
- When Docker itself restarts a container, for example with `docker start`, nothing is updated until the next `devcontainer up` or attach.
- If you mount `~/.claude` or another config folder from your computer, the links also show up there, and they don't work outside the container. Leave that agent out of `agents`.


---

_Note: This file was auto-generated from the [devcontainer-feature.json](https://github.com/timswinkels/devcontainer-features/blob/main/src/agent-skills/devcontainer-feature.json).  Add additional notes to a `NOTES.md`._
