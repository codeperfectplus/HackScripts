#!/bin/bash

# Script to setup OpenSSH server and firewall
# status: tested on Debian 13
# published by: Deepak Raj
# published on: 2024-08-28

set -euo pipefail

# shellcheck source=../lib/common.sh
. "$(dirname "${BASH_SOURCE[0]}")/../lib/common.sh"

require_root
require_supported_distro

log "Installing OpenSSH Server and a firewall..."
pkg_refresh
if is_apt; then
    pkg_install openssh-server ufw
else
    pkg_install openssh-server firewalld
fi

# Newer Ubuntu releases start sshd on demand through ssh.socket
if systemctl is-enabled --quiet ssh.socket 2>/dev/null; then
    systemctl start ssh.socket
else
    systemctl enable --now "$(service_name ssh)"
fi

# Open the ports sshd really uses: enabling the firewall with only port 22 open
# would lock you out of a server that listens elsewhere.
mapfile -t PORTS < <(sshd_ports)
for port in "${PORTS[@]}"; do
    log "Allowing SSH traffic on port $port..."
    allow_port "$port"
done

log "Enabling the firewall..."
if is_apt; then
    ufw --force enable
else
    systemctl enable --now firewalld
fi

USERNAME=$(target_user)
IP_ADDRESS=$(hostname -I | awk '{print $1}')
[ -n "$IP_ADDRESS" ] || die "SSH is set up, but no IP address was found. Check your network settings."

SSH_COMMAND="ssh"
if [ "${PORTS[0]}" != "22" ]; then
    SSH_COMMAND="ssh -p ${PORTS[0]}"
fi

echo "====================================="
echo "OpenSSH Server has been installed and configured."
echo
echo "IP Address: $IP_ADDRESS"
echo "Username:   $USERNAME"
echo
echo "To log in from another machine, use the following command:"
echo "$SSH_COMMAND $USERNAME@$IP_ADDRESS"
echo "====================================="

if ! confirm "Do you want to test the SSH connection now?"; then
    echo "SSH connection test skipped."
    exit 0
fi
run_as "$USERNAME" ssh -p "${PORTS[0]}" "$USERNAME@$IP_ADDRESS" true || die "SSH connection test failed."
log "SSH connection test successful."
