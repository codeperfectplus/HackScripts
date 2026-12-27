#!/bin/bash

# Script to back up all PostgreSQL databases and delete the oldest backups
# status: tested on Debian 13
# published by: Deepak Raj
# published on: 2026-12-27
#
# Usage: sudo bash backup_postgres.sh <backup_folder> [backups_to_keep]
# Keeps 7 backups of each database by default.

set -euo pipefail

# shellcheck source=../lib/common.sh
. "$(dirname "${BASH_SOURCE[0]}")/../lib/common.sh"

require_root
KEEP="${2:-7}"
if [[ "$#" -lt 1 || "$#" -gt 2 || ! "$KEEP" =~ ^[1-9][0-9]*$ ]]; then
    die "Usage: $0 <backup_folder> [backups_to_keep]"
fi

mkdir -p "$1"
DEST=$(realpath "$1")
STAMP=$(date +%Y-%m-%d_%H%M%S)
STAMP_PATTERN="[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]_[0-9][0-9][0-9][0-9][0-9][0-9]"
umask 077 # the dumps contain all data and password hashes
cd /      # the postgres user may not be allowed to read the current directory

# save <name> <extension> <command...>: written under another name first, so a
# failed run never looks like a backup
save() {
    local prefix="$DEST/$1" extension="$2"
    shift 2
    if ! run_as postgres "$@" > "${prefix}_$STAMP.partial"; then
        rm -f -- "${prefix}_$STAMP.partial"
        die "Backup of $prefix failed."
    fi
    mv -- "${prefix}_$STAMP.partial" "${prefix}_$STAMP.$extension"
    echo "Saved ${prefix}_$STAMP.$extension"
    # shellcheck disable=SC2086 # the pattern has to expand
    keep_newest "$KEEP" "$prefix"_$STAMP_PATTERN."$extension"
}

databases=$(run_as postgres psql -AtXc "SELECT datname FROM pg_database WHERE datallowconn AND NOT datistemplate")

log "Backing up roles and databases to $DEST..."
save globals sql pg_dumpall --globals-only
while IFS= read -r database; do
    save "db_${database//\//_}" dump pg_dump --format=custom --dbname="$database" < /dev/null
done <<< "$databases"

log "Backup finished."
echo "Restore the roles:    sudo -u postgres psql -f globals_....sql"
echo "Restore one database: sudo -u postgres pg_restore --create --dbname=postgres < db_NAME_....dump"
