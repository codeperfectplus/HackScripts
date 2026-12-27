#!/bin/bash

# Script to put a domain with HTTPS in front of a local app using Nginx
# status: tested on Debian 13
# published by: Deepak Raj
# published on: 2026-12-27
#
# Usage: sudo bash setup_nginx_proxy.sh <domain> <local_port>
# Example: sudo bash setup_nginx_proxy.sh app.example.com 3000

set -euo pipefail

# shellcheck source=../lib/common.sh
. "$(dirname "${BASH_SOURCE[0]}")/../lib/common.sh"

require_root
require_supported_distro

DOMAIN="${1:-}"
APP_PORT="${2:-}"
if [[ "$#" -ne 2 || ! "$DOMAIN" =~ ^[A-Za-z0-9.-]+$ || ! "$APP_PORT" =~ ^[0-9]+$ ]]; then
    die "Usage: $0 <domain> <local_port>"
fi
CONFIG="/etc/nginx/conf.d/$DOMAIN.conf"
[ ! -e "$CONFIG" ] || die "$CONFIG already exists. Edit it, or remove it to start over."

log "Installing Nginx..."
pkg_refresh
pkg_install nginx

cat > "$CONFIG" <<EOF
server {
    listen 80;
    listen [::]:80;
    server_name $DOMAIN;

    location / {
        proxy_pass http://127.0.0.1:$APP_PORT;
        proxy_http_version 1.1;
        proxy_set_header Host \$host;
        proxy_set_header X-Real-IP \$remote_addr;
        proxy_set_header X-Forwarded-For \$proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto \$scheme;

        # WebSockets
        proxy_set_header Upgrade \$http_upgrade;
        proxy_set_header Connection "upgrade";
        proxy_read_timeout 1h;
    }
}
EOF

if ! nginx -t; then
    rm -f "$CONFIG"
    die "Nginx rejected the configuration, so it was removed again."
fi

# SELinux blocks Nginx from connecting to other local services by default
if command -v getenforce >/dev/null && [ "$(getenforce)" != "Disabled" ]; then
    setsebool -P httpd_can_network_connect 1
fi

systemctl enable nginx
systemctl restart nginx
if firewall_active; then
    allow_port 80
    allow_port 443
fi
log "http://$DOMAIN now forwards to port $APP_PORT."

if confirm "Set up HTTPS with Let's Encrypt? $DOMAIN must already point to this server."; then
    enable_epel
    pkg_install certbot python3-certbot-nginx
    certbot --nginx --redirect -d "$DOMAIN" # asks for your email and the terms of service
    log "https://$DOMAIN is ready; certbot renews the certificate by itself."
fi
