#!/bin/bash

# Script to back up a directory and delete the oldest backups
# status: not tested
# published by: Deepak Raj
# published on: 2026-12-27
#
# Usage: bash backup_directory.sh <directory> <backup_folder> [backups_to_keep]
# Keeps 7 backups by default. Example for cron, every night at 02:00:
#   0 2 * * * bash /path/to/backup_directory.sh /srv/app /mnt/backups 14

set -euo pipefail

# shellcheck source=../lib/common.sh
. "$(dirname "${BASH_SOURCE[0]}")/../lib/common.sh"

KEEP="${3:-7}"
if [[ "$#" -lt 2 || "$#" -gt 3 || ! "$KEEP" =~ ^[1-9][0-9]*$ ]]; then
    die "Usage: $0 <directory> <backup_folder> [backups_to_keep]"
fi
[ -d "$1" ] || die "$1 is not a directory."

SOURCE=$(realpath "$1")
mkdir -p "$2"
DEST=$(realpath "$2")
[ "$SOURCE" != "/" ] || die "Backing up / is not supported."
[[ "$DEST/" != "$SOURCE/"* ]] || die "The backup folder is inside $SOURCE, so backups would contain each other."

NAME=$(basename "$SOURCE")
ARCHIVE="$DEST/${NAME}_$(date +%Y-%m-%d_%H%M%S).tar.gz"
# Written under another name first, so a failed run never looks like a backup
trap 'rm -f -- "$ARCHIVE.partial"' EXIT

log "Backing up $SOURCE..."
(umask 077 && tar -czf "$ARCHIVE.partial" -C "$(dirname "$SOURCE")" -- "$NAME")
gzip -t < "$ARCHIVE.partial"
mv -- "$ARCHIVE.partial" "$ARCHIVE"

keep_newest "$KEEP" "$DEST/${NAME}"_[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]_[0-9][0-9][0-9][0-9][0-9][0-9].tar.gz
log "Saved $ARCHIVE ($(du -h "$ARCHIVE" | cut -f1))"
echo "Restore it with: tar -xzf '$ARCHIVE' -C <folder>"
