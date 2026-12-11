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
# nvidia-uvm (CUDA) device major, needed by the fooocus container's cgroup rule.
# The module is loaded on demand, so load it now and on every boot.
if command -v nvidia-smi >/dev/null 2>&1; then
  modprobe nvidia-uvm 2>/dev/null || true
  echo nvidia-uvm > /etc/modules-load.d/agentenv-nvidia-uvm.conf
  UVM_MAJOR=$(awk '$2 == "nvidia-uvm" {print $1}' /proc/devices)
  if [ -n "$UVM_MAJOR" ]; then
    if grep -q '^NVIDIA_UVM_MAJOR=' .env; then
      sed -i "s|^NVIDIA_UVM_MAJOR=.*|NVIDIA_UVM_MAJOR=$UVM_MAJOR|" .env
    else
      echo "NVIDIA_UVM_MAJOR=$UVM_MAJOR" >> .env
    fi
  else
    echo "WARNING: nvidia-uvm is not loaded; Fooocus will not see the GPU"
  fi
fi
set -a; . ./.env; set +a
DATA="${AGENTENV_DATA:-/serve/data/agentenv}"

for d in workspace workspace/.artifacts/playwright workspace/.artifacts/fooocus \
         claude ssh aws docker tailscale browser fooocus; do
  mkdir -p "$DATA/$d"
done
# uid 1000 is also the "user" account inside the Fooocus image
chown -R 1000:1000 "$DATA/workspace" "$DATA/claude" "$DATA/ssh" "$DATA/aws" "$DATA/browser" \
  "$DATA/fooocus"
chmod 700 "$DATA/ssh" "$DATA/aws"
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
