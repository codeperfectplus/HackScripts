#!/bin/bash

# Script to create a swap file and enable it on every boot
# status: not tested
# published by: Deepak Raj
# published on: 2026-12-27
#
# Usage: sudo bash setup_swap.sh [size_in_GB]   (default: 2)

set -euo pipefail

# shellcheck source=../lib/common.sh
. "$(dirname "${BASH_SOURCE[0]}")/../lib/common.sh"

require_root
SWAP_FILE="/swapfile"
SIZE_GB="${1:-2}"

[[ "$SIZE_GB" =~ ^[1-9][0-9]*$ ]] || die "Usage: $0 [size_in_GB]"
[ ! -e "$SWAP_FILE" ] || die "$SWAP_FILE already exists. Current swap: $(swapon --show=NAME,SIZE --noheadings | xargs)"

free_gb=$(($(df --output=avail -k / | tail -n 1) / 1024 / 1024))
((free_gb > SIZE_GB + 1)) || die "Only $free_gb GB free on /; not enough for $SIZE_GB GB of swap."

log "Creating a $SIZE_GB GB swap file..."
trap 'rm -f "$SWAP_FILE"' ERR # do not leave a useless file behind
if [ "$(stat -f -c %T /)" = "btrfs" ]; then
    btrfs filesystem mkswapfile --size "${SIZE_GB}g" "$SWAP_FILE"
else
    (umask 077 && dd if=/dev/zero of="$SWAP_FILE" bs=1M count=$((SIZE_GB * 1024)) status=progress)
    mkswap "$SWAP_FILE"
fi
swapon "$SWAP_FILE"
trap - ERR

if ! grep -q "^$SWAP_FILE " /etc/fstab; then
    echo "$SWAP_FILE none swap sw 0 0" >> /etc/fstab
fi
log "Swap is active and will be enabled on every boot:"
swapon --show
