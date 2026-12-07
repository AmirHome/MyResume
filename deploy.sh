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

# macOS ships openrsync, which does not apply --chmod to the root folder, so
# public_html can end up 700 (the local folder's mode) and the whole site
# returns 403. Fix the modes on the server after every live upload and check.
if [[ -z "$MODE" ]]; then
    ROOT_MODE="$(ssh -p "$SSH_PORT" "$SSH_USER@$SSH_HOST" "
        chmod 755 '$REMOTE_DIR' &&
        find '$REMOTE_DIR' -type d -perm 700 -exec chmod 755 {} + &&
        find '$REMOTE_DIR' -type f -perm 600 -exec chmod 644 {} + &&
        stat -c %a '$REMOTE_DIR'")"
    if [[ "$ROOT_MODE" != "755" ]]; then
        echo "public_html mode is $ROOT_MODE, expected 755. The site may return 403." >&2
        exit 1
    fi
    echo "Permissions checked: public_html is 755."
    echo "Next: flush the Dynamic Cache in SiteGround Site Tools (Speed > Caching)."
fi
