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

# Leaves out a password or token in every http or https URL in the text, also one with a / in it
printable() {
    printf '%s' "$1" | sed 's#\(https*://\)[^[:space:]]*@#\1#gI'
}

# For the git commands that use the network: never wait for input, or for a server that is gone
remote_git() {
    if command -v timeout >/dev/null 2>&1; then
        set -- timeout 120 git "$@"
    else
        set -- git "$@"
    fi
    # git can repeat the URL in its errors, and then it prints a token that is used as the user name.
    # $(...) would wait for the processes that BusyBox's timeout leaves behind, so this uses a file.
    # It is removed while it is open, so an interrupted run can't leave a token behind.
    file="$(mktemp)" || return 1
    exec 3>"${file}"
    exec 4<"${file}"
    rm -f "${file}"
    "$@" 2>&3
    status=$?
    errors="$(cat <&4)"
    exec 3>&- 4<&-
    [ -z "${errors}" ] || warn "$(printable "${errors}")"
    return "${status}"
}
export GIT_TERMINAL_PROMPT=0
# This variable overrides the user's own setting, so start from that
ssh_command="${GIT_SSH_COMMAND:-$(git -C "$([ -e "${clone}/.git" ] && echo "${clone}" || echo /)" config core.sshCommand || echo ssh)}"
export GIT_SSH_COMMAND="${ssh_command} -o BatchMode=yes -o ConnectTimeout=10 -o 'GlobalKnownHostsFile=/etc/ssh/ssh_known_hosts ${SHARE_DIR}/known_hosts'"

# Two windows can attach at the same moment. -T and -n keep mv and ln from creating something
# inside a folder that the other run just made.

get_repo() {
    # Clone next to the final place, so an interrupted clone is never taken for a complete one
    new="${clone}.new.$$"
    trap 'rm -rf "${new}"' EXIT
    trap 'exit 0' HUP INT TERM
    mkdir -p "${clone%/*}" || stop "could not create ${clone%/*}"
    remote_git clone -q -- "${repo}" "${new}" || stop "could not clone $(printable "${repo}")"
    mv -T "${new}" "${clone}" 2>/dev/null || [ -e "${clone}/.git" ] || stop "could not create ${clone}"
}

update_repo() {
    if ! changes="$(git -C "${clone}" status --porcelain)"; then
        warn "could not read ${clone}, so it is not updated"
        return
    fi
    origin="$(git -C "${clone}" config remote.origin.url)"
    if [ -n "${repo}" ] && [ "${repo}" != "${origin}" ]; then
        warn "${clone} is a clone of $(printable "${origin}"), not of $(printable "${repo}"). To switch, push your changes in it, remove it and start the container again"
    fi
    if [ -n "${changes}" ]; then
        warn "${clone} has uncommitted changes, so it is not updated"
        return
    fi
    # Before git 2.27, pull.rebase wins over --ff-only
    remote_git -C "${clone}" pull -q --no-rebase --ff-only || warn "could not update ${clone}"
}

# usage: link <path in the repo> <target>. Never replaces what is there.
link() {
    [ -e "${clone}/$1" ] || return 1
    is_linked "$@" && return 0
    if [ -e "$2" ] || [ -L "$2" ]; then
        warn "$2 already exists, so the one from the repo is not used"
        return 1
    fi
    mkdir -p "${2%/*}" && ln -sn "${clone}/$1" "$2" 2>/dev/null
    is_linked "$@" && return 0
    warn "could not create $2"
    return 1
}

is_linked() {
    [ "$(readlink "$2")" = "${clone}/$1" ]
}

# Removes the links in a folder whose file is gone from the repo. The folder of a removed skill can
# stay behind in the clone, with files that git ignores.
clean() {
    for item in "$1"/*; do
        case "$(readlink "${item}")" in
            "${clone}"/skills/*) [ -e "${item}/SKILL.md" ] || rm "${item}" ;;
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
# Git refuses such a URL too, but printable can't find the end of a password with a space in it
case "${repo}" in
    [Hh][Tt][Tt][Pp]*://*[[:space:]]*)
        warn "the repo URL has a space in it, so it is not used. Write %20 instead"
        repo=""
        ;;
esac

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
