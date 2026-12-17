# Tasks

Run feature tests on macOS with `TMPDIR` on a Docker-shared path, for example `TMPDIR=$HOME/.cache/dctest devcontainer features test …` (README: Testing). Local runs under Colima are arm64. CI is x86_64.

## 1. Feature scaffold and metadata (spec: neovim-feature-quality)

- [x] 1.1 Create `src/neovim/devcontainer-feature.json` per design D2, D7 and D9. Verify it parses with `python3 -m json.tool` locally and passes the `validate.yml` workflow on the pull request. It contains:
  - `id` `neovim`, `version` `1.0.0`, `name`, `description`, `documentationURL`, `keywords`
  - the `version` option: string, default `stable`, proposals `stable`, `nightly`, `0.13.0`, `0.12.7`, `0.11.7`
  - `installsAfter` common-utils, no `dependsOn`
  - Result (2026-12-17): `python3 -m json.tool` passes, and `devcontainer features test` reads the metadata and builds. `validate.yml` passed on pull request #2.

## 2. Validation, platform checks and prerequisites (spec: neovim-install)

- [x] 2.1 Write the start of `src/neovim/install.sh`:
  - root check
  - copy `VERSION` to `NVIM_VERSION`
  - version parsing, the 0.10.4 floor, the architecture mapping and musl detection (design D2, D4, D5), all before any network access

  Verify by hand with throwaway builds: `latest`, `0.11`, `0.9.5` and an `alpine:3.21` image each fail with their spec message, and none of them downloads anything. Record the results here.
  - Result (2026-12-17, arm64, all run with `--network none`): `latest`, `0.11` and `1.2.3.4` → "unknown version … Use stable, nightly or an exact release X.Y.Z (0.10.4 or later)." `0.9.5` and `v0.10.3` → "too old. The oldest supported release is 0.10.4." `alpine:3.21` → the musl message pointing to `apk add neovim`. All failed before any network access. Unsupported architecture: a fake `uname` printing `armv7l` → "unsupported architecture 'armv7l'. Neovim publishes Linux builds for x86_64 and arm64 only."
- [x] 2.2 Add the prerequisites step (design D7): install only what's missing out of curl/ca-certificates, tar, gzip and coreutils, through apt, dnf or yum, then clean the apt lists. Verify that on `mcr.microsoft.com/devcontainers/base:ubuntu` the build log shows no packages installed.
  - Result (2026-12-17): `base:ubuntu` installed nothing. `debian:bookworm-slim` installed only `curl ca-certificates`, and left no apt lists and no cmake, ninja or gcc.

## 3. Verified install, tests and CI (spec: neovim-install, neovim-feature-quality)

- [x] 3.1 Add release lookup and checksum resolution per design D3:
  - the API digest, then `shasum.txt`, then `<asset>.sha256sum`
  - 404 → "no such release"
  - other HTTP errors → the status plus the rate-limit hint

  Verify by hand: `0.10.99` fails with "no such release". Pointing the API URL at an unreachable host in a throwaway build fails with the checksum-unavailable message, and nothing is installed. Record the results here.
  - Result (2026-12-17, arm64):
    - `0.10.99` → "no such release: Neovim has no release tagged 'v0.10.99'".
    - API at `127.0.0.1:9` → "could not retrieve the release checksum: GitHub's API is unreachable (curl: (7) …)", nothing installed.
    - A local server answering 403 → the HTTP 403 rate-limit message, nothing installed.
    - Checksum sources, confirmed with `sh -x`: 0.11.7 and nightly use the API digest, 0.11.2 uses `shasum.txt`, and 0.10.4 uses `nvim-linux-arm64.tar.gz.sha256sum` after `shasum.txt` returns 404.
- [x] 3.2 Add the download, `sha256sum -c`, extraction into a temp dir, smoke test, and atomic replacement of `/usr/local/lib/nvim` with the `/usr/local/bin/nvim` symlink (design D5, D6). Remove the temp files on exit. Verify by hand and record here:
  - With a tampered expected checksum in a throwaway build, the build fails, naming the asset, and leaves no `/usr/local/lib/nvim`.
  - On `debian:bullseye` (glibc 2.31) the build fails with the loader's `GLIBC_` error and leaves no `nvim` on the PATH.
  - Result (2026-12-17, arm64):
    - A tampered checksum (all zeros) → "checksum mismatch for nvim-linux-arm64.tar.gz (release stable) … Nothing was installed.", with no `/usr/local/lib/nvim*` and no `/usr/local/bin/nvim`.
    - glibc 2.31: bullseye can no longer install curl because its security archive moved (unrelated to the feature), so I ran the same check on `ubuntu:20.04` (glibc 2.31). The build exited 1, printed the loader's `GLIBC_2.32/2.33/2.34 not found` lines and the glibc message, left no `/usr/local/lib/nvim*`, and left no `nvim` on the PATH.
- [x] 3.3 Write `test/neovim/test.sh` per design D8 (path, release-format version line, `$VIMRUNTIME` has `lua/vim/`, `cmake` and `ninja` absent). Verify `devcontainer features test -f neovim --skip-scenarios -i mcr.microsoft.com/devcontainers/base:ubuntu .` passes locally, which is the arm64 check the spec requires.
  - Result (2026-12-17, arm64): all 5 checks passed (path, release build, runtime, no cmake, no ninja). x86_64 under local `--platform linux/amd64` emulation got as far as downloading and verifying `nvim-linux-x86_64.tar.gz`, but extraction failed: the emulator's `tar` fails with "Function not implemented" even on a trivial archive. x86_64 is left to CI (3.5).
