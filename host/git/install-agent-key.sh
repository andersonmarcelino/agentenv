#!/usr/bin/env bash
# Instala o agent-gate e autoriza a chave SSH do agente no usuário git,
# com comando forçado (sem shell, sem forwarding).
#
# Uso:  sudo ./host/git/install-agent-key.sh            # lê a chave do container
#       sudo ./host/git/install-agent-key.sh "ssh-ed25519 AAAA... agentenv"
set -euo pipefail
cd "$(dirname "$0")"

GIT_USER="${GIT_USER:-git}"
GIT_HOME=$(getent passwd "$GIT_USER" | cut -d: -f6)
[ -n "$GIT_HOME" ] || { echo "usuário $GIT_USER não existe"; exit 1; }
[ "$(id -u)" -eq 0 ] || { echo "rode com sudo"; exit 1; }

KEY="${1:-}"
if [ -z "$KEY" ]; then
  KEY=$(docker exec agentenv-devbox cat /home/agent/.ssh/id_ed25519.pub)
fi
case "$KEY" in ssh-ed25519\ *|ssh-rsa\ *|ecdsa-*) ;; *) echo "chave inválida: $KEY"; exit 1 ;; esac

install -d -o "$GIT_USER" -g "$(id -gn "$GIT_USER")" -m 755 "$GIT_HOME/bin"
install -o "$GIT_USER" -g "$(id -gn "$GIT_USER")" -m 755 agent-gate "$GIT_HOME/bin/agent-gate"

AK="$GIT_HOME/.ssh/authorized_keys"
install -d -o "$GIT_USER" -g "$(id -gn "$GIT_USER")" -m 700 "$GIT_HOME/.ssh"
touch "$AK"; chown "$GIT_USER:" "$AK"; chmod 600 "$AK"

# remove entradas antigas do agentenv e adiciona a atual
KEY_BODY=$(echo "$KEY" | awk '{print $1" "$2}')
tmp=$(mktemp)
grep -v 'agentenv-key$' "$AK" > "$tmp" || true
echo "command=\"$GIT_HOME/bin/agent-gate\",restrict $KEY_BODY agentenv-key" >> "$tmp"
cat "$tmp" > "$AK"; rm -f "$tmp"

echo "OK: chave do agente autorizada em $AK (restrita ao agent-gate)"
echo "Teste: docker exec -u agent agentenv-devbox ssh ${GIT_HOST:-homelab.andersonmarcelino.com.br} list-repos"
