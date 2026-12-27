#!/bin/bash

# Script to setup Redis server (Valkey, its compatible fork, on Fedora)
# status: tested on Debian 13
# published by: Deepak Raj
# published on: 2024-08-28

set -euo pipefail

# shellcheck source=../lib/common.sh
. "$(dirname "${BASH_SOURCE[0]}")/../lib/common.sh"

require_supported_distro

REPO_URL="https://packages.redis.io"
PACKAGE="redis"
SERVICE="redis"
CLI="redis-cli"

if is_apt; then
    SERVICE="redis-server"
    KEYRING="/usr/share/keyrings/redis-archive-keyring.gpg"

    # The key at packages.redis.io/gpg was compromised and replaced in December
    # 2026, so drop any repository entry that may still rely on it.
    disable_apt_sources "packages.redis.io"
    pkg_refresh
    pkg_install ca-certificates curl gpg

    if url_exists "$REPO_URL/deb/dists/$CODENAME/Release"; then
        log "Adding the official Redis repository..."
        curl -fsSL "$REPO_URL/keys/deb" | as_root gpg --dearmor --yes -o "$KEYRING"
        as_root chmod 644 "$KEYRING"
        echo "deb [signed-by=$KEYRING] $REPO_URL/deb $CODENAME main" |
            as_root tee /etc/apt/sources.list.d/redis.list >/dev/null
        pkg_refresh
    else
        warn "Redis has no packages for '$CODENAME'; using the distribution's package."
    fi
elif is_fedora; then # Fedora replaced Redis with Valkey
    PACKAGE="valkey"
    SERVICE="valkey"
    CLI="valkey-cli"
elif url_exists "$REPO_URL/rpm/rockylinux$OS_MAJOR/repodata/repomd.xml"; then
    log "Adding the official Redis repository..."
    if rpm -q gpg-pubkey-bf53aa0c >/dev/null 2>&1; then
        as_root rpm -e gpg-pubkey-bf53aa0c # the compromised key
    fi
    as_root tee /etc/yum.repos.d/redis.repo >/dev/null <<EOF
[Redis]
name=Redis
baseurl=$REPO_URL/rpm/rockylinux$OS_MAJOR
enabled=1
gpgcheck=1
gpgkey=$REPO_URL/keys/rpm
EOF
fi

log "Installing $PACKAGE..."
pkg_install "$PACKAGE"

log "Starting $SERVICE..."
as_root systemctl enable --now "$SERVICE"

for _ in {1..10}; do
    if [[ "$("$CLI" ping 2>/dev/null)" == "PONG" ]]; then
        "$CLI" --version
        log "$SERVICE is running and only accepts local connections by default."
        echo "Set 'requirepass' in its configuration before exposing it to a network."
        exit 0
    fi
    sleep 1
done
die "No answer from the server. Check: sudo systemctl status $SERVICE"