- [x] 3.4 Add `test/neovim/scenarios.json` and one script per scenario. Each checks the exact version line, or `-dev` for nightly. Verify `devcontainer features test -f neovim --skip-autogenerated .` passes locally. The scenarios are:
  - `pinned_version` (0.11.7)
  - `pinned_version_with_v` (v0.11.7)
  - `pre_digest_release` (0.11.2)
  - `oldest_release` (0.10.4)
  - `nightly`
  - `debian`
  - Result (2026-12-17, arm64): all 6 scenarios passed. Versions seen: v0.11.7 twice, v0.11.2, v0.10.4, a `-dev` nightly, and the release build on `base:debian`.
- [x] 3.5 Add `neovim` to both `features` matrices in `.github/workflows/test.yaml`. Verify on the pull request that the neovim auto-generated (ubuntu, debian) and scenario jobs run and pass on x86_64.
  - Result (2026-12-17, PR #2): `test-autogenerated (neovim, base:ubuntu)`, `test-autogenerated (neovim, base:debian)` and `test-scenarios (neovim)` all passed on x86_64, with no rate-limit failures. The rex jobs passed too.
- [x] 3.6 Check the reinstall requirement by hand. In a container from the `pinned_version` scenario, run the feature's `install.sh` again as root with `VERSION=0.12.7`. Verify that `nvim --version` reports v0.12.7 and that `/usr/local/lib/nvim` holds only one release's files (for example, a file only in 0.11.7's runtime is gone). Record the result here.
  - Result (2026-12-17, arm64, `base:ubuntu`, ran `install.sh` directly twice): v0.11.7 then v0.12.7 reported. All 71 files present only in 0.11.7 (for example `share/nvim/runtime/autoload/ccomplete.lua`) are gone, and only `/usr/local/lib/nvim` remains, with no `nvim.new.*` staging folder.
- [x] 3.7 Write `src/neovim/NOTES.md`. It covers:
  - what gets installed and where
  - the `version` values, and that `stable` moves
  - x86_64/arm64, the glibc floor (2.34 for 0.13 on both architectures), and no Alpine (use `apk add neovim`)
  - checksum verification and the build's network needs
  - known limitations: rate limit, versions before 0.10.4

  Verify every command and JSON snippet in it against the tested scenarios.
  - Result (2026-12-17): the `0.11.7` snippet matches the passing `pinned_version` scenario. The version error messages match the 2.1/3.1 results. The glibc claims match the `readelf` probe and the `ubuntu:20.04` run (3.2). `debian:bookworm-slim` (2.2) and `ubuntu:22.04` (design probe) work. Alpine 3.21's package index has `neovim` (design probe).
- [x] 3.8 Add a `neovim` section to `README.md` with a usage example and an options table, and update the repo-structure tree and test commands to show both features. Verify the documented test commands run as written.
  - Result (2026-12-17): ran the auto-generated and scenario commands for `neovim` as documented, with the documented `TMPDIR=~/.cache/dctest` prefix on macOS. Both passed.
- [x] 3.9 Fix the code-review findings, and add test checks for the two bugs the tests missed. Results above that name `/usr/local/lib/nvim` predate this fix.
  - Important: move the install to `/opt/nvim`, because at `/usr/local/lib/nvim` Neovim finds none of its bundled parsers (D6); extract with `--no-same-owner`, because the tarball's files are uid 1001; install `ca-certificates` when the CA bundle is missing, even if curl is present (D7).
  - Nits fixed: reject a `version` with a newline before the grep; retry the API call and the checksum-file downloads, and move to the next checksum file only on HTTP 404; stop the digest lookup at the end of its asset; print the installed version through `/usr/local/bin/nvim`; add `release-assets.githubusercontent.com` to NOTES; add `-i` to README's macOS test command.
  - Not fixed (nits): `stable`/`nightly` being republished during a build, 32-bit userlands on a 64-bit kernel, `man nvim`.
  - Tests: every test script now checks that `parser/vimdoc.so` is found and that everything under `/opt/nvim` is owned by root.
  - Result (2026-12-17, arm64): before the fix, the same tarball found 0 parsers at `/usr/local/lib/nvim` and 8 at `/opt/nvim`, with files owned by uid 1001. After it, the default test and all 6 scenarios pass (39 checks, including both new ones). By hand: `debian:bookworm-slim` with curl but no CA bundle installs `ca-certificates`, then Neovim into a root-owned `/opt/nvim`; a `version` of `0.9.5<newline>x` fails offline with "unknown version".

## 4. Release readiness

- [x] 4.1 Run the full local check before release: the default test plus all scenarios on arm64 pass, CI is green on the pull request, and every by-hand result from 2.1, 3.1, 3.2 and 3.6 is recorded in this file.
  - Result (2026-12-17): the default test and all 6 scenarios pass on arm64 (3.9), all 7 CI checks on PR #2 are green, and the by-hand results are recorded under 2.1, 3.1, 3.2, 3.6 and 3.9.

## Workflow follow-up

- Merge, run the release workflow, and set the `neovim` GHCR package visibility to Public (README: Publishing).
- In `~/dotfiles/devcontainer/default-features.json`, replace `ghcr.io/duduribeiro/devcontainer-features/neovim:1` with `ghcr.io/timswinkels/devcontainer-features/neovim:1`. Rebuild with `dc-up` and check that `nvim` and LazyVim start.
- Archive the change.
