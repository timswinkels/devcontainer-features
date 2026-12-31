# Tasks

## 1. Feature (spec: agent-skills-sync)

- [x] 1.1 Metadata, `install.sh` and `agent-skills-update.sh`
- [x] 1.2 Try it for real with a local copy of the feature. Result (2026-12-31, arm64, devcontainer CLI 0.86.1):
  - A private GitHub repo over SSH on `base:ubuntu`, and a public one over HTTPS on `debian:bookworm-slim`. Both linked their skills on the first `up`, on a second `up` of the running container, and after `docker stop`.
  - `install.sh` and the script also work on plain `alpine:3.21` and `fedora:43`. `agents: claude,cursor` fails the build and names `cursor`.
  - Codex 0.180.0 and opencode 1.19.6 list the linked skill and subagent. Codex also loads the linked `AGENTS.md`.

## 2. Tests, docs and CI (spec: agent-skills-feature-quality)

- [x] 2.1 `test/agent-skills/`: default test on ubuntu and debian, and six scenarios. All pass.
- [x] 2.2 `NOTES.md`, the README entry and the CI matrix

## 3. Review

- [x] 3.1 One review round. Fixed: two attaches at once left the clone dirty, `core.sshCommand` was ignored outside `~/.gitconfig`, links of removed skills could stay, and a changed URL could change the origin of the clone. Result (2026-12-31): 40 pairs of simultaneous runs each on `base:ubuntu`, `alpine:3.21` and `ubuntu:20.04` (git 2.25.1) leave no dirty clone, and a diverged local commit is kept.
  - Checked by hand, because the test tool can't: the build failure for an unknown agent, and the hook on a running container.
