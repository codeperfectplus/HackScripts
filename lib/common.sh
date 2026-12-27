# shellcheck shell=bash
# Shared helpers, loaded by the other scripts. Not meant to be run on its own.
#
# Sets PKG to "apt" (Debian, Ubuntu, Mint, ...), "dnf" (Fedora, RHEL, CentOS
# Stream, Rocky, AlmaLinux, ...) or "" on any other distribution. Scripts that
# install packages call require_supported_distro first.

log() { echo -e "\033[1;34m==>\033[0m $*"; }
warn() { echo -e "\033[1;33mWarning:\033[0m $*" >&2; }
die() {
    echo -e "\033[1;31mError:\033[0m $*" >&2
    exit 1
}

# ---------- Users and privileges ----------
require_root() { [ "$EUID" -eq 0 ] || die "Please run as root or use sudo."; }

as_root() {
    if [ "$EUID" -eq 0 ]; then "$@"; else sudo "$@"; fi
}

# The person running the script, even when it was started with sudo
target_user() { echo "${SUDO_USER:-$(id -un)}"; }
user_home() { getent passwd "$1" | cut -d: -f6; }

# run_as <user> <command...>
run_as() {
    local user="$1"
    shift
    if [ "$(id -un)" = "$user" ]; then
        "$@"
    elif [ "$EUID" -eq 0 ]; then
        runuser -u "$user" -- env HOME="$(user_home "$user")" "$@"
    else
        sudo -H -u "$user" "$@"
    fi
}

# confirm <question>: true only when the answer is yes
confirm() {
    local answer=""
    read -rp "$1 (y/n): " answer || true
    [[ "$answer" =~ ^[Yy]([Ee][Ss])?$ ]]
}

# ---------- Distribution ----------
os_field() { (
    # shellcheck source=/dev/null
    . /etc/os-release
    echo "${!1:-}"
); }

OS_ID=$(os_field ID)
OS_NAME=$(os_field PRETTY_NAME)
OS_MAJOR=$(os_field VERSION_ID)
OS_MAJOR="${OS_MAJOR%%.*}"
CODENAME=$(os_field UBUNTU_CODENAME)
CODENAME="${CODENAME:-$(os_field DEBIAN_CODENAME)}"
CODENAME="${CODENAME:-$(os_field VERSION_CODENAME)}"

# shellcheck disable=SC2034 # APT_FAMILY is used by the scripts that load this file
case " $OS_ID $(os_field ID_LIKE) " in
    *" ubuntu "*) PKG="apt" APT_FAMILY="ubuntu" ;;
    *" debian "*) PKG="apt" APT_FAMILY="debian" ;;
    *" fedora "* | *" rhel "* | *" centos "*) PKG="dnf" APT_FAMILY="" ;;
    *) PKG="" APT_FAMILY="" ;;
esac

require_supported_distro() {
    [ -n "$PKG" ] || die "Unsupported distribution: ${OS_NAME:-unknown}"
    if [ "$PKG" = "dnf" ] && ! command -v dnf >/dev/null; then
        die "$OS_NAME has no dnf. Version 7 and older are end-of-life."
    fi
}
is_apt() { [ "$PKG" = "apt" ]; }
is_fedora() { [ "$OS_ID" = "fedora" ]; }

# ---------- Packages ----------
pkg_refresh() { if is_apt; then as_root apt-get update; fi; } # dnf does it itself

pkg_install() {
    require_supported_distro
    if is_apt; then
        as_root apt-get install -y "$@"
    else
        as_root dnf install -y "$@"
    fi
}

pkg_upgrade() {
    if is_apt; then
        as_root apt-get update
        as_root apt-get upgrade -y
    else
        as_root dnf upgrade -y
    fi
}

# EPEL carries packages that RHEL and its rebuilds leave out; Fedora has them all
enable_epel() {
    if is_apt || is_fedora || rpm -q epel-release >/dev/null 2>&1; then
        return 0
    fi
    pkg_install "https://dl.fedoraproject.org/pub/epel/epel-release-latest-$OS_MAJOR.noarch.rpm"
}

# disable_apt_sources <text> [file to keep]
# Sets aside source files that mention <text>. Do this before the first
# "apt-get update": an entry with a missing key, or two entries with different
# keys for one repository, makes every update fail.
disable_apt_sources() {
    local file
    while IFS= read -r file; do
        [[ "$file" == "${2:-}" ]] && continue
        log "Disabling old source file $file (kept as $file.disabled)"
        as_root mv "$file" "$file.disabled"
    done < <(grep -lsF "$1" /etc/apt/sources.list.d/*.list /etc/apt/sources.list.d/*.sources || true)
}

url_exists() { curl -fsSLI -o /dev/null "$1" 2>/dev/null; }

# ---------- Backups ----------
# keep_newest <count> <files...>: deletes the oldest of the given files. The names
# must contain a sortable date, because they are ordered by name.
keep_newest() {
    local count="$1" file
    shift
    printf '%s\n' "$@" | sort -r | tail -n "+$((count + 1))" | while IFS= read -r file; do
        echo "Deleting old backup $file"
        rm -f -- "$file"
    done
}

# ---------- Services and firewall ----------
service_name() {
    case "$PKG:$1" in
        dnf:ssh) echo "sshd" ;;
        dnf:chrony) echo "chronyd" ;;
        *) echo "$1" ;;
    esac
}

# sshd_ports: the ports sshd is configured for, 22 if that cannot be read
sshd_ports() {
    local ports
    as_root mkdir -p /run/sshd # "sshd -T" needs it on Debian before the first start
    ports=$(as_root "$(PATH="$PATH:/usr/sbin" type -P sshd || echo sshd)" -T 2>/dev/null | awk '$1 == "port" { print $2 }' || true)
    echo "${ports:-22}"
}

# allow_port <port>: opens a TCP port in ufw or firewalld, running or not
allow_port() {
    if is_apt; then
        as_root ufw allow "$1/tcp"
    elif as_root firewall-cmd --state >/dev/null 2>&1; then
        as_root firewall-cmd --permanent --add-port="$1/tcp"
        as_root firewall-cmd --reload
    else
        as_root firewall-offline-cmd --add-port="$1/tcp"
    fi
}

firewall_active() {
    if is_apt; then
        command -v ufw >/dev/null && as_root ufw status | grep "^Status: active" >/dev/null
    else
        as_root firewall-cmd --state >/dev/null 2>&1
    fi
}
