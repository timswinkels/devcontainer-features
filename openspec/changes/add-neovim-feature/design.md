# Design

## Context

See proposal.md (Why) for motivation, and the specs `neovim-install` and `neovim-feature-quality` for the requirements.

Sources:
- [U] The feature being replaced: `duduribeiro/devcontainer-features`, `src/neovim/devcontainer-feature.json` and `install.sh` (main, read 2026-12-17).
- [G] GitHub API `repos/neovim/neovim/releases` and `releases/tags/<tag>`, read 2026-12-17.
- [F] https://containers.dev/implementors/features/
- [P] Probe on 2026-12-17:
  - The v0.13.0 `nvim-linux-arm64.tar.gz` downloaded and run under Colima (arm64) on `debian:bullseye`, `ubuntu:20.04`, `ubuntu:22.04`, `mcr.microsoft.com/devcontainers/base:ubuntu` and `alpine:3.21`.
  - `readelf -V` on the x86_64 and arm64 binaries.
  - A tool inventory of `base:ubuntu` (glibc 2.43) and `base:debian` (glibc 2.41). Both have curl, tar, gzip, sha256sum and gcc, and neither has cmake.
  - On Alpine: the official arm64 build under `gcompat`, and the `neovim` package version on each Alpine release.

### Review of the feature being replaced

| # | Finding | Evidence |
|---|---|---|
| 1 | Builds Neovim from source with `make`. Image builds are slow, and `cmake`, `ninja-build`, `gettext` and `build-essential` stay in the image. | U |
| 2 | Supports Debian-family images only. Every other distro fails with "not supported". | U |
| 3 | `curl -sL … \| tar -xz`: an HTTP error isn't caught, because there's no `-f`, and nothing is verified. | U |
| 4 | `dependsOn` common-utils and git, which pulls both into any image that uses it. Neither is needed to install a binary. | U |
| 5 | `proposals` stop at 0.10.4. Current stable is 0.13.0. | U, G |
| 6 | `echo -e` in a `#!/bin/sh` script. | U |

### Facts the design depends on

- Linux release assets are `nvim-linux-x86_64.tar.gz` and `nvim-linux-arm64.tar.gz` from v0.10.4 on. v0.10.3 and earlier ship only `nvim-linux64.tar.gz` (x86_64), so there's no arm64 build [G].
- The tarball has one top-level directory, `nvim-linux-<arch>/`, with `bin/`, `lib/` and `share/` under it [P].
- Checksums [G]:
  - v0.11.3 to v0.13.0, `stable` and `nightly`: assets carry a GitHub `digest` (`sha256:<hex>`) in the release API, and the release has no checksum file.
  - v0.11.0 to v0.11.2: no `digest`, and a `shasum.txt` release asset.
  - v0.10.4: no `digest`, and per-asset `<asset>.sha256sum` files.
- `stable` and `nightly` are real release tags. `releases/tags/stable` returns the same assets and digests as the current versioned release [G].
- The v0.13.0 binaries require glibc 2.34 on both architectures (`readelf -V` highest `GLIBC_` version needed by `bin/nvim`, x86_64 and arm64). The arm64 binary fails on Debian 11 and Ubuntu 20.04 (glibc 2.31) with "version `GLIBC_2.34' not found". It runs on Ubuntu 22.04 (2.35) and the current devcontainers ubuntu base (2.43). `$VIMRUNTIME` resolves relative to the binary's real location [P].
- On Alpine (musl), the binary can't run at all. The shell reports "not found" because the glibc loader is missing. With `gcompat` installed it still fails, with relocation errors for `fcntl64`, `_Unwind_GetCFA`, `__register_frame` and other symbols [P].
- Alpine's `neovim` package versions: 3.20 ships 0.10.0, 3.21 ships 0.10.4, 3.22 ships 0.11.1, 3.23 ships 0.11.7, and edge ships 0.12.2. `mcr.microsoft.com/devcontainers/base:alpine-3.21` is Alpine 3.21.5 [P].
- The unauthenticated GitHub API allows 60 requests per hour per IP.
- Options reach `install.sh` as upper-cased env vars, so `version` arrives as `VERSION`. Sourcing `/etc/os-release` overwrites `VERSION` [F].

## Goals / Non-Goals

**Goals:**
- An install that takes seconds, not a source build, on x86_64 and arm64.
- Every installed byte checked against a published SHA-256.
- Every failure (bad option, platform, network, checksum, glibc) stops the build with a message that names the cause.

