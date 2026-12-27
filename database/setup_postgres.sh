#!/bin/bash

# Script to setup PostgreSQL and optionally pgAdmin
# status: tested on Debian 13
# published by: Deepak Raj
# published on: 2024-08-28

set -euo pipefail

# shellcheck source=../lib/common.sh
. "$(dirname "${BASH_SOURCE[0]}")/../lib/common.sh"

require_supported_distro

install_pgadmin=false
if confirm "Install pgAdmin 4 as well?"; then
    install_pgadmin=true
fi

install_postgres_apt() {
    local url="https://apt.postgresql.org/pub/repos/apt" key="/usr/share/keyrings/pgdg.asc"
    local source="/etc/apt/sources.list.d/pgdg.sources"

    disable_apt_sources "apt.postgresql.org/pub/repos/apt" "$source"
    if "$install_pgadmin"; then
        disable_apt_sources "ftp.postgresql.org/pub/pgadmin" /etc/apt/sources.list.d/pgadmin4.sources
    fi
    pkg_refresh
    pkg_install ca-certificates curl
    url_exists "$url/dists/$CODENAME-pgdg/Release" || die "PostgreSQL has no packages for '$CODENAME'."

    as_root curl -fsSL https://www.postgresql.org/media/keys/ACCC4CF8.asc -o "$key"
    as_root chmod a+r "$key"
    as_root tee "$source" >/dev/null <<EOF
Types: deb
URIs: $url
Suites: $CODENAME-pgdg
Components: main
Architectures: $(dpkg --print-architecture)
Signed-By: $key
EOF
    pkg_refresh
    pkg_install postgresql postgresql-contrib
    as_root systemctl enable --now postgresql
}

install_postgres_dnf() {
    local latest

    if is_fedora; then # Fedora itself ships a current version
        pkg_install postgresql-server postgresql-contrib
        as_root test -f /var/lib/pgsql/data/PG_VERSION || as_root postgresql-setup --initdb
        as_root systemctl enable --now postgresql
        return
    fi

    pkg_install "https://download.postgresql.org/pub/repos/yum/reporpms/EL-$OS_MAJOR-$(uname -m)/pgdg-redhat-repo-latest.noarch.rpm"
    if [ "$OS_MAJOR" -lt 10 ]; then
        as_root dnf -qy module disable postgresql # hides the PostgreSQL project's packages
    fi
    latest=$(dnf -q repoquery --qf '%{name}\n' 'postgresql[0-9][0-9]-server' | grep -oE '[0-9]{2}' | sort -n | tail -n 1)
    [ -n "$latest" ] || die "No PostgreSQL packages were found."
    pkg_install "postgresql$latest-server" "postgresql$latest-contrib"
    as_root test -f "/var/lib/pgsql/$latest/data/PG_VERSION" ||
        as_root "/usr/pgsql-$latest/bin/postgresql-$latest-setup" initdb
    as_root systemctl enable --now "postgresql-$latest"
}

install_pgadmin_apt() {
    local url="https://ftp.postgresql.org/pub/pgadmin/pgadmin4/apt/$CODENAME" key="/usr/share/keyrings/pgadmin.asc"

    if ! url_exists "$url/dists/pgadmin4/Release"; then
        warn "pgAdmin has no packages for '$CODENAME'; skipping it."
        return
    fi
    as_root curl -fsSL https://www.pgadmin.org/static/packages_pgadmin_org.pub -o "$key"
    as_root chmod a+r "$key"
    as_root tee /etc/apt/sources.list.d/pgadmin4.sources >/dev/null <<EOF
Types: deb
URIs: $url
Suites: pgadmin4
Components: main
Signed-By: $key
EOF
    pkg_refresh
    pkg_install pgadmin4
}

install_pgadmin_dnf() {
    local family="redhat"
    if is_fedora; then family="fedora"; fi
    enable_epel
    rpm -q "pgadmin4-$family-repo" >/dev/null 2>&1 ||
        pkg_install "https://ftp.postgresql.org/pub/pgadmin/pgadmin4/yum/pgadmin4-$family-repo-2-1.noarch.rpm"
    pkg_install pgadmin4
}

log "Installing PostgreSQL on $OS_NAME..."
"install_postgres_$PKG"

if "$install_pgadmin"; then
    log "Installing pgAdmin 4..."
    "install_pgadmin_$PKG"
    if [ -x /usr/pgadmin4/bin/setup-web.sh ] && confirm "Configure the pgAdmin web interface (Apache)?"; then
        as_root /usr/pgadmin4/bin/setup-web.sh
    fi
fi

# createuser/createdb quote names correctly and createuser asks for the password
# itself, so it never shows up in the process list or in a hand-built SQL string.
cd / # the postgres user may not be allowed to read the current directory
read -rp "Enter the new PostgreSQL username: " pg_username
[ -n "$pg_username" ] || die "The username cannot be empty."
run_as postgres createuser --pwprompt -- "$pg_username"

if confirm "Would you like to create a new database for this user?"; then
    read -rp "Enter the new database name: " db_name
    run_as postgres createdb --owner="$pg_username" -- "$db_name"
    echo "Database $db_name created and owned by $pg_username."
fi

log "PostgreSQL installation and user setup completed."
