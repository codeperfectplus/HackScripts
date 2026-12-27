#!/bin/bash

# Script to send a desktop notification repeatedly
# status: tested
# published by: Deepak Raj
# published on: 2024-08-30

set -euo pipefail

TITLE="Notification"
MESSAGE="This is a sample notification."
INTERVAL=1
COUNT=0

usage() {
    cat <<EOF
Usage: $0 [-t title] [-m message] [-i seconds] [-n count]
  -t  Title (default: "$TITLE")
  -m  Message (default: "$MESSAGE")
  -i  Seconds between notifications (default: $INTERVAL)
  -n  How many to send, 0 to keep going until Ctrl+C (default: $COUNT)
EOF
}

while getopts "t:m:i:n:h" option; do
    case "$option" in
        t) TITLE="$OPTARG" ;;
        m) MESSAGE="$OPTARG" ;;
        i) INTERVAL="$OPTARG" ;;
        n) COUNT="$OPTARG" ;;
        h) usage; exit 0 ;;
        *) usage >&2; exit 1 ;;
    esac
done

if ! [[ "$INTERVAL" =~ ^[0-9]+(\.[0-9]+)?$ && "$COUNT" =~ ^[0-9]+$ ]]; then
    usage >&2
    exit 1
fi

if ! command -v notify-send >/dev/null; then
    echo "notify-send is not installed. Install libnotify-bin (Debian/Ubuntu) or libnotify (Fedora/RHEL)" >&2
    exit 1
fi

# Update one notification in place instead of piling up a new one every time.
# notify-send before 0.8 (Ubuntu 22.04) cannot do that.
can_replace=false
if notify-send --help | grep -- "--replace-id" >/dev/null; then
    can_replace=true
fi
notification_id=""

send_notification() {
    if "$can_replace"; then
        notification_id=$(notify-send --print-id ${notification_id:+--replace-id="$notification_id"} -- "$TITLE" "$MESSAGE")
    else
        notify-send -- "$TITLE" "$MESSAGE"
    fi
}

trap 'echo; echo "Stopping notifications."; exit 0' INT TERM

if ((COUNT == 0)); then
    echo "Press Ctrl+C to stop notifications."
fi

sent=0
while true; do
    send_notification
    sent=$((sent + 1))
    if ((COUNT > 0 && sent >= COUNT)); then
        break
    fi
    sleep "$INTERVAL"
done
