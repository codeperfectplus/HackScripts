#!/bin/bash

# Script to set up Miniconda on a Linux system
# status: not tested
# published by: Deepak Raj
# published on: 2024-08-28

set -euo pipefail

# shellcheck source=../lib/common.sh
. "$(dirname "${BASH_SOURCE[0]}")/../lib/common.sh"

# Under sudo, install for the user who called it rather than for root
TARGET_USER=$(target_user)
USER_HOME=$(user_home "$TARGET_USER")
USER_SHELL=$(basename "$(getent passwd "$TARGET_USER" | cut -d: -f7)")
INSTALL_PATH="$USER_HOME/miniconda3"

as_user() { run_as "$TARGET_USER" "$@"; }

case "$(uname -m)" in
    x86_64) INSTALLER="Miniconda3-latest-Linux-x86_64.sh" ;;
    aarch64 | arm64) INSTALLER="Miniconda3-latest-Linux-aarch64.sh" ;;
    *) die "Unsupported architecture: $(uname -m)" ;;
esac

install_args=(-b -p "$INSTALL_PATH")
if [ -d "$INSTALL_PATH" ]; then
    echo "Miniconda is already installed at $INSTALL_PATH."
    if ! confirm "Do you want to update Miniconda?"; then
        echo "Exiting..."
        exit 0
    fi
    install_args+=(-u)
fi

# A private directory, so nobody else can plant or swap the installer
TMP_DIR=$(as_user mktemp -d)
trap 'rm -rf "$TMP_DIR"' EXIT

echo "Downloading $INSTALLER..."
URL="https://repo.anaconda.com/miniconda/$INSTALLER"
if command -v curl >/dev/null; then
    as_user curl -fL --retry 3 -o "$TMP_DIR/$INSTALLER" "$URL"
else
    as_user wget -O "$TMP_DIR/$INSTALLER" "$URL"
fi

echo "Running the Miniconda installer..."
as_user bash "$TMP_DIR/$INSTALLER" "${install_args[@]}"

echo "Initializing Miniconda..."
as_user "$INSTALL_PATH/bin/conda" init bash
case "$USER_SHELL" in
    fish | zsh) as_user "$INSTALL_PATH/bin/conda" init "$USER_SHELL" ;;
esac

as_user "$INSTALL_PATH/bin/conda" --version
echo "Miniconda is installed at $INSTALL_PATH"
echo "Open a new terminal to start using conda."
echo "If conda asks about the Terms of Service of its default channels, review them"
echo "and accept them with: conda tos accept"
