# Proposal

## Why

The dotfiles' dev containers get Neovim from `ghcr.io/duduribeiro/devcontainer-features/neovim:1`, a third-party feature. Neovim is the most important tool in those containers, and that feature has problems:
- It builds Neovim from source, so every image build is slow and keeps `cmake` and `build-essential` in the image.
- It supports only Debian-based images.
- It doesn't verify what it downloads, and its `curl -sL | tar` doesn't stop on an HTTP error.
- Its version list stops at 0.10.4.

Neovim publishes prebuilt Linux tarballs for both x86_64 and arm64. arm64 matters here because the containers run under Colima on Apple Silicon. Owning the feature in this repo gives a fast, verified install that we can fix ourselves.

## What Changes

- Add a new feature `src/neovim` (`ghcr.io/timswinkels/devcontainer-features/neovim`), version `1.0.0`.
- It installs the official prebuilt `nvim-linux-<arch>.tar.gz` for the image's architecture (x86_64 or arm64) and puts `nvim` on the PATH for every user.
- Add a `version` option: `stable` (default), `nightly`, or an exact release `X.Y.Z`. The oldest release accepted is 0.10.4, the first one with arm64 tarballs. Older or malformed values fail the build with a clear message.
- The download's SHA-256 is checked before anything is installed. A missing or mismatched checksum fails the build.
- Images without a recent enough glibc fail the build with a clear message instead of producing a broken `nvim`. This covers Alpine/musl and glibc older than the release needs (2.34 for current releases).
- Only missing download prerequisites are installed. No compiler toolchain, and no `dependsOn` on other features.
- Add docs (`src/neovim/NOTES.md`, a README entry), behavior tests (`test/neovim/`), and add `neovim` to the CI test matrix.
- Follow-up after the first release, outside this repo: swap the `duduribeiro` entry in `~/dotfiles/devcontainer/default-features.json` for `ghcr.io/timswinkels/devcontainer-features/neovim:1`.

## Capabilities

### New Capabilities

- `neovim-install`: Installing a chosen Neovim release into the image at build time: version selection and validation, platform and architecture support, download verification, and install layout.
- `neovim-feature-quality`: Feature metadata, versioning, user docs and the automated tests and CI that guard the install behavior.

### Modified Capabilities

None. The `rex-*` specs are specific to the rex feature and don't change.

## Impact

- New: `src/neovim/devcontainer-feature.json`, `src/neovim/install.sh`, `src/neovim/NOTES.md`.
- New: `test/neovim/test.sh`, `test/neovim/scenarios.json` and one script per scenario.
- `.github/workflows/test.yaml`: `neovim` added to both feature matrices.
- `README.md`: a Features entry for `neovim`, and the repo structure section shows more than one feature.
- Build-time network access to `api.github.com` (release metadata and checksums) and `github.com` (the tarball).
- Out of scope:
  - Alpine/musl support. Neovim publishes no musl build, the official build fails even with `gcompat`, and Alpine's own package lags behind stable and can't honor `version`.
  - Installing tree-sitter, ripgrep, fd or other tools a Neovim config may want. Those are separate features.
  - Neovim config or plugin setup. The dotfiles install script handles that.
  - Editing `~/dotfiles`. That's the post-release follow-up above.
