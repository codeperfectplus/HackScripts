#!/bin/bash

# Script to allow only key-based SSH logins
# status: tested on Debian 13
# published by: Deepak Raj
# published on: 2026-12-27
#
# Turns off password logins once it has checked that you have a key installed.
# Usage: sudo bash harden_ssh.sh [--undo]

set -euo pipefail

# shellcheck source=../lib/common.sh
. "$(dirname "${BASH_SOURCE[0]}")/../lib/common.sh"

require_root

# sshd uses the first value it reads, so this file must sort before the others
CONFIG="/etc/ssh/sshd_config.d/00-hackscripts.conf"
SERVICE=$(service_name ssh)

if [ "${1:-}" = "--undo" ]; then
    [ -f "$CONFIG" ] || die "$CONFIG does not exist; nothing to undo."
    rm -f "$CONFIG"
    systemctl reload-or-restart "$SERVICE"
    log "Removed $CONFIG. The previous SSH settings are active again."
    exit 0
elif [ "$#" -gt 0 ]; then
    die "Usage: $0 [--undo]"
fi

user=$(target_user)
auth_keys="$(user_home "$user")/.ssh/authorized_keys"
if ! ssh-keygen -l -f "$auth_keys" >/dev/null 2>&1; then
    die "$user has no valid key in $auth_keys. Add one first (ssh-copy-id), or you would lock yourself out."
fi

echo "These keys will be able to log in as $user:"
ssh-keygen -l -f "$auth_keys"
confirm "Do you have one of the private keys, and should password logins be turned off?" || die "Nothing was changed."

mkdir -p "$(dirname "$CONFIG")"
cat > "$CONFIG" <<EOF
PasswordAuthentication no
KbdInteractiveAuthentication no
PermitRootLogin prohibit-password
MaxAuthTries 4
X11Forwarding no
EOF

# Check the result before sshd uses it; an old sshd_config may not include the
# sshd_config.d directory at all.
mkdir -p /run/sshd
if ! sshd -T | grep -x "passwordauthentication no" >/dev/null; then
    rm -f "$CONFIG"
    die "sshd did not accept the settings, so they were removed again."
fi
systemctl reload-or-restart "$SERVICE"

log "Password logins are off. Keep this session open and test a new login before you leave."
echo "To go back: sudo bash $0 --undo"
