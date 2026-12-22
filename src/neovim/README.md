
# Neovim (neovim)

Installs the official prebuilt Neovim release for x86_64 or arm64, verified against its published SHA-256. No source build and no compiler toolchain in the image.

## Example Usage

```json
"features": {
    "ghcr.io/timswinkels/devcontainer-features/neovim:1": {}
}
```

## Options

| Options Id | Description | Type | Default Value |
|-----|-----|-----|-----|
| version | Neovim release to install: 'stable', 'nightly', or an exact version X.Y.Z (0.10.4 or later). | string | stable |

## About this feature

The feature installs the official prebuilt Neovim release from [Neovim's GitHub releases](https://github.com/neovim/neovim/releases). It doesn't compile anything, so image builds take seconds and no compiler toolchain is left in the image.

- The release goes into `/opt/nvim`, owned by root, and `/usr/local/bin/nvim` links to its binary. `/usr/local/bin` is on the default PATH for root, normal users and SSH sessions.
- A rebuild with another version replaces `/opt/nvim` as a whole, so files from two releases never mix.
- Only what's missing out of `curl`, CA certificates, `tar`, `gzip` and `sha256sum` is installed, through apt, dnf or yum.
- It doesn't install a Neovim config, plugins, or tools a config may want (tree-sitter, ripgrep, fd, a C compiler). Add those with other features or your dotfiles.

## Choosing a version

```json
"features": {
    "ghcr.io/timswinkels/devcontainer-features/neovim:1": {
        "version": "0.11.7"
    }
}
```

| `version` | Installs |
| --- | --- |
| `stable` (default) | The release Neovim's `stable` tag points to when the image is built. It moves with every Neovim release, so two builds of the same `devcontainer.json` can get different versions. Pin a version if you need reproducible builds. |
| `nightly` | The latest development build, which reports itself as `vX.Y.Z-dev…`. |
| `X.Y.Z` or `vX.Y.Z` | That exact release, 0.10.4 or later. |

The version is checked before anything is downloaded. Anything else, such as `latest`, `0.11` or `0.9.5`, fails the build with a message that says what is accepted. A well-formed version that Neovim never released, such as `0.10.99`, fails with "no such release".

## How the download is verified

Before anything is installed, the release archive's SHA-256 is checked against one that Neovim or GitHub publishes:

- From 0.11.3 on, including `stable` and `nightly`: the asset digest in GitHub's release API.
- 0.11.0 to 0.11.2: the release's `shasum.txt`.
- 0.10.4: the release's `nvim-linux-<arch>.tar.gz.sha256sum`.

If no checksum can be found, or it doesn't match, the build fails and nothing is installed.

The build needs network access to `api.github.com` (release metadata, one request per build) `github.com` (the archive and checksum files), and `release-assets.githubusercontent.com` (where `github.com` redirects those downloads).

## Supported systems

- **Architectures:** x86_64 and arm64 (aarch64), including arm64 containers on Apple Silicon. Any other architecture fails the build with a message.
- **C library:** glibc only. Neovim's Linux builds need a recent glibc: 0.13 needs glibc 2.34 or newer on both architectures. That rules out Debian 11 and Ubuntu 20.04 (glibc 2.31), and Ubuntu 22.04 or Debian 12 and newer work. After unpacking, the feature runs `nvim --version`. If the binary can't run, the build fails with the loader's error (for example "version `GLIBC_2.34' not found") and leaves no `nvim` behind.
- **Alpine and other musl images:** not supported. Neovim publishes no musl build, and its glibc build doesn't run there, not even with `gcompat`. The build fails with a message. On Alpine, install the distro package instead, for example with a `postCreateCommand` or in your Dockerfile:

  ```sh
  apk add neovim
  ```

  Alpine's package can be well behind Neovim's stable release.

## Known limitations

- **GitHub API rate limit.** Each build makes one unauthenticated request to GitHub's API, which allows 60 an hour per IP address. Many builds behind one address (a shared office network, or many parallel CI jobs) can hit it. The build then fails with an HTTP 403 or 429 message: retry later.
- **No releases before 0.10.4.** Older releases have no arm64 build and use different asset names.
- **No Alpine or other musl images**, see above.


---

_Note: This file was auto-generated from the [devcontainer-feature.json](https://github.com/timswinkels/devcontainer-features/blob/main/src/neovim/devcontainer-feature.json).  Add additional notes to a `NOTES.md`._
