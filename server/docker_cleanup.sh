#!/bin/bash

# Script to free disk space used by Docker
# status: not tested
# published by: Deepak Raj
# published on: 2026-12-27
#
# Removes stopped containers, unused networks, dangling images and build cache.
# Volumes are never touched, because they hold your data.
# Usage: bash docker_cleanup.sh [--all]
#   --all  Also remove every image that no container uses

set -euo pipefail

# shellcheck source=../lib/common.sh
. "$(dirname "${BASH_SOURCE[0]}")/../lib/common.sh"

prune_args=(--force)
what="stopped containers, unused networks, dangling images and the build cache"
case "${1:-}" in
    "") ;;
    --all)
        prune_args+=(--all)
        what="stopped containers, unused networks, ALL unused images and the build cache"
        ;;
    *) die "Usage: $0 [--all]" ;;
esac

docker info >/dev/null 2>&1 || die "Cannot reach Docker. Is it running, and may you use it without sudo?"

docker system df
echo
echo "Stopped containers that would be removed:"
docker ps --all --filter status=exited --filter status=created --filter status=dead --format '  {{.Names}} ({{.Status}})'
echo
confirm "Remove $what?" || die "Nothing was removed."

docker system prune "${prune_args[@]}"
echo
docker system df
