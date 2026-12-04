#!/usr/bin/env bash
# Installs the Sysbox CE runtime on the host (Debian 12).
#
# What happens:
#   1. brings the main compose down (the installer may restart Docker and the
#      docs recommend having no running containers)
#   2. downloads and installs the official Sysbox .deb
#   3. checks the service and the runtime registered in Docker
#   4. brings the main compose back up
#
# Your services' data lives in bind mounts (/serve/data/...), so
# `docker compose down` deletes nothing: containers are recreated on `up`.
#
# Usage:  sudo ./host/install-sysbox.sh [/path/docker-compose.yml]
set -euo pipefail

SYSBOX_VERSION="${SYSBOX_VERSION:-0.7.1}"
MAIN_COMPOSE="${1:-/serve/docker-compose.yml}"
DEB="sysbox-ce_${SYSBOX_VERSION}.linux_amd64.deb"
URL="https://github.com/nestybox/sysbox/releases/download/v${SYSBOX_VERSION}/${DEB}"

[ "$(id -u)" -eq 0 ] || { echo "run with sudo"; exit 1; }

if systemctl is-active --quiet sysbox 2>/dev/null; then
  echo "Sysbox is already active:"; sysbox-runc --version; exit 0
fi

echo "== Kernel: $(uname -r) (>= 5.12 recommended; Debian 12 is not on the official list but is expected to work)"

echo "== Downloading $URL"
tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
curl -fL "$URL" -o "$tmp/$DEB"
echo "sha256: $(sha256sum "$tmp/$DEB" | cut -d' ' -f1)"
if [ -n "${SYSBOX_SHA256:-}" ]; then
  echo "${SYSBOX_SHA256}  $tmp/$DEB" | sha256sum -c -
else
  echo "(compare the sha256 above with the one on the release page, or run with SYSBOX_SHA256=... to verify automatically)"
fi

echo "== Backing up /etc/docker/daemon.json"
[ -f /etc/docker/daemon.json ] && cp -a /etc/docker/daemon.json "/etc/docker/daemon.json.bak.$(date +%s)"

echo "== Stopping the main compose: $MAIN_COMPOSE"
if [ -f "$MAIN_COMPOSE" ]; then
  docker compose -f "$MAIN_COMPOSE" down
fi
left=$(docker ps -q | wc -l)
if [ "$left" -gt 0 ]; then
  echo "There are still $left containers running outside the compose:"; docker ps --format '  {{.Names}}'
  read -rp "Stop them all now? [y/N] " ans
  [ "${ans,,}" = "y" ] && docker stop $(docker ps -q)
fi

echo "== Installing"
apt-get update
apt-get install -y jq
apt-get install -y "$tmp/$DEB"

echo "== Checking"
systemctl --no-pager status sysbox -n5 || true
docker info --format '{{json .Runtimes}}' | jq -r 'keys[]' | grep -q sysbox-runc \
  && echo "OK: sysbox-runc runtime registered in Docker" \
  || { echo "ERROR: sysbox-runc does not show up in docker info"; exit 1; }

echo "== Quick test: Docker inside a Sysbox container"
docker run --rm --runtime=sysbox-runc nestybox/alpine-docker sh -c 'dockerd >/dev/null 2>&1 & sleep 5; docker run --rm hello-world' \
  && echo "OK: Docker-in-Docker without --privileged works" \
  || echo "WARNING: test failed; check 'journalctl -u sysbox'"

echo "== Bringing the main compose back up"
[ -f "$MAIN_COMPOSE" ] && docker compose -f "$MAIN_COMPOSE" up -d

echo "Done."
