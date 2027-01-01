# rex-install Specification

## Purpose

Puts a working `rex` binary, and what it needs at run time, into the dev container image at build time, so that the remote user and SSH sessions can run Rex without further setup.

## Requirements

### Requirement: Rex binary on the default PATH
The feature SHALL install the `rex` binary from Superlogical's official installer into `/usr/local/bin`, using the binary-only (`--tarball`) install. It SHALL NOT install the distro package or any systemd/OpenRC units.

#### Scenario: Default install
- **WHEN** the feature is installed with no options
- **THEN** `command -v rex` resolves to `/usr/local/bin/rex` for the remote user
- **AND** `rex version` exits 0

#### Scenario: Reachable from a non-interactive SSH session
- **WHEN** a client runs `ssh <user>@<container> rex version`
- **THEN** the command finds `rex` without any shell profile changes, because `/usr/local/bin` is on sshd's default PATH

#### Scenario: No service units
- **WHEN** the feature is installed
- **THEN** no `rex.service`, `rex.socket` or OpenRC script exists in the image

### Requirement: Release channel selection
The feature SHALL install from the release channel given in the `channel` option: `stable` (default), `preview` or `snapshot`. The devcontainer tooling does not enforce option enums, so the feature itself SHALL reject any other value at build time.

#### Scenario: Preview channel
- **WHEN** the feature is installed with `"channel": "preview"`
- **THEN** the build succeeds and `rex version` exits 0

#### Scenario: Unknown channel
- **WHEN** the feature is installed with `"channel": "nightly"`
- **THEN** the image build fails before anything is downloaded, with a message that names the value and the allowed channels

### Requirement: Install prerequisites only when missing
The feature SHALL install the tools that the Rex installer needs (an HTTPS downloader with CA certificates, `tar`, `gzip`, `sha256sum`) through the image's package manager only when they are missing. It SHALL support `apt-get`, `apk`, `dnf` and `yum`. It SHALL remove apt package lists it downloaded.

#### Scenario: Tools already present
- **WHEN** the base image already has curl, a CA bundle, tar, gzip and sha256sum
- **THEN** the feature runs no package manager command

#### Scenario: curl without CA certificates
- **WHEN** the base image has curl but no CA bundle
- **THEN** the feature installs `ca-certificates` before its first download

#### Scenario: No supported package manager
- **WHEN** a prerequisite is missing and none of apt-get, apk, dnf or yum exists
- **THEN** the install fails with a message that names the missing tools

### Requirement: Runtime libraries per distro
The feature SHALL install any shared library that `rex` loads at run time on the target distro but that the base image lacks, so that `rex` and `rex server start` work on every supported distro.

#### Scenario: Alpine
- **WHEN** the feature is installed on `alpine:3.21` or later
- **THEN** `rex version` exits 0 and the remote user can run `rex server start` successfully

#### Scenario: Debian/Ubuntu devcontainers base images
- **WHEN** the feature is installed on `mcr.microsoft.com/devcontainers/base:ubuntu` or `:debian`
- **THEN** `rex version` exits 0 and the remote user can run `rex server start` successfully

### Requirement: Supported platforms
The feature SHALL support x86-64 (with SSE4.2) and ARM64 images that use glibc 2.26 or later, or musl (Alpine 3.21 or later). On anything else, the build SHALL fail with the installer's error, not produce an image with a broken `rex`.

#### Scenario: Supported architecture
- **WHEN** the feature is built for `linux/amd64` or `linux/arm64` on a supported distro
- **THEN** `rex version` exits 0

#### Scenario: Unsupported platform
- **WHEN** the feature is built on an unsupported architecture or libc
- **THEN** the image build fails

### Requirement: Integrity of the downloaded binary
The feature SHALL fetch the installer over HTTPS and SHALL rely on the installer's SHA-256 check of the release archive. A failed download or checksum SHALL fail the build.

#### Scenario: Download fails
- **WHEN** `pkgs.superlogical.com` or the release download is unreachable during build
- **THEN** the build fails with a non-zero exit and no partial `rex` binary is left on the PATH

### Requirement: Terminfo entry
When `installTerminfo` is `true` (the default), the feature SHALL install Rex's `xterm-rex` terminfo entry system-wide at build time, so that terminals the in-container server opens can claim `TERM=xterm-rex`. It SHALL also install Rex's system-wide SSH setting, which makes `ssh` send `xterm-256color` instead of `xterm-rex` to hosts that Rex doesn't know to have the entry. When `false`, the feature SHALL install neither.

#### Scenario: Default
- **WHEN** the feature is installed with no options
- **THEN** the `xterm-rex` entry exists in the system terminfo database (`/usr/share/terminfo`), so it resolves for the remote user and for root
- **AND** `rex terminfo status` run as the remote user reports that a new terminal is given `TERM=xterm-rex`
- **AND** on an image with OpenSSH 7.8 or later, the SSH setting exists in `/etc/ssh/ssh_config.d/`

#### Scenario: Turned off
- **WHEN** the feature is installed with `"installTerminfo": false`
- **THEN** the feature adds no `xterm-rex` entry and no SSH setting, and the build still succeeds

#### Scenario: OpenSSH client older than 7.8
- **WHEN** the image has an `ssh` client that refuses Rex's SSH setting
- **THEN** the feature installs the entry only, and the build still succeeds

#### Scenario: Image without an ssh client
- **WHEN** the image has no `ssh` client
- **THEN** the terminfo install still succeeds and the build does not fail
