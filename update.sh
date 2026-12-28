#!/usr/bin/env bash
ansi_yellow='\033[1;33m'
ansi_cyan='\033[1;36m'
ansi_green='\033[1;32m'
ansi_red='\033[1;31m'
reset='\033[0m'

LOG_FILE="$HOME/.update.log"
REPO="/etc/nixos"
HOST="uss-enterprise"
SSH_KEY="$HOME/.ssh/id_github"

usage() {
    cat <<EOF
Usage: $(basename "$0") [options]

Update the flake, rebuild NixOS, and commit/push the config in ${REPO}.

Options:
  -m, --message MSG   use MSG as the commit message, with the new
                      system version appended (default: the version alone)
  -n, --no-push       commit locally but don't push to GitHub
  -h, --help          show this help and exit
EOF
}

# --- argument parsing ---
commit_msg=""
do_push=true

while [[ $# -gt 0 ]]; do
    case "$1" in
        -m|--message)
            if [[ -z "${2-}" ]]; then
                printf "${ansi_red}error: $1 requires a message${reset}\n" >&2
                usage >&2
                exit 1
            fi
            commit_msg="$2"
            shift 2
            ;;
        --message=*)
            commit_msg="${1#*=}"
            if [[ -z "$commit_msg" ]]; then
                printf "${ansi_red}error: --message requires a message${reset}\n" >&2
                exit 1
            fi
            shift
            ;;
        -n|--no-push)
            do_push=false
            shift
            ;;
        -h|--help)
            usage
            exit 0
            ;;
        *)
            printf "${ansi_red}error: unknown option: $1${reset}\n" >&2
            usage >&2
            exit 1
            ;;
    esac
done

# Git runs as root (the repo is root-owned) but authenticates with the user's key.
# sudo -E keeps HOME, so the user's ~/.gitconfig identity is used for commits.
export GIT_SSH_COMMAND="ssh -i $SSH_KEY -o IdentitiesOnly=yes -o UserKnownHostsFile=$HOME/.ssh/known_hosts"
rgit() { sudo -E git -C "$REPO" "$@"; }

# The key is only needed for pushing
if $do_push && [[ ! -r "$SSH_KEY" ]]; then
    printf "${ansi_red}error: ssh key not found at ${SSH_KEY} (use -n to skip pushing)${reset}\n"
    exit 1
fi

# Print time since last update
if [[ -f "$LOG_FILE" ]]; then
    last_epoch=$(cat "$LOG_FILE")
    now_epoch=$(date +%s)
    diff=$(( now_epoch - last_epoch ))

    days=$(( diff / 86400 ))
    hours=$(( (diff % 86400) / 3600 ))
    minutes=$(( (diff % 3600) / 60 ))

    time_str=""
    [[ $days -gt 0 ]] && time_str+="${days}d "
    [[ $hours -gt 0 ]] && time_str+="${hours}h "
    [[ $minutes -gt 0 ]] && time_str+="${minutes}m"
    [[ -z "$time_str" ]] && time_str="just now"
    time_str="${time_str%" "}"

    printf "${ansi_cyan}last update ${time_str} ago...${reset}\n"
else
    printf "${ansi_cyan}no update log found — creating one after this run...${reset}\n"
fi

sleep 1
lsd --tree "$REPO"

printf "${ansi_yellow}(1/3) updating flake...${reset}\n"
if ! sudo nix flake update --flake "$REPO"; then
    printf "${ansi_red}error: flake update failed, aborting${reset}\n"
    exit 1
fi

printf "${ansi_yellow}(2/3) nixos-rebuild switch...${reset}\n"
# As root, nix builds in this process rather than in nix-daemon, so put it in the
# memory-capped slice from host.nix. choom makes it the first pick for the OOM killer.
sudo systemd-run --scope --quiet --collect --slice=nixbuild.slice -p OOMPolicy=continue \
    choom -n 500 -- nixos-rebuild switch --flake "$REPO#$HOST" 2>&1 | nom
rebuild_status=${PIPESTATUS[0]}

if [[ $rebuild_status -ne 0 ]]; then
    printf "${ansi_red}error: nixos-rebuild failed (exit ${rebuild_status}), skipping log and git${reset}\n"
    exit "$rebuild_status"
fi

# Only log the update once the rebuild has actually succeeded
date +%s > "$LOG_FILE"

# Take the version from the activated system, so it's always a single clean string
version=$(readlink -f /run/current-system | grep -oP "(?<=-${HOST}-)\S+")

# A custom message gets the version appended; otherwise the version is the message
if [[ -n "$commit_msg" ]]; then
    [[ -n "$version" ]] && commit_msg="$commit_msg $version"
elif [[ -n "$version" ]]; then
    commit_msg="$version"
else
    printf "${ansi_yellow}warning: could not parse version number and no -m given, skipping git commit${reset}\n"
    exit 0
fi

printf "${ansi_green}(3/3) committing config to git... [${commit_msg}]${reset}\n"
rgit add .
if rgit diff --cached --quiet; then
    printf "${ansi_cyan}nothing new to commit${reset}\n"
else
    rgit commit -m "$commit_msg"
fi

if ! $do_push; then
    printf "${ansi_cyan}--no-push given, skipping git push${reset}\n"
    exit 0
fi

# Push even when there was nothing to commit, so earlier unpushed commits go out too
if ! rgit push origin master; then
    printf "${ansi_red}warning: git push failed (commit is saved locally)${reset}\n"
    exit 1
fi
