#!/bin/bash

# Script to generate PEM keys for an OpenSSH server and authorize them
# status: tested
# published by: Deepak Raj
# published on: 2025-08-27
#
# Keys are saved in ./keys and added to ~/.ssh/authorized_keys, so you can log
# in to this machine with a key instead of a password.
# Usage: bash generate_pem.sh [number_of_keys]

set -euo pipefail

OUTPUT_DIR="keys"
COUNT="${1:-1}"
BITS=4096
AUTH_KEYS="$HOME/.ssh/authorized_keys"

if ! [[ "$COUNT" =~ ^[1-9][0-9]*$ ]]; then
    echo "Usage: $0 [number_of_keys]" >&2
    exit 1
fi

mkdir -p "$OUTPUT_DIR" "$HOME/.ssh"
chmod 700 "$OUTPUT_DIR" "$HOME/.ssh"
touch "$AUTH_KEYS"
chmod 600 "$AUTH_KEYS"

# Make sure the last line ends in a newline, or the next key would be glued to it
if [[ -s "$AUTH_KEYS" && -n "$(tail -c 1 "$AUTH_KEYS")" ]]; then
    echo >> "$AUTH_KEYS"
fi

for ((i = 1; i <= COUNT; i++)); do
    KEY_FILE="$OUTPUT_DIR/key-$i.pem"
    PUB_FILE="$KEY_FILE.pub"

    if [[ -f "$KEY_FILE" ]]; then
        echo "[*] $KEY_FILE already exists, keeping it"
        [[ -f "$PUB_FILE" ]] || ssh-keygen -y -f "$KEY_FILE" > "$PUB_FILE"
    else
        echo "[*] Generating $KEY_FILE ..."
        # RSA because ed25519 keys cannot be written in the classic PEM format
        ssh-keygen -q -t rsa -b "$BITS" -m PEM -f "$KEY_FILE" -N ""
    fi

    if grep -qxFf "$PUB_FILE" "$AUTH_KEYS"; then
        echo "    → Public key already exists in $AUTH_KEYS"
    else
        cat "$PUB_FILE" >> "$AUTH_KEYS"
        echo "    → Public key appended to $AUTH_KEYS"
    fi

    echo "    - Private key: $KEY_FILE"
    echo "    - Public key : $PUB_FILE"
    echo
done

echo "[✔] $COUNT PEM key(s) ready in $OUTPUT_DIR/ and added to $AUTH_KEYS"
echo "    Move the private keys to the machines you log in from, and never commit them."
