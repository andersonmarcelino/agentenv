#!/usr/bin/env bash
# Prepares the host for agentenv (idempotent; safe to run again).
#   - creates .env from .env.example
#   - creates the data folders with the right owner (uid 1000)
#   - creates the agentenv-joplin network (devbox <-> joplin-mcp)
#
# Usage:  sudo ./host/setup.sh
set -euo pipefail
cd "$(dirname "$0")/.."

[ "$(id -u)" -eq 0 ] || { echo "run with sudo"; exit 1; }

if [ ! -f .env ]; then
  cp .env.example .env
  chmod 600 .env
  echo "created .env (edit it before starting)"
fi
# host's kvm group id, needed by the android emulator container
KVM_GID_HOST=$(getent group kvm | cut -d: -f3)
if [ -n "$KVM_GID_HOST" ]; then
  if grep -q '^KVM_GID=' .env; then
    sed -i "s|^KVM_GID=.*|KVM_GID=$KVM_GID_HOST|" .env
  else
    echo "KVM_GID=$KVM_GID_HOST" >> .env
  fi
fi
set -a; . ./.env; set +a
DATA="${AGENTENV_DATA:-/serve/data/agentenv}"

for d in workspace workspace/.artifacts/playwright claude ssh aws grok docker tailscale browser; do
  mkdir -p "$DATA/$d"
done
chown -R 1000:1000 "$DATA/workspace" "$DATA/claude" "$DATA/ssh" "$DATA/aws" "$DATA/grok" "$DATA/browser"
chmod 700 "$DATA/ssh" "$DATA/aws" "$DATA/grok"
mkdir -p secrets && chmod 700 secrets
echo "data in $DATA"

if ! docker volume inspect agentenv-android-data >/dev/null 2>&1; then
  docker volume create agentenv-android-data >/dev/null
  echo "agentenv-android-data volume created"
fi

if ! docker network inspect agentenv-joplin >/dev/null 2>&1; then
  docker network create agentenv-joplin >/dev/null
  echo "agentenv-joplin network created"
fi

if ! docker info --format '{{json .Runtimes}}' | grep -q sysbox-runc; then
  echo "WARNING: Sysbox is not installed. Run: sudo ./host/install-sysbox.sh"
fi
if [ ! -e /dev/kvm ]; then
  echo "WARNING: /dev/kvm does not exist; the Android emulator will not start"
fi

cat <<'EOF'

Next steps (see README.md):
  1. edit .env
  2. docker compose up -d --build
  3. docker exec -it -u agent agentenv-devbox tmux attach -t claude   (Claude login)
EOF
