#!/bin/bash

# Script to setup SSH keys for multiple GitHub accounts
# status: tested
# published by: Deepak Raj
# published on: 2024-08-29

set -euo pipefail

# shellcheck source=../lib/common.sh
. "$(dirname "${BASH_SOURCE[0]}")/../lib/common.sh"

SSH_DIR="$HOME/.ssh"
SSH_CONFIG="$SSH_DIR/config"

if ! command -v ssh-keygen >/dev/null; then
    echo "ssh-keygen is not installed. Installing..."
    pkg_refresh
    if is_apt; then pkg_install openssh-client; else pkg_install openssh-clients; fi
fi

mkdir -p "$SSH_DIR"
chmod 700 "$SSH_DIR"
touch "$SSH_CONFIG"
chmod 600 "$SSH_CONFIG"

# ssh-add exits with 2 when no agent can be reached
agent_available() {
    local status=0
    ssh-add -l >/dev/null 2>&1 || status=$?
    [ "$status" -ne 2 ]
}

# Add a "github-<name>" host once, so running the script again adds no duplicates
add_host_entry() {
    local host="github-$1" key_file="$2"

    if grep -qxF "Host $host" "$SSH_CONFIG"; then
        echo "$SSH_CONFIG already has an entry for $host."
        return
    fi
    # IdentitiesOnly stops ssh from offering another account's key first
    cat >> "$SSH_CONFIG" <<EOF

Host $host
    HostName github.com
    User git
    IdentityFile "$key_file"
    IdentitiesOnly yes
    AddKeysToAgent yes
EOF
    echo "Added $host to $SSH_CONFIG."
}

while read -rp "Enter your GitHub email address (or press Enter to finish): " email && [ -n "$email" ]; do
    # Different accounts can share the part before the @, so let the user choose
    default_name=$(tr -c 'A-Za-z0-9._\n-' '_' <<< "${email%%@*}")
    read -rp "Name for this account [$default_name]: " key_name || true
    key_name="${key_name:-$default_name}"
    if ! [[ "$key_name" =~ ^[A-Za-z0-9._-]+$ ]]; then
        echo "Use only letters, digits, dots, dashes and underscores." >&2
        continue
    fi

    key_file="$SSH_DIR/id_ed25519_$key_name"
    if [ -f "$SSH_DIR/id_rsa_$key_name" ]; then
        key_file="$SSH_DIR/id_rsa_$key_name" # made by an earlier version of this script
    fi

    if [ -f "$key_file" ]; then
        echo "Using the existing key $key_file."
    else
        echo "Generating SSH key for $email..."
        ssh-keygen -q -t ed25519 -C "$email" -f "$key_file" -N ""
    fi

    if agent_available; then
        ssh-add "$key_file"
    fi
    add_host_entry "$key_name" "$key_file"

    echo
    echo "Add this public key at https://github.com/settings/keys :"
    cat "$key_file.pub"
    echo
    echo "Then test it:            ssh -T git@github-$key_name"
    echo "Clone with this account: git clone git@github-$key_name:OWNER/REPO.git"
    echo
done

echo "SSH key setup script completed."
