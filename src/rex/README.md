
# Rex server (unofficial) (rex)

Installs the Rex binary from Superlogical and starts a Rex server when the container starts, so the Rex app on your machine can connect to it. This is a community feature. It is not made or supported by Superlogical.

## Example Usage

```json
"features": {
    "ghcr.io/timswinkels/devcontainer-features/rex:1": {}
}
```

## Options

| Options Id | Description | Type | Default Value |
|-----|-----|-----|-----|
| channel | Rex release channel to install. | string | stable |
| startServer | Start a Rex server as the remote user each time the container starts. Rex's own autostart is not affected. | boolean | true |
| connection | How the Rex app on your machine reaches the server. 'ssh': no network listener; connect through an SSH server in the container. 'http': also listen on httpPort with NO authentication. Anything that can reach the port gets a full shell, so publish it on 127.0.0.1 only. | string | ssh |
| httpPort | Port the server listens on inside the container when connection is 'http'. | string | 7297 |
| installTerminfo | Install Rex's xterm-rex terminfo entry for every user in the image. | boolean | true |

## About this feature

This is a community feature. It is not made or supported by Superlogical. Rex itself is a commercial product from Superlogical. See the [Rex docs](https://www.superlogical.com/rex/docs/linux/installation).

The feature does three things:

- It installs the `rex` binary into `/usr/local/bin` with Rex's binary-only install (`--tarball`). It does not install the Rex distro package, systemd units or OpenRC services, because most containers have no init system.
- It installs Rex's `xterm-rex` terminfo entry for every user (`rex terminfo setup --system`), unless `installTerminfo` is `false`.
- On every container start, its `postStartCommand` runs `rex server start` as the dev container's remote user. The server detaches and keeps running after the command ends.

The feature checks option values at build time. An unknown `channel` or `connection`, or an `httpPort` that is not a number from 1 to 65535, fails the build with a message.

### Server logs

Read the server's log as the remote user with:

```sh
rex server logs
```

If the server can't start, the container start fails with a message that says why, for example because the HTTP port is already in use. Your own `postStartCommand` doesn't run in that case.

## Connecting from your machine

Rex listens only on a Unix socket by default. That socket can't be reached from outside the container, so pick one of two ways in with the `connection` option.

A feature can't publish ports itself. In both cases you add the port to your `devcontainer.json`. The examples use `appPort` with a `127.0.0.1:` prefix, which works with the devcontainer CLI and publishes the port on your machine's loopback address only.

### `connection: "ssh"` (default)

The server opens no network port. Rex reaches it through an SSH server in the container and finds the server on its own. Add the official `sshd` feature, publish its port, and give the container your public key:

```jsonc
{
    "image": "mcr.microsoft.com/devcontainers/base:ubuntu",
    "features": {
        "ghcr.io/timswinkels/devcontainer-features/rex:1": {},
        "ghcr.io/devcontainers/features/sshd:1": {}
    },
    "appPort": ["127.0.0.1:2222:2222"],
    "mounts": [
        // Use the public key of the key pair you log in with.
        "source=${localEnv:HOME}/.ssh/id_ed25519.pub,target=/tmp/host-key.pub,type=bind,readonly"
    ],
    "postCreateCommand": "mkdir -p ~/.ssh && chmod 700 ~/.ssh && cat /tmp/host-key.pub >> ~/.ssh/authorized_keys && chmod 600 ~/.ssh/authorized_keys"
}
```

The container gets new SSH host keys each time its image is rebuilt. An address like `ssh://vscode@localhost:2222` then fails with "Host key verification failed". Add an entry to `~/.ssh/config` on your machine that skips the host-key check for this local address only:

```
Host rex-devcontainer
    HostName localhost
    Port 2222
    User vscode
    IdentityFile ~/.ssh/id_ed25519
    StrictHostKeyChecking no
    UserKnownHostsFile /dev/null
    LogLevel ERROR
```

Then connect with the address `ssh://rex-devcontainer`:

- In the Rex app, choose **Add Remote Host…** and enter `ssh://rex-devcontainer`.
- On the command line, run `rex hosts add devcontainer ssh://rex-devcontainer`, then `rex -S devcontainer ls`.

### `connection: "http"`

> **Warning: no authentication.** The HTTP listener lets in every caller with full access: a shell as the remote user, and file copy. Anything that can reach the port can use it, including other containers on the same Docker network. Always publish the port on `127.0.0.1` as shown below, never as a bare `"appPort": [7297]`, which is open to your whole network.

The server also listens for plain HTTP on `httpPort` (default `7297`) inside the container:

```jsonc
{
    "image": "mcr.microsoft.com/devcontainers/base:ubuntu",
    "features": {
        "ghcr.io/timswinkels/devcontainer-features/rex:1": {
            "connection": "http"
        }
    },
    "appPort": ["127.0.0.1:7297:7297"]
}
```

Connect with the address `http://localhost:7297`. Give the `http://` part: a bare host name makes Rex try HTTPS first.

- In the Rex app, choose **Add Remote Host…** and enter `http://localhost:7297`.
- On the command line, run `rex hosts add devcontainer http://localhost:7297`, then `rex -S devcontainer ls`.

### More than one dev container

Each container needs its own port on your machine. Keep the container side the same and change the host side:

```jsonc
"appPort": ["127.0.0.1:7298:7297"]   // http: connect to http://localhost:7298
"appPort": ["127.0.0.1:2223:2222"]   // ssh: use Port 2223 in a second ~/.ssh/config entry
```

## Options

| Option | What it does |
| --- | --- |
| `channel` | Rex release channel: `stable` (default), `preview` or `snapshot`. |
| `startServer` | Start the server on every container start (default `true`). With `false`, no server is started, but `rex` still starts one on its own when you use it. |
| `connection` | `ssh` (default): no network listener. `http`: also listen on `httpPort` without authentication. See above. |
| `httpPort` | Port inside the container for `connection: "http"` (default `7297`). |
| `installTerminfo` | Install the `xterm-rex` terminfo entry for every user (default `true`). |

## Supported systems

- Architectures: x86-64 with SSE4.2 (amd64) and ARM64 (aarch64).
- Distros: images with glibc 2.26 or later (Debian, Ubuntu, Fedora, RHEL-based), and Alpine 3.21 or later. Missing tools (curl, tar, gzip, sha256sum) are installed with the image's package manager.
- Tested with Docker Desktop on macOS and the devcontainer CLI.

## Known limitations

- **No exact version pinning.** Rex's installer takes a release channel, not a version, so each image build gets the channel's latest release.
- **Sessions don't survive a rebuild.** Rex keeps its state in the remote user's home folder inside the container. Rebuilding the container starts with an empty server.
- **No Tailscale mode.** Rex's built-in Tailscale listener isn't offered as an option yet.

## Changes in 1.1.0

- New options: `connection`, `httpPort` and `installTerminfo`.
- The server is started without `nohup` and no longer writes `/tmp/rex-server-<user>.log`. Use `rex server logs` instead.
- If a server is already running without the listener that `connection` needs, the feature restarts it.
- The `xterm-rex` terminfo entry is now installed by default.
- Unknown option values now fail the build.


---

_Note: This file was auto-generated from the [devcontainer-feature.json](https://github.com/timswinkels/devcontainer-features/blob/main/src/rex/devcontainer-feature.json).  Add additional notes to a `NOTES.md`._
