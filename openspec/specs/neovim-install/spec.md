# neovim-install Specification

## Purpose

Installs a chosen Neovim release into a dev container image at build time. The install must be verified, fast, work on x86_64 and arm64, and leave a working `nvim` on every user's PATH, or fail the build with a clear reason.

## Requirements

### Requirement: Version selection
The `version` option SHALL accept `stable` (the default), `nightly`, or an exact release `X.Y.Z`, with or without a leading `v`. The installed `nvim` SHALL be that release.

#### Scenario: Default install
- **WHEN** the feature is used with no options
- **THEN** `nvim --version` reports the release that Neovim's `stable` tag points to at build time

#### Scenario: Pinned version
- **WHEN** `version` is `0.11.7`
- **THEN** the first line of `nvim --version` is `NVIM v0.11.7`

#### Scenario: Leading v
- **WHEN** `version` is `v0.11.7`
- **THEN** the result is the same as for `0.11.7`

#### Scenario: Nightly
- **WHEN** `version` is `nightly`
- **THEN** `nvim --version` reports a development build (its version contains `-dev`)

### Requirement: Version validation before download
The feature SHALL reject a `version` value that is not `stable`, `nightly` or `X.Y.Z`, and any release older than 0.10.4. It SHALL do so before it downloads anything, and fail the build with a message naming the value and the accepted forms.

#### Scenario: Malformed version
- **WHEN** `version` is `latest` or `0.11`
- **THEN** the build fails, and the message names the value and lists `stable`, `nightly` and `X.Y.Z` (0.10.4 or later)

#### Scenario: Too old
- **WHEN** `version` is `0.9.5`
- **THEN** the build fails, and the message says the oldest supported release is 0.10.4

#### Scenario: Release does not exist
- **WHEN** `version` is a well-formed number with no Neovim release, such as `0.10.99`
- **THEN** the build fails, and the message says no such release was found

### Requirement: Supported architectures
The feature SHALL install the matching official Linux release build on x86_64 and arm64 (aarch64) images. On any other architecture it SHALL fail the build before downloading, naming the architecture.

#### Scenario: arm64 image
- **WHEN** the image is built on an arm64 host (for example Colima on Apple Silicon)
- **THEN** the installed `nvim` is the arm64 build and runs

#### Scenario: Unsupported architecture
- **WHEN** the image architecture is, for example, `armv7l` or `ppc64le`
- **THEN** the build fails with a message naming the architecture and listing x86_64 and arm64

### Requirement: Supported C libraries
The feature SHALL support glibc-based images where the official build runs. On a musl image (such as Alpine), or where the installed `nvim` can't start, it SHALL fail the build. The message SHALL name the cause (musl, or the glibc version the build needs).

#### Scenario: Alpine
- **WHEN** the base image is Alpine
- **THEN** the build fails before downloading, and the message says musl isn't supported and points to the distro's `neovim` package

#### Scenario: glibc too old
- **WHEN** the base image's glibc is older than the release needs (for example Debian 11 or Ubuntu 20.04, glibc 2.31, with Neovim 0.13, whose x86_64 and arm64 builds both need glibc 2.34)
- **THEN** the build fails, and the message includes the loader's missing-glibc error and does not leave `nvim` on the PATH

#### Scenario: Current dev container base images
- **WHEN** the base image is `mcr.microsoft.com/devcontainers/base:ubuntu` or `:debian`
- **THEN** the install succeeds

### Requirement: Verified download
The feature SHALL check the release archive's SHA-256 against a checksum Neovim or GitHub publishes for that asset, before it installs any file. If no checksum can be found or it doesn't match, the build SHALL fail and nothing SHALL be installed.

#### Scenario: Checksum mismatch
- **WHEN** the downloaded archive's SHA-256 differs from the published one
- **THEN** the build fails, naming the asset, and `nvim` isn't installed

#### Scenario: Checksum unavailable
- **WHEN** the release metadata can't be fetched, for example because the GitHub API rate limit is exhausted
- **THEN** the build fails, saying the checksum couldn't be retrieved and why, and doesn't install an unverified archive

#### Scenario: Releases from before GitHub asset digests
- **WHEN** `version` is a release between 0.10.4 and 0.11.2, whose assets have no GitHub digest
- **THEN** the checksum comes from the release's published checksum file, and the install succeeds

### Requirement: Usable install for every user
The feature SHALL put `nvim` at `/usr/local/bin/nvim`, readable and executable by every user. Neovim's bundled runtime files SHALL resolve, so `nvim` starts and finds its runtime. A rebuild SHALL replace a previous install by this feature, not mix files from two releases.

#### Scenario: Runtime resolves
- **WHEN** the remote user runs `nvim --headless` and asks for `$VIMRUNTIME`
- **THEN** it prints an existing directory that contains Neovim's runtime (for example `syntax/` and `lua/vim/`), and exits 0

#### Scenario: Bundled parsers load
- **WHEN** the remote user starts `nvim --headless` and looks up `parser/vimdoc.so` on 'runtimepath'
- **THEN** it is found, so `:help` and tree-sitter highlighting work

#### Scenario: Owned by root
- **WHEN** the feature has installed
- **THEN** every file under the install directory is owned by root, so no other account can replace what root runs

#### Scenario: On every user's PATH
- **WHEN** root, the remote user, or an SSH session runs `nvim`
- **THEN** `/usr/local/bin/nvim` is found

#### Scenario: Reinstall
- **WHEN** the install runs again in the same image with another `version`
- **THEN** only the new release's files are installed, and `nvim --version` reports the new release

### Requirement: Minimal footprint
The feature SHALL install only the missing download prerequisites (a downloader, CA certificates, `tar`, `gzip`, `sha256sum`) through the image's package manager. It SHALL NOT install a compiler toolchain, and SHALL NOT declare `dependsOn` on other features. It SHALL leave no downloaded archive or package-manager cache behind.

#### Scenario: Base image with curl already present
- **WHEN** the base image already has curl, a CA bundle, tar, gzip and sha256sum
- **THEN** the feature installs no packages

#### Scenario: curl without CA certificates
- **WHEN** the base image has curl but no CA bundle
- **THEN** the feature installs `ca-certificates` before its first download

#### Scenario: No build tools added
- **WHEN** the feature has installed on a base image without `cmake` or `ninja`
- **THEN** neither is present afterwards
