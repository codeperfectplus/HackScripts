#!/bin/bash

# Script to install Visual Studio Code
# status: not tested
# published by: Deepak Raj
# published on: 2024-08-28

set -euo pipefail

# shellcheck source=../lib/common.sh
. "$(dirname "${BASH_SOURCE[0]}")/../lib/common.sh"

require_supported_distro

KEY_URL="https://packages.microsoft.com/keys/microsoft.asc"

if is_apt; then
    KEYRING="/usr/share/keyrings/microsoft.gpg"
    SOURCE_FILE="/etc/apt/sources.list.d/vscode.sources"

    disable_apt_sources "packages.microsoft.com/repos/code" "$SOURCE_FILE"
    disable_apt_sources "packages.microsoft.com/repos/vscode" "$SOURCE_FILE"
    pkg_refresh
    pkg_install ca-certificates curl gpg

    log "Adding the VS Code repository..."
    curl -fsSL "$KEY_URL" | as_root gpg --dearmor --yes -o "$KEYRING"
    as_root chmod 644 "$KEYRING"
    as_root tee "$SOURCE_FILE" >/dev/null <<EOF
Types: deb
URIs: https://packages.microsoft.com/repos/code
Suites: stable
Components: main
Architectures: amd64,arm64,armhf
Signed-By: $KEYRING
EOF
    pkg_refresh
else
    log "Adding the VS Code repository..."
    as_root tee /etc/yum.repos.d/vscode.repo >/dev/null <<EOF
[code]
name=Visual Studio Code
baseurl=https://packages.microsoft.com/yumrepos/vscode
enabled=1
gpgcheck=1
gpgkey=$KEY_URL
EOF
fi

log "Installing VS Code..."
pkg_install code
log "Visual Studio Code is installed. Start it by running 'code' from the terminal."
