#!/bin/bash

# Script to check when the SSL certificates of websites expire
# status: not tested
# published by: Deepak Raj
# published on: 2026-12-27
#
# Exits with 1 if a certificate expires soon or cannot be checked, so it can be
# used from cron.
# Usage: bash check_ssl_expiry.sh [-d warning_days] host[:port] ...

set -euo pipefail

# shellcheck source=../lib/common.sh
. "$(dirname "${BASH_SOURCE[0]}")/../lib/common.sh"

WARNING_DAYS=30
usage() {
    echo "Usage: $0 [-d warning_days] host[:port] ..." >&2
    exit 1
}

while getopts "d:" option; do
    case "$option" in
        d) WARNING_DAYS="$OPTARG" ;;
        *) usage ;;
    esac
done
shift $((OPTIND - 1))
[[ "$#" -gt 0 && "$WARNING_DAYS" =~ ^[0-9]+$ ]] || usage

status=0
for target in "$@"; do
    host="${target%%:*}"
    port=443
    if [[ "$target" == *:* ]]; then port="${target##*:}"; fi

    end_date=$(timeout 10 openssl s_client -connect "$host:$port" -servername "$host" </dev/null 2>/dev/null |
        openssl x509 -noout -enddate 2>/dev/null | cut -d= -f2 || true)
    if [ -z "$end_date" ]; then
        echo "FAILED   $target: no certificate received"
        status=1
        continue
    fi

    seconds_left=$(($(date -d "$end_date" +%s) - $(date +%s)))
    days_left=$((seconds_left / 86400))
    if ((seconds_left <= 0)); then
        echo "EXPIRED  $target: $end_date"
        status=1
    elif ((days_left < WARNING_DAYS)); then
        echo "WARNING  $target: $days_left days left ($end_date)"
        status=1
    else
        echo "OK       $target: $days_left days left ($end_date)"
    fi
done
exit "$status"
