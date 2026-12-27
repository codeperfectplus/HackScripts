#!/bin/bash

# Script to install and configure fail2ban
# status: tested on Debian 13
# published by: Deepak Raj
# published on: 2024-08-28

set -euo pipefail

# shellcheck source=../lib/common.sh
. "$(dirname "${BASH_SOURCE[0]}")/../lib/common.sh"

require_root
require_supported_distro
JAIL_FILE="/etc/fail2ban/jail.local"

log "Installing fail2ban..."
pkg_refresh
enable_epel
# python3-systemd lets fail2ban read the journal; many systems no longer write
# failed logins to a log file
pkg_install fail2ban python3-systemd

if [ -f "$JAIL_FILE" ]; then
    backup="$JAIL_FILE.backup.$(date +%Y%m%d%H%M%S)"
    cp -p "$JAIL_FILE" "$backup"
    log "Existing configuration saved to $backup"
fi

# jail.local overrides the defaults and survives package updates
cat > "$JAIL_FILE" <<EOF
[DEFAULT]
# Ban a host for 10 minutes after 5 failures within 10 minutes
bantime = 10m
findtime = 10m
maxretry = 5

# Never ban this machine
ignoreip = 127.0.0.1/8 ::1

[sshd]
enabled = true
port = $(sshd_ports | paste -sd,)
backend = systemd
EOF

# add_web_jail <jail> <log file>: fail2ban refuses to start when an enabled jail
# has no log file, so skip web servers that are not installed.
add_web_jail() {
    [ -f "$2" ] || return 0
    cat >> "$JAIL_FILE" <<EOF

[$1]
enabled = true
backend = auto
port = http,https
logpath = $2
EOF
}
add_web_jail apache-auth /var/log/apache2/error.log
add_web_jail apache-auth /var/log/httpd/error_log
add_web_jail nginx-http-auth /var/log/nginx/error.log

log "Checking the configuration and starting fail2ban..."
fail2ban-client -t
systemctl enable fail2ban
systemctl restart fail2ban

# The server needs a moment before it accepts commands
for _ in {1..10}; do
    if fail2ban-client ping >/dev/null 2>&1; then
        fail2ban-client status
        log "Fail2ban is installed and running."
        exit 0
    fi
    sleep 1
done
die "Fail2ban did not start. Check: journalctl -u fail2ban"
