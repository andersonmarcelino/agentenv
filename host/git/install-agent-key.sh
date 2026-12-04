#!/usr/bin/env bash
# Installs agent-gate and authorizes the agent's SSH key on the git user,
# with a forced command (no shell, no forwarding).
#
# Usage:  sudo ./host/git/install-agent-key.sh            # reads the key from the container
#         sudo ./host/git/install-agent-key.sh "ssh-ed25519 AAAA... agentenv"
set -euo pipefail
cd "$(dirname "$0")"

GIT_USER="${GIT_USER:-git}"
GIT_HOME=$(getent passwd "$GIT_USER" | cut -d: -f6)
[ -n "$GIT_HOME" ] || { echo "user $GIT_USER does not exist"; exit 1; }
[ "$(id -u)" -eq 0 ] || { echo "run with sudo"; exit 1; }

KEY="${1:-}"
if [ -z "$KEY" ]; then
  KEY=$(docker exec agentenv-devbox cat /home/agent/.ssh/id_ed25519.pub)
fi
case "$KEY" in ssh-ed25519\ *|ssh-rsa\ *|ecdsa-*) ;; *) echo "invalid key: $KEY"; exit 1 ;; esac

install -d -o "$GIT_USER" -g "$(id -gn "$GIT_USER")" -m 755 "$GIT_HOME/bin"
install -o "$GIT_USER" -g "$(id -gn "$GIT_USER")" -m 755 agent-gate "$GIT_HOME/bin/agent-gate"

AK="$GIT_HOME/.ssh/authorized_keys"
install -d -o "$GIT_USER" -g "$(id -gn "$GIT_USER")" -m 700 "$GIT_HOME/.ssh"
touch "$AK"; chown "$GIT_USER:" "$AK"; chmod 600 "$AK"

# drop old agentenv entries and add the current one
KEY_BODY=$(echo "$KEY" | awk '{print $1" "$2}')
tmp=$(mktemp)
grep -v 'agentenv-key$' "$AK" > "$tmp" || true
echo "command=\"$GIT_HOME/bin/agent-gate\",restrict $KEY_BODY agentenv-key" >> "$tmp"
cat "$tmp" > "$AK"; rm -f "$tmp"

echo "OK: agent key authorized in $AK (restricted to agent-gate)"
echo "Test: docker exec -u agent agentenv-devbox ssh ${GIT_HOST:-homelab.andersonmarcelino.com.br} list-repos"
