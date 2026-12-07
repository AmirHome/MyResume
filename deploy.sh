#!/usr/bin/env bash
# Publish amirhome.com to SiteGround over SSH with rsync.
#
# Usage:
#   ./deploy.sh            dry-run: list what would change, change nothing
#   ./deploy.sh --live     upload for real
#
# Needs the SSH key AmirHomeGeneral loaded in the agent:
#   ssh-add --apple-use-keychain ~/.ssh/AmirHomeGeneral
#
# Safety:
#   - Never deletes files on the server (no --delete), so .well-known
#     (SSL renewal) and anything else that exists only on the server stays.
#   - Refuses to run with uncommitted changes, so the live site always
#     matches a commit on GitHub.

set -euo pipefail

SSH_HOST="ssh.amirhome.com"
SSH_PORT="18765"
SSH_USER="u1551-kpcpjspzgbez"
REMOTE_DIR="www/amirhome.com/public_html/"

cd "$(dirname "$0")"

if [[ -n "$(git status --porcelain)" ]]; then
    echo "Uncommitted changes found. Commit them first, then deploy." >&2
    git status --short >&2
    exit 1
fi

MODE="--dry-run"
if [[ "${1:-}" == "--live" ]]; then
    MODE=""
    echo "Deploying commit $(git rev-parse --short HEAD) to amirhome.com (LIVE)"
else
    echo "Dry-run for commit $(git rev-parse --short HEAD); nothing will change. Use --live to deploy."
fi

rsync -rlptvzc --chmod=Du=rwx,Dgo=rx,Fu=rw,Fgo=r $MODE \
    --exclude ".git/" \
    --exclude ".github/" \
    --exclude ".idea/" \
    --exclude ".claude/" \
    --exclude ".DS_Store" \
    --exclude "README.md" \
    --exclude "deploy.sh" \
    -e "ssh -p $SSH_PORT" \
    ./ "$SSH_USER@$SSH_HOST:$REMOTE_DIR"
