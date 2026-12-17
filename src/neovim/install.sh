#!/bin/sh
set -e

# Options from devcontainer-feature.json arrive as upper-case environment
# variables. Copy VERSION right away: other scripts (such as /etc/os-release)
# also use that name.
NVIM_VERSION="${VERSION:-stable}"

GITHUB_REPO="neovim/neovim"
API_URL="https://api.github.com/repos/${GITHUB_REPO}/releases/tags"
DOWNLOAD_URL="https://github.com/${GITHUB_REPO}/releases/download"
# Not /usr/local/lib/nvim: the official binaries have that path compiled in as
# their lib dir. If the install root sat there, Neovim would put the root on
# 'runtimepath' and miss its bundled tree-sitter parsers.
INSTALL_DIR="/opt/nvim"
BIN_LINK="/usr/local/bin/nvim"

echo "Activating feature 'neovim' (version: ${NVIM_VERSION})"

die() {
    echo "neovim feature: $*" >&2
    exit 1
}

# The 'install.sh' entrypoint script is always executed as the root user.
if [ "$(id -u)" -ne 0 ]; then
    die "this script must be run as root."
fi

# --- Checks that need no network ---------------------------------------------

# Map the version option to a release tag. The devcontainer tooling does not
# validate option values, so check the format and the oldest supported release
# here, before anything is downloaded.
case "${NVIM_VERSION}" in
    stable | nightly)
        TAG="${NVIM_VERSION}"
        ;;
    *)
        number="${NVIM_VERSION#v}"
        # The case rejects anything but digits and dots (a newline included)
        # before grep, which would accept a value if any one line matched.
        case "${number}" in
            '' | *[!0-9.]*) die "unknown version '${NVIM_VERSION}'. Use stable, nightly or an exact release X.Y.Z (0.10.4 or later)." ;;
        esac
        if ! printf '%s\n' "${number}" | grep -Eq '^(0|[1-9][0-9]{0,3})\.(0|[1-9][0-9]{0,3})\.(0|[1-9][0-9]{0,3})$'; then
            die "unknown version '${NVIM_VERSION}'. Use stable, nightly or an exact release X.Y.Z (0.10.4 or later)."
        fi
        major="${number%%.*}"
        rest="${number#*.}"
        minor="${rest%%.*}"
        patch="${rest#*.}"
        # 0.10.4 is the first release with an arm64 build and today's asset names.
        if [ "${major}" -eq 0 ] && { [ "${minor}" -lt 10 ] || { [ "${minor}" -eq 10 ] && [ "${patch}" -lt 4 ]; }; }; then
            die "version '${NVIM_VERSION}' is too old. The oldest supported release is 0.10.4."
        fi
        TAG="v${number}"
        ;;
esac

# Neovim's Linux builds are linked against glibc and cannot run on musl.
if [ -f /etc/alpine-release ] || ldd --version 2>&1 | grep -qi musl; then
    die "musl-based images (such as Alpine) aren't supported: Neovim publishes glibc builds only. Install the distro's 'neovim' package instead (on Alpine: apk add neovim)."
fi

machine="$(uname -m)"
case "${machine}" in
    x86_64 | amd64) ARCH="x86_64" ;;
    aarch64 | arm64) ARCH="arm64" ;;
    *) die "unsupported architecture '${machine}'. Neovim publishes Linux builds for x86_64 and arm64 only." ;;
esac
ASSET="nvim-linux-${ARCH}.tar.gz"

# --- Prerequisites -----------------------------------------------------------

# Only install what is missing.
missing=""
command -v curl >/dev/null 2>&1 || missing="${missing} curl"
# curl can be present without a CA bundle (libcurl only recommends it on Debian).
if [ ! -s /etc/ssl/certs/ca-certificates.crt ] && [ ! -s /etc/pki/tls/certs/ca-bundle.crt ]; then
    missing="${missing} ca-certificates"
fi
command -v tar >/dev/null 2>&1 || missing="${missing} tar"
command -v gzip >/dev/null 2>&1 || missing="${missing} gzip"
command -v sha256sum >/dev/null 2>&1 || missing="${missing} coreutils"

