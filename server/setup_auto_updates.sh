#!/bin/bash

# Script to install security updates automatically
# status: tested on Debian 13
# published by: Deepak Raj
# published on: 2026-12-27
#
# Never reboots by itself.
# Usage: sudo bash setup_auto_updates.sh

set -euo pipefail

# shellcheck source=../lib/common.sh
. "$(dirname "${BASH_SOURCE[0]}")/../lib/common.sh"

require_root
require_supported_distro

if is_apt; then
    pkg_refresh
    pkg_install unattended-upgrades
    cat > /etc/apt/apt.conf.d/20auto-upgrades <<EOF
APT::Periodic::Update-Package-Lists "1";
APT::Periodic::Unattended-Upgrade "1";
EOF
    systemctl enable --now apt-daily.timer apt-daily-upgrade.timer
    log "Security updates are now installed daily."
    echo "Try it without changing anything: sudo unattended-upgrade --dry-run --debug"
    exit 0
fi

UPGRADE_TYPE="security"
if [ "$OS_ID" = "centos" ]; then
    # CentOS Stream does not mark security updates, so that filter finds nothing
    UPGRADE_TYPE="default"
fi
CONFIG="/etc/dnf/automatic.conf"
TIMER="dnf-automatic.timer"
if is_fedora; then
    pkg_install dnf5-plugin-automatic
    TIMER="dnf5-automatic.timer"
else
    pkg_install dnf-automatic
fi

if [ -f "$CONFIG" ]; then
    cp -p "$CONFIG" "$CONFIG.backup.$(date +%Y%m%d%H%M%S)"
fi
cat > "$CONFIG" <<EOF
[commands]
upgrade_type = $UPGRADE_TYPE
download_updates = yes
apply_updates = yes

[emitters]
emit_via = stdio
EOF
systemctl enable --now "$TIMER"
log "Updates (type: $UPGRADE_TYPE) are now installed automatically. Check with: systemctl list-timers $TIMER"
