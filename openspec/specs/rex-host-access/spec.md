# rex-host-access Specification

## Purpose

Lets the Rex app or `rex` CLI on the dev container's host machine connect to the Rex server inside the container. The user picks SSH or plain HTTP with the `connection` option, and the docs say what each one exposes.

## Requirements

### Requirement: Connection mode option
The feature SHALL offer a `connection` option with the values `ssh` (default) and `http`, listed as an enum. The tooling does not enforce enums, so the feature SHALL reject any other value at build time. The option SHALL apply only when `startServer` is `true`.

#### Scenario: Default
- **WHEN** the feature is installed with no options
- **THEN** the connection mode is `ssh`

#### Scenario: Invalid value
- **WHEN** a user sets `"connection": "tcp"`
- **THEN** the image build fails with a message that names the value and the allowed values

### Requirement: SSH mode opens no network listener
In `ssh` mode the server SHALL listen only on its Unix sockets. The host reaches it through an SSH server in the container, using the address `ssh://<remoteUser>@<host>:<port>`, and Rex finds the user's personal server over SSH.

#### Scenario: No TCP listener
- **WHEN** the container runs with `"connection": "ssh"`
- **THEN** `rex server status` lists no `tcp` listener

#### Scenario: Host connects over SSH
- **GIVEN** the container also has the `ghcr.io/devcontainers/features/sshd:1` feature, sshd's port is published to `127.0.0.1` on the host, and the host user's public key is in the remote user's `authorized_keys`
- **WHEN** the host runs `rex -S ssh://<remoteUser>@localhost:<publishedPort> ls`
- **THEN** the command exits 0 and lists the server's sessions, and the server sees the caller as the remote user

### Requirement: HTTP mode listens on the configured port
In `http` mode the server SHALL also listen for plain HTTP on all container interfaces on the port in `httpPort` (default `7297`) and SHALL admit anonymous callers on it. The Unix socket SHALL keep working.

#### Scenario: Default port
- **WHEN** the container runs with `"connection": "http"`
- **THEN** `rex server status` lists a `tcp, anonymous` listener on port 7297
- **AND** `rex -S http://127.0.0.1:7297 ls` inside the container exits 0

#### Scenario: Custom port
- **WHEN** the container runs with `"connection": "http", "httpPort": "7300"`
- **THEN** the TCP listener is on port 7300 and nothing listens on 7297

#### Scenario: Invalid port
- **WHEN** `connection` is `http` and `httpPort` is not a whole number from 1 to 65535
- **THEN** the image build fails with a message that names the bad value

#### Scenario: Host connects over HTTP
- **GIVEN** the container's port is published to the host as `127.0.0.1:<hostPort>:<httpPort>`
- **WHEN** the host runs `rex -S http://localhost:<hostPort> ls`
- **THEN** the command exits 0

### Requirement: HTTP mode security disclosure
The docs SHALL state, next to the `http` option and in NOTES.md, that the HTTP listener has no authentication and gives a full shell as the remote user to anything that can reach the port. That includes other containers on the same Docker network. The docs SHALL say to publish the port on `127.0.0.1` only.

#### Scenario: Reader picks http
- **WHEN** a reader looks up the `connection` option in the README or NOTES.md
- **THEN** the unauthenticated-access warning and the `127.0.0.1` publishing rule appear in the same section

### Requirement: Host wiring documented for the devcontainer CLI
A feature can't declare `forwardPorts` or `appPort`. So the docs SHALL give, for each mode, a complete `devcontainer.json` that works with the devcontainer CLI. Each example SHALL publish the port with `appPort` bound to `127.0.0.1` and give the exact address to enter in the Rex app ("Add Remote Host…") or `rex hosts add`.

#### Scenario: HTTP example
- **WHEN** a user copies the HTTP example into `devcontainer.json` and runs `devcontainer up`
- **THEN** `rex -S http://localhost:7297 ls` on the host exits 0 without further steps

#### Scenario: SSH example
- **WHEN** a user copies the SSH example and follows its documented key and `~/.ssh/config` steps
- **THEN** `rex -S ssh://rex-devcontainer ls` on the host exits 0

#### Scenario: Several dev containers at once
- **WHEN** a reader needs two containers with the feature on one host
- **THEN** the docs show how to map a different host port (for example `127.0.0.1:7298:7297`) and the matching Rex address

### Requirement: SSH host key churn documented
The docs SHALL explain that the container gets new SSH host keys each time its image is rebuilt, which makes `localhost:<port>` trigger a known-hosts mismatch. They SHALL give a host-side `~/.ssh/config` entry that avoids it for that alias.

#### Scenario: After a rebuild
- **WHEN** a user rebuilds the container image and connects again with the documented SSH config entry
- **THEN** the connection succeeds without editing `known_hosts` by hand
