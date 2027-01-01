# Dev Container Features

A collection of [Dev Container Features](https://containers.dev/implementors/features/) by Tim Swinkels. The layout follows the official [devcontainers/feature-starter](https://github.com/devcontainers/feature-starter) template.

## Features

### `rex`

Installs [Rex](https://www.superlogical.com/rex) from Superlogical and starts a Rex server when you open the container, so the Rex app on your machine can connect to it. This is a community feature. It is not made or supported by Superlogical.

With `connection: "http"` the server listens on a port the Rex app can reach directly:

```jsonc
{
    "image": "mcr.microsoft.com/devcontainers/base:ubuntu",
    "features": {
        "ghcr.io/timswinkels/devcontainer-features/rex:1": {
            "connection": "http"
        }
    },
    // Publish on 127.0.0.1 only: the HTTP listener has no authentication.
    "appPort": ["127.0.0.1:7297:7297"]
}
```

Then add `http://localhost:7297` in the Rex app (**Add Remote Host…**). The default, `connection: "ssh"`, opens no port and connects through the `sshd` feature instead, which needs Debian or Ubuntu. NOTES.md has a full example for each mode.

> **Warning:** in `http` mode, anything that can reach the port gets a shell as the container user. Always publish the port with the `127.0.0.1:` prefix, because `"7297:7297"` listens on every address of your computer.

| Option | Description | Type | Default |
| --- | --- | --- | --- |
| `channel` | Rex release channel to install: `stable`, `preview` or `snapshot`. | string | `stable` |
| `startServer` | Start a Rex server as the remote user when a dev container tool starts the container. | boolean | `true` |
| `connection` | How your machine reaches the server: `ssh` (no network listener) or `http` (unauthenticated listener on `httpPort`). | string | `ssh` |
| `httpPort` | Port inside the container for `connection: "http"`. | string | `7297` |
| `installTerminfo` | Install Rex's `xterm-rex` terminfo entry for every user, and an SSH setting that keeps `ssh` from sending that name to hosts without the entry. | boolean | `true` |

See [src/rex/NOTES.md](src/rex/NOTES.md) for details.

### `neovim`

Installs the official prebuilt [Neovim](https://neovim.io) release for x86_64 or arm64, after checking its SHA-256 against the one Neovim or GitHub publishes. It doesn't compile Neovim, so builds are fast and no compiler toolchain ends up in the image.

```jsonc
{
    "image": "mcr.microsoft.com/devcontainers/base:ubuntu",
    "features": {
        "ghcr.io/timswinkels/devcontainer-features/neovim:1": {
            "version": "stable"
        }
    }
}
```

| Option | Description | Type | Default |
| --- | --- | --- | --- |
| `version` | Neovim release to install: `stable`, `nightly`, or an exact version `X.Y.Z` (0.10.4 or later). | string | `stable` |

It needs a glibc-based image with a recent glibc (2.34 or newer for Neovim 0.13). Alpine and other musl images aren't supported. See [src/neovim/NOTES.md](src/neovim/NOTES.md) for details.

### `agent-skills`

Clones a git repo with your agent skills when the container starts, keeps it up to date, and links the skills for your coding agents. Works with public and private repos, and doesn't need Node.

```jsonc
{
    "image": "mcr.microsoft.com/devcontainers/base:ubuntu",
    "features": {
        "ghcr.io/timswinkels/devcontainer-features/agent-skills:1": {
            "repo": "https://github.com/you/your-skills",
            "agents": "claude"
        }
    }
}
```

| Option | Description | Type | Default |
| --- | --- | --- | --- |
| `repo` | Git URL of the repo with your skills in `skills/<name>/`. The variable `AGENT_SKILLS_REPO` wins over it. | string | |
| `agents` | Agents that also get their own files from the repo, such as subagents and global instructions: `claude`, `codex` and `opencode`, separated by commas. Claude Code needs this for skills too. | string | |

See [src/agent-skills/NOTES.md](src/agent-skills/NOTES.md) for the repo layout and private repos.

## Other features I use

[jsburckhardt/devcontainer-features](https://github.com/jsburckhardt/devcontainer-features) has an excellent list of features for command-line tools. These are the ones I use by default:

- [`delta`](https://github.com/jsburckhardt/devcontainer-features/tree/main/src/delta): syntax-highlighting pager for git diffs
- [`fd`](https://github.com/jsburckhardt/devcontainer-features/tree/main/src/fd): fast, user-friendly alternative to `find`
- [`fzf`](https://github.com/jsburckhardt/devcontainer-features/tree/main/src/fzf): fuzzy finder
- [`lazygit`](https://github.com/jsburckhardt/devcontainer-features/tree/main/src/lazygit): terminal UI for git
- [`ripgrep`](https://github.com/jsburckhardt/devcontainer-features/tree/main/src/ripgrep): fast recursive search that respects `.gitignore`
- [`zoxide`](https://github.com/jsburckhardt/devcontainer-features/tree/main/src/zoxide): smarter `cd`

My full set of default features is in my [devcontainer-dotfiles](https://github.com/timswinkels/devcontainer-dotfiles/blob/main/features.json).

## Repo and feature structure

Each feature has its own folder under `src`, with at least a `devcontainer-feature.json` and an `install.sh` entrypoint script. Tests live in a matching folder under `test`.

```
├── src
│   ├── agent-skills
│   │   └── ...                      # same layout as rex
│   ├── neovim
│   │   ├── devcontainer-feature.json
│   │   ├── install.sh
│   │   └── NOTES.md
│   └── rex
│       ├── devcontainer-feature.json
│       ├── install.sh
│       └── NOTES.md
└── test
    ├── _global
    │   └── bad-values.sh            # bad option values, for every feature
    ├── agent-skills
    │   └── ...                      # same layout as rex
    ├── neovim
    │   └── ...                      # same layout as rex
    └── rex
        ├── scenarios.json
        ├── test.sh                  # default options
        └── <scenario>.sh            # one per scenario in scenarios.json
```

## Testing

Open this repo in its dev container (it has Docker and the devcontainer CLI), then run the tests for one feature (`rex`, `neovim` or `agent-skills`):

```sh
# Auto-generated test against one base image
devcontainer features test -f neovim --skip-scenarios -i mcr.microsoft.com/devcontainers/base:ubuntu .

# Scenario tests from test/neovim/scenarios.json
devcontainer features test -f neovim --skip-autogenerated .
```

On macOS, the devcontainer CLI's default temp folder (under `/var/folders`) is not shared with Docker Desktop, and the test fails with "bind source path does not exist". Point `TMPDIR` at a shared folder:

```sh
mkdir -p ~/.cache/dctest
TMPDIR=~/.cache/dctest devcontainer features test -f neovim -i mcr.microsoft.com/devcontainers/base:ubuntu .
```

To check that the features refuse bad option values, run `test/_global/bad-values.sh`. It needs only Docker, and runs each `install.sh` in throwaway containers without a network.

CI runs the feature tests on x86_64 and arm64, and `bad-values.sh` on x86_64 only. It also checks that every changed feature has a new version (see [Publishing](#publishing)). It does so on every push to `main`, on every pull request and before a release. It also runs once a week, because `rex` and `neovim` follow the newest release and can break without a change here. GitHub turns off the schedule after 60 days without activity in the repo. To turn it on again, open the **CI - Test Features** workflow in the **Actions** tab and enable it.

In CI, a `neovim` job can fail when nothing is wrong with the feature. Every `neovim` test build asks GitHub's API for a release without logging in, and GitHub limits those calls for each IP address. Check the log first. If it says `GitHub's API answered HTTP 403` or `HTTP 429`, run only the failed jobs again with `gh run rerun <id> --failed`. The new run can hit the limit again. You can rerun the failed jobs of a release too: when they pass, the run goes on to publish.

## Publishing

1. In the repo settings on GitHub, go to **Settings > Actions > General** and turn on **Allow GitHub Actions to create and approve pull requests**. The release workflow uses this to open a PR with the generated docs.
2. Run the **Release dev container features & Generate Documentation** workflow from the **Actions** tab, on the `main` branch. It runs all CI tests first, and publishes only when they pass.
3. Each feature is published to `ghcr.io/timswinkels/devcontainer-features/<feature>`. New packages on GHCR are private by default. To let others use it, open the package settings on GitHub and set its visibility to **Public**.

To release a change, raise the `version` in `src/<feature>/devcontainer-feature.json` and run the workflow again. Versions that already exist are not published again. So CI fails when a file in `src/<feature>` differs from the release with the same version. That includes `NOTES.md`, but not the generated `README.md`. To check it yourself, run `.github/scripts/check-versions.sh` in a clone with the full history and tags.
