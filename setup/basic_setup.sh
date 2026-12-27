#!/bin/bash

# Script for basic server setup
# status: tested on Debian 13
# published by: Deepak Raj
# published on: 2024-08-28
#
# Optional settings:
#   TIMEZONE=Europe/Berlin bash basic_setup.sh
#   NEW_USER=admin bash basic_setup.sh     (also creates a passwordless sudo user)

set -euo pipefail

# shellcheck source=../lib/common.sh
. "$(dirname "${BASH_SOURCE[0]}")/../lib/common.sh"

require_supported_distro

TIMEZONE="${TIMEZONE:-Asia/Kolkata}"
NEW_USER="${NEW_USER:-}"

install_basic_packages() {
    local packages=(curl wget git unzip nano nmap htop ca-certificates)
    if is_apt; then
        packages+=(vim ufw build-essential gnupg lsb-release)
    else
        enable_epel # for htop
        packages+=(vim-enhanced firewalld gcc gcc-c++ make gnupg2)
    fi
    pkg_install "${packages[@]}"
}

add_new_user() {
    local sudoers_file="/etc/sudoers.d/$NEW_USER" admin_group="wheel"
    if is_apt; then admin_group="sudo"; fi

    if id "$NEW_USER" >/dev/null 2>&1; then
        log "User $NEW_USER already exists."
    else
        log "Adding new user $NEW_USER..."
        as_root useradd -m -s /bin/bash "$NEW_USER"
        as_root passwd "$NEW_USER"
    fi
    as_root usermod -aG "$admin_group" "$NEW_USER"
    echo "$NEW_USER ALL=(ALL) NOPASSWD:ALL" | as_root tee "$sudoers_file" >/dev/null
    as_root chmod 0440 "$sudoers_file"

    # A broken sudoers file can lock everyone out of sudo
    if ! as_root visudo -cf "$sudoers_file"; then
        as_root rm -f "$sudoers_file"
        die "Invalid sudoers entry removed."
    fi
    log "User $NEW_USER can now use sudo without a password."
}

log "Updating the system..."
pkg_upgrade

log "Installing basic packages..."
install_basic_packages

log "Setting timezone to $TIMEZONE..."
as_root timedatectl set-timezone "$TIMEZONE"

if [ -n "$NEW_USER" ]; then
    add_new_user
fi
log "Server setup is complete!"
