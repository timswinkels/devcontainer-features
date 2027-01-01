# agent-skills-feature-quality Specification

## Purpose

Keeps the `agent-skills` feature conformant with the Dev Container Features spec, documented and portable, with tests that check what a user can observe.

## Requirements

### Requirement: Metadata and versioning
`src/agent-skills/devcontainer-feature.json` SHALL have `id` `agent-skills` and a semver `version`, starting at `1.0.0`. It SHALL NOT declare `dependsOn`. Each published change SHALL raise `version`. CI SHALL fail when a file in `src/agent-skills`, other than the generated `README.md`, differs from the release tag of the current `version`.

#### Scenario: First release
- **WHEN** the feature is published for the first time
- **THEN** `ghcr.io/timswinkels/devcontainer-features/agent-skills:1` resolves to `1.0.0`

#### Scenario: Forgotten version
- **WHEN** a file in `src/agent-skills` changes, such as `NOTES.md`, and `version` is already released
- **THEN** CI fails and says that `agent-skills` needs a higher version

### Requirement: Portable
The feature SHALL work with apt, apk, dnf and yum images, with GNU and BusyBox tools, and without Node.

#### Scenario: Slim image
- **WHEN** the image has no git, SSH client, CA certificates or Node
- **THEN** the build installs the first three, and the skills are linked

### Requirement: User documentation
`NOTES.md` SHALL cover the repo layout, both ways to set the repo, private repos, how to update and edit, and when nothing is updated. The repo `README.md` SHALL list the feature with an example and its options.

#### Scenario: Reader has a private repo
- **WHEN** a reader opens NOTES.md
- **THEN** it says what the container needs for an SSH and for an HTTPS URL

### Requirement: Tests without network or secrets
The tests SHALL use a local git repo, cover every requirement of `agent-skills-sync` that needs no remote server, and run in CI on x86_64 and arm64, on every push to `main`, on every pull request, once a week and before a release. The release SHALL publish only when they pass.

#### Scenario: Test run
- **WHEN** `devcontainer features test -f agent-skills .` runs without access to a private repo
- **THEN** every check passes

#### Scenario: Unknown agent
- **WHEN** `test/_global/bad-values.sh` runs, which CI does on x86_64
- **THEN** an unknown agent stops `install.sh` with an error that names it

### Requirement: Checks verified by hand
Two cases have no automated test. They SHALL be checked by hand when a change touches them:
- `devcontainer up` on a container that is already running
- the scenario SSH with an agent of `agent-skills-sync`

#### Scenario: Change to when the script runs
- **WHEN** a change touches the lifecycle commands in `devcontainer-feature.json`
- **THEN** `devcontainer up` on a running container has been checked before the release
