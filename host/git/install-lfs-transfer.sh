#!/usr/bin/env bash
# Installs git-lfs-transfer on the git server, so Git LFS objects can be pushed
# and fetched over SSH (pure SSH protocol, git-lfs client 3.0+). agent-gate
# hands "git-lfs-transfer <repo> upload|download" to it.
#
# Builds the binary in a throwaway golang container, so the host needs no Go.
#
# Usage:  sudo ./host/git/install-lfs-transfer.sh
set -euo pipefail

# charmbracelet/git-lfs-transfer: last tag is v0.1.0 (2022); master is maintained
# (it is what Soft Serve uses), so pin a master commit.
VERSION="${LFS_TRANSFER_VERSION:-v0.1.1-0.20260812203852-971c0284dc33}"
GO_IMAGE="${GO_IMAGE:-golang:1.25-bookworm}"
# the pinned commit needs Go >= 1.25
DEST="${DEST:-/usr/local/bin}"
BUILD_DNS="${BUILD_DNS:-1.1.1.1}"

[ "$(id -u)" -eq 0 ] || { echo "run with sudo"; exit 1; }
command -v docker >/dev/null || { echo "docker not found"; exit 1; }

out=$(mktemp -d)
trap 'rm -rf "$out"' EXIT

# Public DNS for the build: the host resolver is Tailscale (100.100.100.100),
# which is unreachable from the default bridge and flaky even with host networking.
docker run --rm --dns "$BUILD_DNS" -e CGO_ENABLED=0 -e GOBIN=/out -v "$out:/out" "$GO_IMAGE" \
  go install "github.com/charmbracelet/git-lfs-transfer@${VERSION}"

install -m 755 "$out/git-lfs-transfer" "$DEST/git-lfs-transfer"
echo "OK: $DEST/git-lfs-transfer ($VERSION)"
echo "Test: docker exec -u agent agentenv-devbox ssh ${GIT_HOST:-homelab.andersonmarcelino.com.br} git-lfs-transfer git/<repo>.git download </dev/null"
