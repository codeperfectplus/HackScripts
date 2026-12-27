#!/bin/bash

# Script to install Docker and Docker Compose on any supported Linux distro
# status: tested
# published by: Deepak Raj
# published on: 2024-08-28

set -euo pipefail

# shellcheck source=../lib/common.sh
. "$(dirname "${BASH_SOURCE[0]}")/../lib/common.sh"

require_root
require_supported_distro

case "$OS_ID" in
    ubuntu | debian | fedora | rhel | centos) REPO="$OS_ID" ;;
    *) REPO="${APT_FAMILY:-centos}" ;; # Mint, Pop!_OS, Rocky, AlmaLinux, ...
esac
REPO_URL="https://download.docker.com/linux/$REPO"

# Distribution packages that clash with Docker's own. Images, containers and
# volumes in /var/lib/docker are kept.
remove_conflicting_packages() {
    local pkg installed=()
    for pkg in docker.io docker-doc docker-compose docker-compose-v2 docker-buildx podman-docker containerd runc; do
        if [[ "$(dpkg-query -W -f='${db:Status-Status}' "$pkg" 2>/dev/null || true)" == "installed" ]]; then
            installed+=("$pkg")
        fi
    done
    if [ "${#installed[@]}" -gt 0 ]; then
        log "Removing conflicting packages: ${installed[*]}"
        apt-get remove -y "${installed[@]}"
    fi
}

add_apt_repository() {
    local key="/etc/apt/keyrings/docker.asc" source="/etc/apt/sources.list.d/docker.sources"
    disable_apt_sources "download.docker.com/linux" "$source"
    pkg_refresh
    pkg_install ca-certificates curl
    url_exists "$REPO_URL/dists/$CODENAME/Release" || die "Docker has no packages for $OS_NAME."
    remove_conflicting_packages

    install -m 0755 -d /etc/apt/keyrings
    curl -fsSL "$REPO_URL/gpg" -o "$key"
    chmod a+r "$key"
    cat > "$source" <<EOF
Types: deb
URIs: $REPO_URL
Suites: $CODENAME
Components: stable
Architectures: $(dpkg --print-architecture)
Signed-By: $key
EOF
    pkg_refresh
}

log "Adding Docker's official repository for $OS_NAME..."
if is_apt; then
    add_apt_repository
else
    curl -fsSL "$REPO_URL/docker-ce.repo" -o /etc/yum.repos.d/docker-ce.repo
fi

log "Installing Docker Engine, Buildx and Compose..."
pkg_install docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin
systemctl enable --now docker

user=$(target_user)
if [ "$user" != "root" ]; then
    log "Adding $user to the docker group (this gives root-level access)..."
    usermod -aG docker "$user"
    echo "Log out and back in to use Docker without sudo."
fi

docker --version
docker compose version
if [ -x /usr/local/bin/docker-compose ]; then
    warn "The old standalone /usr/local/bin/docker-compose gets no updates. Use 'docker compose' (with a space) and remove it when ready."
fi
log "Docker is ready. Test it with: sudo docker run --rm hello-world"
