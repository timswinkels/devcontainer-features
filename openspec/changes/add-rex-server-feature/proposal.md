# Proposal

## Why

The `rex` feature in `src/rex/` installs Rex and starts a server, but the Rex app on the Mac host still can't connect to it. Rex listens only on a Unix socket by default, and that socket can't cross the Docker Desktop VM. The docs point users to SSH, but the feature doesn't set any of that up. A review against the Rex Linux docs, the Dev Container Features spec and a probe of Rex 1.0.1 in a container also found smaller defects: a redundant `nohup` wrapper, a log path that holds only launcher output, no terminfo, a silent no-op when a server is already running, and tests that only grep a generated script. This change writes down what the feature must do so it can be reworked against a clear contract.

## What Changes

- Add a `connection` option, `ssh` (default) or `http`, that picks how the host reaches the server:
  - `ssh`: no network listener. The host connects through the `sshd` feature with `ssh://<user>@localhost:<port>`. The docs describe what the user must add (sshd feature, published port, authorized key).
  - `http`: the server also listens on a TCP port (`--extra-listen :<port> --allow-anonymous`). The host connects with `http://localhost:<port>`. The docs carry a clear warning that the listener is unauthenticated and gives a full shell to anyone who can reach it.
- Add an `httpPort` option (default `7297`, Rex's default port).
- Add an `installTerminfo` option (default `true`). It installs Rex's `xterm-rex` terminfo entry system-wide at build time, which the `--tarball` install leaves out.
- Rework the start script:
  - Rely on `rex server start` detaching itself, and drop the `nohup … &` wrapper and the `/tmp` log.
  - Detect a running server that lacks the requested listener and restart it.
  - Fail with a clear message when the listener can't be brought up.
- Make the docs (NOTES.md, README) show how to publish the port with the devcontainer CLI. A feature can't declare `forwardPorts`/`appPort`, and the CLI only publishes ports, so the docs must bind them to `127.0.0.1`.
- Replace the grep-based tests with behavior tests: server is running after container start, HTTP listener answers, terminfo entry present, `startServer: false` leaves no server. Add an Alpine scenario.
- Keep `channel` and `startServer` with the same meaning. All option changes are additive, so the version goes to `1.1.0` (non-breaking).

## Capabilities

### New Capabilities

- `rex-install`: Installing the Rex binary, its prerequisites and its terminfo into the image at build time, across supported distros and architectures.
- `rex-server-lifecycle`: Starting the Rex server as the remote user at every container start, how it behaves when a server already exists, and how failures surface.
- `rex-host-access`: How the Rex app on the dev container's host reaches the in-container server (SSH or HTTP), the security of each mode, and the docs a user needs to wire it up.
- `rex-feature-quality`: Feature metadata, docs and the automated tests that guard the behaviors above.

### Modified Capabilities

None. The project has no OpenSpec specs yet.

## Impact

- `src/rex/devcontainer-feature.json`: new options, version bump, `installsAfter` gains `sshd`, keywords.
- `src/rex/install.sh`: terminfo install, generated start script rewritten, Alpine prerequisites.
- `src/rex/NOTES.md`, `README.md`: connection guide for the devcontainer CLI, security notes, known limitations.
- `test/rex/*`: new behavior tests and scenarios (`http_connection`, `alpine`, `no_terminfo`).
- No new runtime dependencies in the default (`ssh`) mode. `http` mode needs nothing beyond the `rex` binary.
- Out of scope:
  - The repo's missing `.github` release workflow and `.devcontainer` test environment, which `README.md` refers to.
  - Built-in Tailscale mode.
  - Pinning an exact Rex version, because `install.sh` only supports channels.
