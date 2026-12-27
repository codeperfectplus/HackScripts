#!/bin/bash

# Script to set up time synchronization with chrony or systemd-timesyncd
# status: tested on Debian 13
# published by: Deepak Raj
# published on: 2024-08-28

set -euo pipefail

# shellcheck source=../lib/common.sh
. "$(dirname "${BASH_SOURCE[0]}")/../lib/common.sh"

usage() {
    echo "Usage: $0 [chrony|timesyncd]"
    echo "  chrony    - Install chrony, a full NTP client/server ('ntp' also works)"
    echo "  timesyncd - Use systemd-timesyncd, a lightweight client (Debian/Ubuntu only)"
    exit 1
}

# chrony replaces the old ntp package, which current distributions dropped. Its
# packaged configuration already uses the distribution's NTP servers.
install_chrony() {
    local service
    service=$(service_name chrony)
    pkg_refresh
    pkg_install chrony
    systemctl enable "$service"
    systemctl restart "$service"
    log "chrony is installed. Check it with: chronyc tracking"
}

install_timesyncd() {
    is_apt || die "systemd-timesyncd is not packaged for $OS_NAME. Use: $0 chrony"
    pkg_refresh
    pkg_install systemd-timesyncd

    # The empty NTP= clears servers set in timesyncd.conf, including the
    # invalid ones that earlier versions of this script wrote there.
    mkdir -p /etc/systemd/timesyncd.conf.d
    cat > /etc/systemd/timesyncd.conf.d/hackscripts.conf <<EOF
[Time]
NTP=
NTP=0.$APT_FAMILY.pool.ntp.org 1.$APT_FAMILY.pool.ntp.org 2.$APT_FAMILY.pool.ntp.org 3.$APT_FAMILY.pool.ntp.org
EOF
    systemctl enable systemd-timesyncd
    systemctl restart systemd-timesyncd
    log "systemd-timesyncd is configured. Check it with: timedatectl timesync-status"
}

[ "$#" -eq 1 ] || usage
case "$1" in
    chrony | ntp) action=install_chrony ;;
    timesyncd) action=install_timesyncd ;;
    *) usage ;;
esac

require_root
require_supported_distro
"$action"
