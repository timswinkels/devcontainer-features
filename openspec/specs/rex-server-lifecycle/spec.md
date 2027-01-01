# rex-server-lifecycle Specification

## Purpose

Keeps a personal Rex server running as the dev container's remote user for the life of each container start by a dev container tool, with the listeners the chosen connection mode needs. When it can't do that, it says so.

## Requirements

### Requirement: Server starts when a dev container tool starts the container
When `startServer` is `true` (the default), the feature SHALL start a Rex server through its `postStartCommand` each time a dev container tool starts the container, including after a stop or a restart. When Docker itself starts the container, the feature SHALL NOT start a server until the next `devcontainer up`.

#### Scenario: First start
- **WHEN** a container with the feature is created and started
- **THEN** `rex --autostart=false server status` run as the remote user exits 0 after the feature's `postStartCommand` has run

#### Scenario: Restart
- **WHEN** the container is stopped and started again with `devcontainer up`
- **THEN** a server is running again after `postStartCommand`

#### Scenario: Started by Docker itself
- **WHEN** Docker itself starts the container, for example with `docker restart`
- **THEN** the feature starts no server until the next `devcontainer up`
- **AND** that `devcontainer up` runs `postStartCommand`, although the container is already running

### Requirement: Server runs as the remote user
The server SHALL run as the dev container's remote user (`remoteUser`, or the container user when none is set), not as root unless that is the remote user. Its socket and state SHALL be in that user's default Rex locations.

#### Scenario: Non-root remote user
- **WHEN** the remote user is `vscode`
- **THEN** the server process runs as `vscode`
- **AND** its socket is `~vscode/.local/state/rex/run/server.sock` (no `XDG_RUNTIME_DIR` in the container)

### Requirement: Server outlives the start command
The server SHALL keep running after the `postStartCommand` process and its exec session exit.

#### Scenario: Lifecycle command finished
- **WHEN** `postStartCommand` has returned and the devcontainer tool has finished `up`
- **THEN** the server is still running and `rex server status` reports it

### Requirement: Server start can be turned off
When `startServer` is `false`, the feature SHALL NOT start a server at container start. `rex` itself SHALL still be installed, and Rex's own autostart behavior is left unchanged.

#### Scenario: Turned off
- **WHEN** the feature is installed with `"startServer": false` and the container starts
- **THEN** no Rex server process is running after `postStartCommand`

### Requirement: Requested listeners are guaranteed
After the start command succeeds, the running server SHALL have every listener that the `connection` mode needs. If a server is already running without them (for example one that an earlier lifecycle command auto-started), the feature SHALL stop it and start a new one with the right listeners, and print that it did so.

#### Scenario: Server auto-started earlier without the HTTP listener
- **GIVEN** `connection` is `http` and a server was auto-started by an `onCreateCommand` before the feature's `postStartCommand`
- **WHEN** the feature's `postStartCommand` runs
- **THEN** afterwards `rex server status` lists a TCP listener on the configured port
- **AND** the output says the earlier server was restarted

#### Scenario: Server already running with the right listeners
- **WHEN** a server with the required listeners is already running
- **THEN** the feature leaves it running unchanged and exits 0

### Requirement: Failures are reported, not hidden
If the server can't be started, or a required listener can't be bound (for example the port is in use), the start command SHALL exit non-zero with a message that names the cause and where to find the server log (`rex server logs`).

#### Scenario: Port already in use
- **GIVEN** `connection` is `http` and another process listens on the configured port
- **WHEN** the feature's `postStartCommand` runs
- **THEN** it exits non-zero
- **AND** its output names the port and points at `rex server logs`

### Requirement: Logs available through Rex
The server's log SHALL be readable with `rex server logs` as the remote user. The feature SHALL NOT need its own log file to diagnose the server.

#### Scenario: Read the log
- **WHEN** the remote user runs `rex server logs`
- **THEN** the server's log lines from this container start are shown