**Non-Goals:**
- Alpine/musl support. The official build fails on musl even with `gcompat` [P]. Alpine's `neovim` package can't honor `version` and lags behind stable (Alpine 3.21's 0.10.4 is older than LazyVim's minimum of 0.11.2). A source build would bring back finding 1. The dotfiles' containers are Debian/Ubuntu, so this can be added later if needed.
- Using a GitHub token at build time to raise the rate limit. Feature install scripts get no secrets.
- AppImage installs. They need FUSE or `--appimage-extract`, and they gain nothing over the tarball.
- A `/usr/local/bin/vim` alias or editor defaults. The dotfiles handle aliases.

## Decisions

### D1. Prebuilt release tarball, not a source build
Download `nvim-linux-<arch>.tar.gz` from `https://github.com/neovim/neovim/releases/download/<tag>/`. This fixes findings 1 and 2, and works on any glibc distro without per-distro build dependencies.
- Alternative: keep building from source. Rejected because of findings 1 and 2 and the build time.
- Alternative: the distro `neovim` package. Rejected because Debian and Ubuntu ship versions far behind stable, and the package can't be pinned to an upstream release.

### D2. `version` option: one string, validated in `install.sh`
- Accept `stable`, `nightly`, `X.Y.Z` or `vX.Y.Z`, and map them to tags `stable`, `nightly` and `vX.Y.Z`. Any other form fails.
- Compare `X.Y.Z` against 0.10.4 numerically, field by field, and reject older versions. 0.10.4 is the oldest release with an arm64 build and the current asset names.
- Copy `VERSION` into `NVIM_VERSION` at the top of the script, and never source `/etc/os-release` (see D5), so the option can't be clobbered.
- Use `proposals` rather than `enum`, because exact versions must stay allowed. Propose `stable`, `nightly` and the newest patch of each recent minor (`0.13.0`, `0.12.7`, `0.11.7`).
- All validation runs before any network access, as in rex's D6.

### D3. Checksum: API digest first, checksum file as fallback, otherwise fail
1. Fetch `https://api.github.com/repos/neovim/neovim/releases/tags/<tag>` once. A 404 means the release doesn't exist. Any other failure (including 403 or 429 from rate limiting) fails the build with the HTTP status and a hint about the rate limit.
2. Find the asset `nvim-linux-<arch>.tar.gz`. If it has a `digest` of the form `sha256:<64 hex>`, use it.
3. Otherwise download the release's `shasum.txt` and take the line for the asset. If that file doesn't exist, use `<asset>.sha256sum`.
4. With no checksum from any source, fail.

Then download the archive to a temp file with `curl -fsSL` and compare it with `sha256sum -c`. Nothing is extracted before the check passes.

The API JSON is parsed with `sed`/`grep` on the asset's `"name"` and `"digest"` fields, not with `jq` or `python`. Neither is guaranteed in a base image, and installing one just for this goes against the minimal-footprint requirement. The parser reads only fields the API documents, and a parse miss leads to step 3 or 4, which still fails safely.
- Alternative: TLS only, no checksum. Rejected because rex verifies its download, and the spec requires verification.
- Alternative: build without the API by scraping the HTML release page. Rejected as brittle.
- Alternative: hard-code checksums in the feature. Rejected because `stable` and `nightly` move, and every Neovim release would need a feature release.

### D4. Architecture from `uname -m`
`x86_64` and `amd64` map to `x86_64`. `aarch64` and `arm64` map to `arm64`. Anything else fails before download (spec: Supported architectures).

### D5. Detect musl up front, and smoke-test glibc after extraction
- musl: if `/etc/alpine-release` exists, or `ldd --version` mentions musl, fail before download with the Alpine message, which points to the distro's `neovim` package. This avoids sourcing `/etc/os-release` (D2).
- glibc: the minimum differs per release and arch, and isn't published as metadata. So don't predict it. After extraction, run the new binary as `nvim --version`. If it fails, print the loader's error, remove the extracted tree, and fail the build. This covers glibc-too-old and any other loader problem with one check, and it leaves no broken `nvim` behind.
- Alternative: compare `getconf GNU_LIBC_VERSION` with a hard-coded floor. Rejected because the floor moves between releases.

