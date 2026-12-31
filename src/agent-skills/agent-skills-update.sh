#!/bin/sh
# Installed by the 'agent-skills' dev container feature. Clones the repo with your agent skills, or
# pulls it, and links what is in it into the config folders of your agents.
#
# It always exits 0: postAttachCommand runs it, and `devcontainer up` fails when that command does.

SHARE_DIR=/usr/local/share/agent-skills-feature
config="${XDG_CONFIG_HOME:-${HOME}/.config}"
clone="${config}/agent-skills/repo"

warn() {
    echo "agent-skills: $*" >&2
}

stop() {
    warn "$*"
    exit 0
}

# Leaves out a password or token in an https URL
printable() {
    printf '%s' "$1" | sed 's#^\(http[s]*://\)[^/@]*@#\1#'
}

# For the git commands that use the network: never wait for input, or for a server that is gone
remote_git() {
    if command -v timeout >/dev/null 2>&1; then
        timeout 120 git "$@"
    else
        git "$@"
    fi
}
export GIT_TERMINAL_PROMPT=0
ssh_command="${GIT_SSH_COMMAND:-$(git config --global core.sshCommand || echo ssh)}"
export GIT_SSH_COMMAND="${ssh_command} -o BatchMode=yes -o ConnectTimeout=10 -o 'GlobalKnownHostsFile=/etc/ssh/ssh_known_hosts ${SHARE_DIR}/known_hosts'"

get_repo() {
    # Clone next to the final place, so an interrupted clone is never taken for a complete one
    new="${clone}.new.$$"
    trap 'rm -rf "${new}"' EXIT
    mkdir -p "${clone%/*}" || stop "could not create ${clone%/*}"
    remote_git clone -q -- "${repo}" "${new}" || stop "could not clone $(printable "${repo}")"
    [ -e "${clone}" ] || mv "${new}" "${clone}" || stop "could not create ${clone}"
}

update_repo() {
    if [ -n "$(git -C "${clone}" status --porcelain)" ]; then
        warn "${clone} has uncommitted changes, so it is not updated"
        return
    fi
    old="$(git -C "${clone}" config remote.origin.url)"
    [ -z "${repo}" ] || [ "${repo}" = "${old}" ] || git -C "${clone}" remote set-url origin "${repo}"
    remote_git -C "${clone}" pull -q --ff-only && return
    warn "could not update ${clone}"
    if [ -n "${repo}" ] && [ "${repo}" != "${old}" ]; then
        git -C "${clone}" remote set-url origin "${old}"
        warn "it is a clone of $(printable "${old}"). To switch to $(printable "${repo}"), remove it and run agent-skills-update"
    fi
}

# usage: link <path in the repo> <target>. Only ever replaces a link into the clone.
link() {
    [ -e "${clone}/$1" ] || return 1
    case "$(readlink "$2")" in
        "${clone}/$1") return 0 ;;
        "${clone}"/*) rm "$2" ;;
    esac
    if [ -e "$2" ] || [ -L "$2" ]; then
        warn "$2 already exists, so the one from the repo is not used"
        return 1
    fi
    if ! { mkdir -p "${2%/*}" && ln -s "${clone}/$1" "$2"; }; then
        warn "could not create $2"
        return 1
    fi
}

# Removes the links in a folder whose file is gone from the repo
clean() {
    for item in "$1"/*; do
        case "$(readlink "${item}")" in
            "${clone}"/*) [ -e "${item}" ] || rm "${item}" ;;
        esac
    done
}

# usage: link_skills <skills folder>. Sets count to the number of linked skills.
link_skills() {
    count=0
    clean "$1"
    for file in "${clone}"/skills/*/SKILL.md; do
        name="${file%/SKILL.md}"
        name="${name##*/}"
        link "skills/${name}" "$1/${name}" && count=$((count + 1))
    done
}

# usage: link_subagents <folder in the repo> <extension> <subagents folder>
link_subagents() {
    clean "$3"
    for file in "${clone}/$1"/*."$2"; do
        link "$1/${file##*/}" "$3/${file##*/}"
    done
}

# usage: link_instructions <file in the repo> <config folder>
link_instructions() {
    clean "$2"
    link "$1" "$2/${1##*/}"
}

command -v git >/dev/null 2>&1 || stop "git is not installed"
repo="${AGENT_SKILLS_REPO:-$(cat "${SHARE_DIR}/repo" 2>/dev/null)}"

if [ -e "${clone}/.git" ]; then
    update_repo
elif [ -e "${clone}" ]; then
    stop "${clone} is not a git repo, so there is nothing to link"
elif [ -n "${repo}" ]; then
    get_repo
else
    echo "Agent skills: no repo set. Use the feature option 'repo' or the variable AGENT_SKILLS_REPO."
    exit 0
fi

agents="$(cat "${SHARE_DIR}/agents" 2>/dev/null)"
for agent in ${agents}; do
    # Subagents and instructions differ per agent, so each has its own files in the repo
    case "${agent}" in
        claude)
            home="${CLAUDE_CONFIG_DIR:-${HOME}/.claude}"
            link_skills "${home}/skills"
            link_subagents agents md "${home}/agents"
            link_instructions claude/CLAUDE.md "${home}"
            ;;
        codex)
            home="${CODEX_HOME:-${HOME}/.codex}"
            link_subagents codex/agents toml "${home}/agents"
            link_instructions codex/AGENTS.md "${home}"
            ;;
        opencode)
            home="${config}/opencode"
            link_subagents opencode/agents md "${home}/agents"
            link_instructions opencode/AGENTS.md "${home}"
            ;;
    esac
done
# Codex, opencode, Cursor, Gemini CLI, Copilot and Pi all read this folder
link_skills "${HOME}/.agents/skills"

[ "${count}" -gt 0 ] || warn "found no skills to link. They have to be in skills/<name>/SKILL.md"
echo "Agent skills: ${count} linked from ${clone} ($(git -C "${clone}" log -1 --format='%h %s')). Own files for: ${agents:-no agents}"
exit 0
