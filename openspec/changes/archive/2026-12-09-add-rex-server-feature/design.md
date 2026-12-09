# Design

## Context

See proposal.md (Why) for motivation. This section records the review of the current `src/rex/` and the facts the design rests on.

Sources:
- [R1] https://www.superlogical.com/rex/docs/linux/installation
- [R2] https://www.superlogical.com/rex/docs/linux/remote-access.md
- [R3] https://www.superlogical.com/rex/docs/linux/server-modes.md
- [F1] https://containers.dev/implementors/features/
- [F2] https://containers.dev/implementors/features-distribution/
- [F3] https://containers.dev/implementors/json_reference/ and /spec/
- [P] Probe of Rex 1.0.1 (stable, commit fd6318a) on 2026-12-08. Runs: `ubuntu:24.04` and `alpine:3.21` on arm64, plus `devcontainer features test` on `mcr.microsoft.com/devcontainers/base:ubuntu`.

### Review of the current feature

| # | Finding | Evidence | Severity |
|---|---|---|---|
| 1 | The host can't connect at all out of the box. The server listens only on Unix sockets, which don't cross the Docker Desktop VM. The docs point to SSH but don't say how to publish the port, install a key, or handle host-key churn. | R2 ("listens only on Unix sockets on that machine by default"). NOTES.md | High: the stated goal is not met |
| 2 | The `nohup rex server start &` wrapper isn't needed. `rex server start` detaches itself: the server reparents to PID 1 and survives its caller. | P: `ps` shows ppid 1 after `su -c 'sh -c "rex server start"'` exits, and the same after `devcontainer features test` | Low |
| 3 | `/tmp/rex-server-<user>.log` captures only the launcher's one line. The server writes its log to `~/.local/state/rex/servers/<hash>.log`, which `rex server logs` reads. | P: `rex server status` shows `log: …/servers/<hash>.log` | Medium: misleading for debugging |
| 4 | `rex server start` exits 0 and changes nothing when a server is already running, even if you asked for other listeners. The current script never checks the result. | P: second `start` printed the same pid. `rex server start --help`: "Start options apply only to a new server" | Medium (High once there's an HTTP mode) |
| 5 | No terminfo. `--tarball` installs only the binary, so `xterm-rex` is missing and terminals fall back to another TERM. | R1. `rex terminfo setup --help` | Medium |
| 6 | Tests grep the generated script for `START_SERVER="true"`. Nothing checks that a server actually runs. | test/rex/*.sh | Medium |
| 7 | No Alpine scenario, though the feature claims Alpine support. | test/rex/scenarios.json. P: Alpine 3.21 works with the stock tarball (musl build). No extra PAM package was needed for `rex version` or `rex server start`. | Low |
| 8 | `installsAfter` lists common-utils but not sshd, and SSH is the documented path. | devcontainer-feature.json | Low |
| 9 | README describes a `.github` release workflow and a repo dev container that don't exist in this checkout (not a git repo). | `ls -la` | Out of scope, noted |
| 10 | No `keywords`, and option docs don't say that `startServer` has no effect on Rex's own autostart. | F1 property list | Low |

Things the current feature already gets right:
- It runs as root and checks for it.
- It maps options to the upper-cased env vars `CHANNEL` and `STARTSERVER` (F1 normalization rule).
- It uses `postStartCommand`, which runs on every start as the remote user (F3).
- It writes the start script to `/usr/local/share/…`, the pattern F1 recommends.
- It installs into `/usr/local/bin`, which is on sshd's default PATH, so SSH sessions find `rex` (R2).
- It installs only missing prerequisites.

### Facts the design depends on (verified in P)

- Socket without `XDG_RUNTIME_DIR`: `~/.local/state/rex/run/server.sock`.
- `--extra-listen :7297 --allow-anonymous` binds `[::]:7297`. `rex server status` lists it as `listener: :7297 at [::]:7297 (tcp, anonymous)`, and `rex -S http://127.0.0.1:7297 ls` works.
- After `kill -9`, the stale socket doesn't block the next `rex server start`.
- `rex terminfo setup` has a `--system` mode. It writes `/usr/share/terminfo` and `/etc/ssh/ssh_config.d/50-rex.conf`, needs root, and supports `--entry-only`. After running it as root, `rex terminfo status` as a non-root user reports "a terminal started here is given TERM=xterm-rex", with or without an ssh client installed.
- The devcontainer CLI does not enforce option `enum`s. The value reaches `install.sh` unchanged.
- `devcontainer features test` runs the feature's `postStartCommand` before `test.sh`. The test runs as the remote user (`vscode`).
- A feature can't declare `forwardPorts`, `appPort` or `portsAttributes` (F3 merge table).
- On macOS, `devcontainer features test` needs `TMPDIR` on a Docker-shared path. Its default under `/var/folders` fails with "bind source path does not exist".

## Goals / Non-Goals

**Goals:**
- The host's Rex app connects with one documented `devcontainer.json` per mode, using the devcontainer CLI.
- The server state after `postStartCommand` is deterministic: running, with exactly the listeners the mode needs, or a loud failure.
- Every spec scenario that can be automated is covered by `devcontainer features test`.

**Non-Goals:**
- Built-in Tailscale (`--tailscale`).
- Persisting Rex sessions or state across container rebuilds. That would need a `mounts` volume and `--state-dir`, a possible follow-up.
- Pinning an exact Rex version, which the upstream installer doesn't support.
- Setting up sshd or authorized keys from this feature.
- VS Code `forwardPorts` guidance beyond one sentence. The user's tool is the devcontainer CLI.
- Fixing the missing CI or release workflow (finding 9).

## Decisions

### D1. One `connection` enum (`ssh` | `http`), default `ssh`
The choice between SSH and anonymous HTTP is a security trade-off, so it needs an explicit, named option.
- Default `ssh`: it opens no new network surface and keeps today's behavior.
- Alternative: a boolean `allowAnonymousHttp`. Rejected because it doesn't leave room for a third mode (Tailscale) without another breaking option.
- Alternative: Tailscale mode now. Deferred: it needs auth-key handling and node state persistence.

### D2. Keep `postStartCommand` plus a generated script, drop `nohup`
- `postStartCommand` runs as the remote user on every start (F3), and `rex server start` already detaches (P).
- Alternative: the feature `entrypoint`. Rejected because it runs as the container's entrypoint user (often root). Its user and chaining aren't defined in the spec (F3), and it would need `su` and a hand-written wait.
- The generated script keeps the build-time option values (`START_SERVER`, `CONNECTION`, `HTTP_PORT`) baked in, as today.

### D3. Guarantee listeners by inspecting, then restarting if needed
The script does three things:
1. Builds the desired start flags.
2. Runs `rex server start <flags>`.
3. Reads `rex --autostart=false server status`. If HTTP mode is wanted and no `tcp` listener on `HTTP_PORT` is listed, it runs `rex server stop`, starts again, and re-checks. A second miss is a failure.

Prefer `rex server status --json` if it exists in the current release; otherwise parse the text `listener:` lines (see Open Questions).

Alternative: set `REX_AUTOSTART=0` through `containerEnv` so nothing can auto-start a server before us. Rejected because it also turns off SSH-initiated autostart (R3) and changes how `rex` behaves for the user everywhere.

Restarting only happens at container start. The only sessions it can end are ones a lifecycle command created moments earlier. The script prints that it restarted the server.

### D4. Fail loud on start or listener failure
A non-zero exit from the feature's `postStartCommand` stops later lifecycle commands, including the user's own `postStartCommand` (F3). We accept that because the user explicitly asked for a listener, and a dev container that silently can't be reached is worse.
- On failure the script prints the cause, the port, and the last lines of `rex server logs`.
- Alternative: warn and exit 0. Rejected because it hides the exact failure (finding 4) this change fixes.
- In `ssh` mode only "server not running" counts as a failure.

### D5. Listen on all container interfaces, and secure the host side in the docs
Docker's port publishing forwards to the container's interface, so `--extra-listen :<port>` (all interfaces) is required. Loopback-only (`127.0.0.1:<port>`) would break `appPort`. Host exposure is limited by publishing as `"appPort": ["127.0.0.1:7297:7297"]`.
- Residual exposure: other containers on the same Docker network can reach the port. This is disclosed in the docs (spec `rex-host-access`).

### D6. Validate every option at build time in `install.sh`
The devcontainer CLI does not enforce `enum`. It passes `"channel": "nightly"` straight through as `CHANNEL=nightly`, and only Rex's installer rejected it (P). So `install.sh` checks `CHANNEL` and `CONNECTION` against their allowed values. In `http` mode it also checks that `HTTPPORT` is a whole number from 1 to 65535. `httpPort` is a `string`, because F1 allows only `string` and `boolean`. All of these run before anything is downloaded.
- Option values are fixed at build time, so a bad value fails one build with a clear message.
- Alternative: validate at start time. Rejected because every container start would fail instead of one build.

### D7. Terminfo at build time with `--system`
`install.sh` runs `rex terminfo setup --system` as root when `INSTALLTERMINFO=true`. This covers root and every user, including programs started through `sudo`/`su`, and needs no per-user step at start. If it fails (for example an OpenSSH client older than 7.8 rejects the guard), retry with `--system --entry-only` and print a warning. The build doesn't fail for terminfo.
- Alternative: per-user `rex terminfo setup` in `postStartCommand`. Rejected because it writes into the user's `~/.ssh/config` on every start and runs late.

### D8. `installsAfter` sshd, no `dependsOn`
Ordering matters only when both features are present. A hard dependency would force sshd onto `http` users.

### D9. Version 1.1.0
All option changes are additive, and defaults keep the current behavior (`ssh`, server on). Adding terminfo by default changes the image slightly, but no user configuration breaks.

### D10. Tests drive real behavior
- `test.sh` and the scenario scripts call `rex --autostart=false server status` (so the test itself never starts a server), inspect `listener:` lines, and run `rex -S http://127.0.0.1:<port> ls`.
- They check terminfo by file presence (`/usr/share/terminfo/x/xterm-rex`), because `infocmp` isn't in every base image.
- An extra scenario starts a dummy listener on the port in `onCreateCommand` to cover D4, if the test harness can express it. Otherwise that scenario is checked by hand (see tasks).

## Risks / Trade-offs

- [The anonymous HTTP listener is a full remote shell] → Default stays `ssh`. The warning sits next to the option and in NOTES.md, and the docs publish only on `127.0.0.1`.
- [`rex server status` text format changes between Rex releases] → Use `--json` if it exists. Tests on the `preview` channel catch drift early.
- [Unpinned Rex version makes builds non-reproducible] → Documented limitation. Users who need stability stay on `stable`.
- [Fail-loud blocks the user's own `postStartCommand` when the port is taken] → The message says which port, and NOTES.md explains changing `httpPort` or the host mapping.
- [Restarting a pre-existing server ends sessions an earlier lifecycle command created] → Happens only at container start, only when listeners are missing, and the script reports it.
- [Session state is lost on rebuild] → Documented. A follow-up can add a state volume.
- [Untested on Podman, Colima or OrbStack] → They are out of scope for this change. The docs say they were tested with Docker Desktop.

## Migration Plan

- Existing users of `rex:1` with no options get the same behavior plus terminfo. Users with `startServer: false` see no change.
- Users who used the old `/tmp/rex-server-<user>.log` should use `rex server logs`. The release notes in NOTES.md say so.
- Rollback: pin `ghcr.io/timswinkels/devcontainer-features/rex:1.0.0`.

## Open Questions

Both were answered during implementation (2026-12-08):

- `rex server status --json` exists in 1.0.1. It lists `listeners[]` with `endpoint` (for example `":7297"`), `transport` and `admission`, and the start script checks it.
- The devcontainer CLI passes `"appPort": ["127.0.0.1:7297:7297"]` through unchanged. `docker port` shows `127.0.0.1:7297`, and the Mac host connected.

Also learned: the sshd feature generates host keys at image build. Recreating the container keeps them, and rebuilding the image changes them. A bare `ssh://user@localhost:2222` address fails host-key verification when there is no terminal to ask, so the docs use a `~/.ssh/config` alias.