### D6. Install layout: `/opt/nvim` plus a symlink
- Extract into a new temp directory with `--strip-components=1 --no-same-owner`, smoke-test it (D5), then replace `/opt/nvim` with it in one step (`rm -rf` the old tree, then `mv`).
- `--no-same-owner` matters: the tarballs record every file as uid/gid 1001 (the build runner), and root's tar would keep that owner, letting any uid-1001 account replace what root runs.
- Link `/usr/local/bin/nvim` to `/opt/nvim/bin/nvim`. `$VIMRUNTIME` resolves through the link [P].
- A rebuild with another version therefore never mixes files from two releases (spec: Reinstall).
- `/usr/local/bin` is on the default PATH for root, normal users and sshd sessions.
- Alternative: `--strip-components=1` straight into `/usr/local`. Rejected because it scatters files under `/usr/local/{lib,share}`, which can't be removed or replaced cleanly.
- Rejected: `/usr/local/lib/nvim`. The official binaries have that path compiled in as their lib dir. With the install root there, Neovim puts the root itself on 'runtimepath' and finds none of its 8 bundled tree-sitter parsers, so `:help` and opening a `.lua` file fail with E5113. Found in code review and reproduced: 0 parsers there, 8 at `/opt/nvim`.

### D7. Prerequisites like rex, no `dependsOn`
Install only what's missing out of `curl`, `ca-certificates`, `tar`, `gzip` and `coreutils` (`sha256sum`), through apt, dnf or yum. CA certificates are checked on their own (a non-empty `/etc/ssl/certs/ca-certificates.crt` or `/etc/pki/tls/certs/ca-bundle.crt`), because curl can be installed without them. Clean the apt lists afterwards. There's no apk branch, because musl fails before this point. Declare `installsAfter` common-utils and no `dependsOn` (fixes finding 4).

### D8. Tests
- `test.sh` (defaults) runs these checks:
  - `command -v nvim` is `/usr/local/bin/nvim`
  - `nvim --version | head -1` matches `^NVIM v[0-9]+\.[0-9]+\.[0-9]+$` (release, not `-dev`)
  - `nvim --headless` prints `$VIMRUNTIME`, and that directory has `lua/vim/`
  - `cmake` and `ninja` are absent. `gcc` isn't checked, because `base:ubuntu` and `base:debian` already ship it [P]
- Scenarios follow the `neovim-feature-quality` spec. `pre_digest_release` (0.11.2) and `oldest_release` (0.10.4) cover both D3 fallback paths on CI.
- CI runs on x86_64 only. arm64 and the failure paths are run by hand on the Mac (Colima, arm64) and recorded in tasks.md.

### D9. Version 1.0.0, and dotfiles switch after release
First publish as `1.0.0`. After the release workflow runs and the GHCR package is set to Public, the dotfiles' `default-features.json` swaps the `duduribeiro` reference for `ghcr.io/timswinkels/devcontainer-features/neovim:1`. That edit is in another repo, so it's listed as a follow-up, not as part of applying this change.

## Risks / Trade-offs

- [GitHub API rate limit (60/hour/IP) fails a build, for example behind a shared NAT or with many parallel CI jobs] → The message names the rate limit and says to retry later. Each build makes one API call. Accepted, because skipping verification is worse.
- [GitHub drops or renames the `digest` field] → The parser falls back to checksum files, then fails loudly. Nothing is installed unverified. Fix with a feature release.
- [Neovim renames assets again, as it did at 0.10.4] → The asset lookup fails with "no nvim-linux-<arch>.tar.gz in release <tag>". Fix with a feature release.
- [`stable` moves between builds, so two builds of the same `devcontainer.json` can get different Neovim versions] → Documented. Pin `version` for reproducibility.
- [Nightly builds can raise the glibc floor without notice] → The D5 smoke test catches it at build time.
- [Hand-parsing JSON with `sed`] → It only reads two documented fields, every miss fails safely, and the `pre_digest_release` and default scenarios cover both checksum paths.

## Migration Plan

1. Implement, test locally (arm64) and in CI (x86_64), and merge.
2. Run the release workflow, then set the `neovim` GHCR package to Public.
3. In `~/dotfiles/devcontainer/default-features.json`, swap the `duduribeiro` entry for `ghcr.io/timswinkels/devcontainer-features/neovim:1`. Rebuild a container with `dc-up` and check that `nvim` and LazyVim start.

Rollback: put the `duduribeiro` line back in `default-features.json`. Nothing else depends on this feature.