if [ -n "${missing}" ]; then
    echo "Installing missing packages:${missing}"
    if command -v apt-get >/dev/null 2>&1; then
        export DEBIAN_FRONTEND=noninteractive
        apt-get update -y
        # shellcheck disable=SC2086
        apt-get install -y --no-install-recommends ${missing}
        rm -rf /var/lib/apt/lists/*
    elif command -v dnf >/dev/null 2>&1; then
        # shellcheck disable=SC2086
        dnf install -y ${missing}
        dnf clean all
    elif command -v yum >/dev/null 2>&1; then
        # shellcheck disable=SC2086
        yum install -y ${missing}
        yum clean all
    else
        die "no supported package manager found. Install these first:${missing}"
    fi
fi

WORK_DIR="$(mktemp -d)"
STAGING_DIR=""
cleanup() {
    rm -rf "${WORK_DIR}"
    if [ -n "${STAGING_DIR}" ]; then
        rm -rf "${STAGING_DIR}"
    fi
}
trap cleanup EXIT

# --- Release lookup and checksum ---------------------------------------------

# One API call gives the release's assets and, for releases from 0.11.3 on,
# each asset's SHA-256 digest.
release_json="${WORK_DIR}/release.json"
status="$(curl -sSL --retry 3 -o "${release_json}" -w '%{http_code}' \
    -H 'Accept: application/vnd.github+json' "${API_URL}/${TAG}" 2>"${WORK_DIR}/curl.err")" || status="000"
case "${status}" in
    200) ;;
    404) die "no such release: Neovim has no release tagged '${TAG}'." ;;
    000) die "could not retrieve the release checksum: GitHub's API is unreachable ($(tr '\n' ' ' <"${WORK_DIR}/curl.err"))." ;;
    403 | 429) die "could not retrieve the release checksum: GitHub's API answered HTTP ${status}, probably its rate limit of 60 requests an hour per IP address. Try again later." ;;
    *) die "could not retrieve the release checksum: GitHub's API answered HTTP ${status}." ;;
esac

# Read the "digest" that follows this asset's "name". The JSON is split on
# commas so this works whether or not the API pretty-prints it. A miss is not
# fatal: older releases publish checksum files instead.
expected="$(tr ',' '\n' <"${release_json}" | sed 's/^[[:space:]]*//' | awk -v asset="${ASSET}" '
    $0 ~ "^\"name\": *\"" asset "\"$" { found = 1; next }
    found && /^"browser_download_url":/ { exit }
    found && /^"digest":/ { print; exit }
' | sed -n 's/^"digest": *"sha256:\([0-9a-f]\{64\}\)"$/\1/p')"

if [ -z "${expected}" ]; then
    if ! grep -q "\"name\": *\"${ASSET}\"" "${release_json}"; then
        die "release ${TAG} has no asset ${ASSET}."
    fi
    # 0.11.0 to 0.11.2 publish shasum.txt; 0.10.4 publishes <asset>.sha256sum.
    for sums in shasum.txt "${ASSET}.sha256sum"; do
        status="$(curl -sSL --retry 3 -o "${WORK_DIR}/sums" -w '%{http_code}' \
            "${DOWNLOAD_URL}/${TAG}/${sums}" 2>"${WORK_DIR}/curl.err")" || status="000"
        case "${status}" in
            200) ;;
            404) continue ;;
            000) die "could not retrieve the release checksum: downloading ${sums} failed ($(tr '\n' ' ' <"${WORK_DIR}/curl.err"))." ;;
            *) die "could not retrieve the release checksum: downloading ${sums} answered HTTP ${status}." ;;
        esac
        expected="$(awk -v asset="${ASSET}" '$2 == asset || $2 == "*" asset { print $1; exit }' "${WORK_DIR}/sums")"
        if printf '%s\n' "${expected}" | grep -Eq '^[0-9a-f]{64}$'; then
            break
        fi
        expected=""
    done
fi

if [ -z "${expected}" ]; then
    die "could not retrieve the release checksum: release ${TAG} publishes no SHA-256 for ${ASSET}. Refusing to install an unverified download."
fi

# --- Download, verify, install -----------------------------------------------

echo "Downloading ${ASSET} from release ${TAG}"
curl -fsSL --retry 3 -o "${WORK_DIR}/${ASSET}" "${DOWNLOAD_URL}/${TAG}/${ASSET}" ||
    die "could not download ${DOWNLOAD_URL}/${TAG}/${ASSET}."

if ! (cd "${WORK_DIR}" && printf '%s  %s\n' "${expected}" "${ASSET}" | sha256sum -c - >/dev/null 2>&1); then
    die "checksum mismatch for ${ASSET} (release ${TAG}). Expected SHA-256 ${expected}. Nothing was installed."
fi
echo "Verified SHA-256 of ${ASSET}"

# Unpack next to the final location (same filesystem), check that the binary
# runs on this image's C library, then swap it in. A rebuild never mixes files
# from two releases, and a failed check leaves no broken nvim behind.
mkdir -p "$(dirname "${INSTALL_DIR}")" "$(dirname "${BIN_LINK}")"
STAGING_DIR="$(mktemp -d "${INSTALL_DIR}.new.XXXXXX")"
# The archive records its files as uid 1001 (the build runner). Root's tar
# would keep that owner, letting a uid-1001 account replace what root runs.
tar -xzf "${WORK_DIR}/${ASSET}" -C "${STAGING_DIR}" --strip-components=1 --no-same-owner

if ! smoke="$("${STAGING_DIR}/bin/nvim" --version 2>&1)"; then
    printf '%s\n' "${smoke}" >&2
    die "the Neovim ${TAG} build can't run on this image. If the error above mentions GLIBC_, the image's glibc ($(ldd --version 2>&1 | head -n 1)) is older than this release needs: use a newer base image or an older Neovim version."
fi

rm -rf "${INSTALL_DIR}"
mv "${STAGING_DIR}" "${INSTALL_DIR}"
STAGING_DIR=""
chmod 755 "${INSTALL_DIR}"
ln -sfn "${INSTALL_DIR}/bin/nvim" "${BIN_LINK}"

echo "Done. Installed $("${BIN_LINK}" --version | head -n 1) at ${BIN_LINK}."
