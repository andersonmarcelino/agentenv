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
# The Sysbox installer refuses to run when it needs to restart Docker and any
# container exists (even stopped ones). To avoid that restart, this script first
# writes "bip" and "default-address-pools" to /etc/docker/daemon.json with the
# values Docker already uses, so nothing changes for existing networks.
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

echo "== Installing jq"
apt-get update
apt-get install -y jq

echo "== Pinning bip/default-address-pools in /etc/docker/daemon.json (avoids a Docker restart)"
DJ=/etc/docker/daemon.json
[ -f "$DJ" ] || echo '{}' > "$DJ"
cp -a "$DJ" "$DJ.bak.$(date +%s)"
if ! jq -e 'has("bip") and has("default-address-pools")' "$DJ" >/dev/null; then
  BIP=$(ip -4 -o addr show docker0 2>/dev/null | awk '{print $4}')
  BIP="${BIP:-172.17.0.1/16}"
  jq --arg bip "$BIP" '
    (if has("bip") then . else . + {bip: $bip} end)
    | (if has("default-address-pools") then . else . + {"default-address-pools": [
        {base: "172.16.0.0/12", size: 16}, {base: "192.168.0.0/16", size: 20}]} end)
  ' "$DJ" > "$DJ.new" && mv "$DJ.new" "$DJ"
  echo "bip=$BIP (same as the current docker0)"
fi

echo "== Stopping the main compose: $MAIN_COMPOSE"
restore() { if [ -f "$MAIN_COMPOSE" ]; then docker compose -f "$MAIN_COMPOSE" up -d; fi; }
if [ -f "$MAIN_COMPOSE" ]; then
  docker compose -f "$MAIN_COMPOSE" down
  # bring the services back even if something below fails
  trap 'echo "== Restoring the main compose"; restore; rm -rf "$tmp"' EXIT
fi

echo "== Installing Sysbox"
chmod 755 "$tmp"; chmod 644 "$tmp/$DEB"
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

echo "Done (the main compose is brought back up on exit)."
