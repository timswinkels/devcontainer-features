#!/bin/sh
set -e

# Options from devcontainer-feature.json arrive as upper-case environment variables.
REPO="${REPO:-}"
AGENTS="${AGENTS:-}"

echo "Activating feature 'agent-skills' (agents: ${AGENTS:-none})"

# The 'install.sh' entrypoint script is always executed as the root user.
if [ "$(id -u)" -ne 0 ]; then
    echo "This script must be run as root." >&2
    exit 1
fi

die() {
    echo "agent-skills feature: $*" >&2
    exit 1
}

agents="$(printf '%s' "${AGENTS}" | tr ',' ' ')"
set -f # a * is not a list of files
for agent in ${agents}; do
    case "${agent}" in
        claude | codex | opencode) ;;
        *) die "unknown agent '${agent}'. Use claude, codex or opencode, separated by commas." ;;
    esac
done
set +f

# The repo itself is cloned when the container starts: a build has no ssh-agent or git login.
# Only install what is missing for that.
missing=""
command -v git >/dev/null 2>&1 || missing="${missing} git"
[ -s /etc/ssl/certs/ca-certificates.crt ] || [ -s /etc/pki/tls/certs/ca-bundle.crt ] ||
    missing="${missing} ca-certificates"
if ! command -v ssh >/dev/null 2>&1; then
    if command -v dnf >/dev/null 2>&1 || command -v yum >/dev/null 2>&1; then
        missing="${missing} openssh-clients"
    else
        missing="${missing} openssh-client"
    fi
fi

if [ -n "${missing}" ]; then
    echo "Installing missing packages:${missing}"
    if command -v apt-get >/dev/null 2>&1; then
        export DEBIAN_FRONTEND=noninteractive
        apt-get update -y
        # shellcheck disable=SC2086
        apt-get install -y --no-install-recommends ${missing}
        rm -rf /var/lib/apt/lists/*
    elif command -v apk >/dev/null 2>&1; then
        # shellcheck disable=SC2086
        apk add --no-cache ${missing}
    elif command -v dnf >/dev/null 2>&1; then
        # shellcheck disable=SC2086
        dnf install -y ${missing}
    elif command -v yum >/dev/null 2>&1; then
        # shellcheck disable=SC2086
        yum install -y ${missing}
    else
        die "no supported package manager found. Install these first:${missing}"
    fi
fi

# Plain text files, so a value can never run as code.
SHARE_DIR=/usr/local/share/agent-skills-feature
mkdir -p "${SHARE_DIR}" /usr/local/bin
printf '%s\n' "${REPO}" > "${SHARE_DIR}/repo"
printf '%s\n' "${agents}" > "${SHARE_DIR}/agents"
# Published by GitHub (api.github.com/meta) and GitLab (docs.gitlab.com/user/gitlab_com)
cat > "${SHARE_DIR}/known_hosts" <<'KEYS'
github.com ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIOMqqnkVzrm0SdG6UOoqKLsabgH5C9okWi0dh2l9GKJl
gitlab.com ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIAfuCHKVTjquxvt6CM6tdG4SLp1Btn/nOeHHE5UOzRdf
KEYS
chmod 755 "${SHARE_DIR}"
chmod 644 "${SHARE_DIR}/repo" "${SHARE_DIR}/agents" "${SHARE_DIR}/known_hosts"

cp "$(dirname "$0")/agent-skills-update.sh" /usr/local/bin/agent-skills-update
chmod 755 /usr/local/bin/agent-skills-update

echo "Done. '${_REMOTE_USER:-the container user}' gets the skills when the container starts."
