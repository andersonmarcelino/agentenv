#!/usr/bin/env bash
# Entrypoint do devbox (roda como root dentro do container Sysbox).
# Sobe: dockerd interno, tailscale (opcional), encaminhamentos de VNC,
# configura o agente e mantém o Claude Code (Remote Control) rodando no tmux.
set -uo pipefail

log() { echo "[agentenv $(date +%H:%M:%S)] $*"; }

AGENT=agent
AGENT_HOME=/home/agent
export CLAUDE_CONFIG_DIR="${CLAUDE_CONFIG_DIR:-$AGENT_HOME/.claude}"

as_agent() { runuser -u "$AGENT" -- env HOME="$AGENT_HOME" CLAUDE_CONFIG_DIR="$CLAUDE_CONFIG_DIR" PATH="$AGENT_HOME/.local/bin:$PATH" "$@"; }

# ---------------------------------------------------------------------------
# 1. Pastas persistentes
# ---------------------------------------------------------------------------
mkdir -p "$CLAUDE_CONFIG_DIR" "$AGENT_HOME/.ssh" /workspace /var/lib/tailscale /run/tailscale
chown "$AGENT:$AGENT" /workspace
chown -R "$AGENT:$AGENT" "$CLAUDE_CONFIG_DIR" "$AGENT_HOME/.ssh"
chmod 700 "$AGENT_HOME/.ssh"

# ---------------------------------------------------------------------------
# 2. Docker interno
# ---------------------------------------------------------------------------
start_dockerd() {
  log "iniciando dockerd interno"
  rm -f /var/run/docker.pid
  dockerd >/var/log/dockerd.log 2>&1 &
  for _ in $(seq 1 60); do
    docker info >/dev/null 2>&1 && { log "dockerd pronto"; return 0; }
    sleep 1
  done
  log "ERRO: dockerd não respondeu em 60s (veja /var/log/dockerd.log)"
  return 1
}
start_dockerd

# ---------------------------------------------------------------------------
# 3. Tailscale (modo userspace). Conexões vindas da tailnet chegam no
#    localhost deste container, então qualquer porta publicada pelo docker
#    interno fica acessível em <TS_HOSTNAME>:<porta>.
# ---------------------------------------------------------------------------
start_tailscale() {
  if [ -z "${TS_AUTHKEY:-}" ] && [ ! -s /var/lib/tailscale/tailscaled.state ]; then
    log "tailscale: TS_AUTHKEY vazio e sem estado salvo, pulando"
    return 0
  fi
  log "iniciando tailscaled (userspace)"
  tailscaled --tun=userspace-networking \
    --statedir=/var/lib/tailscale \
    --socket=/run/tailscale/tailscaled.sock >/var/log/tailscaled.log 2>&1 &
  sleep 3
  if ! tailscale status >/dev/null 2>&1; then
    timeout 60 tailscale up --authkey="${TS_AUTHKEY}" --hostname="${TS_HOSTNAME:-agentenv}" \
      || log "tailscale up falhou (veja /var/log/tailscaled.log)"
  fi
  log "tailscale: $(tailscale ip -4 2>/dev/null | head -1)"
}
start_tailscale

# ---------------------------------------------------------------------------
# 4. Encaminhamentos de VNC: você abre agentenv:13001 (browser) e
#    agentenv:16080 (android) pela tailnet.
# ---------------------------------------------------------------------------
forward() { # porta_local destino:porta
  socat "TCP-LISTEN:$1,fork,reuseaddr" "TCP:$2" >/dev/null 2>&1 &
}
[ -n "${BROWSER_IP:-}" ] && forward "${BROWSER_VNC_LOCAL_PORT:-13001}" "${BROWSER_IP}:3001"
[ -n "${ANDROID_IP:-}" ] && forward "${ANDROID_VNC_LOCAL_PORT:-16080}" "${ANDROID_IP}:6080"

# ---------------------------------------------------------------------------
# 5. Git + SSH do agente (chave própria, restrita no servidor pelo agent-gate)
# ---------------------------------------------------------------------------
if [ ! -f "$AGENT_HOME/.ssh/id_ed25519" ]; then
  log "gerando chave SSH do agente"
  as_agent ssh-keygen -q -t ed25519 -N '' -C "agentenv" -f "$AGENT_HOME/.ssh/id_ed25519"
fi
cat >"$AGENT_HOME/.ssh/config" <<EOF
Host ${GIT_HOST:-homelab.andersonmarcelino.com.br}
  User git
  Port ${GIT_SSH_PORT:-22}
  IdentityFile ~/.ssh/id_ed25519
  IdentitiesOnly yes
  StrictHostKeyChecking accept-new
EOF
chown "$AGENT:$AGENT" "$AGENT_HOME/.ssh/config"; chmod 600 "$AGENT_HOME/.ssh/config"

as_agent git config --global user.name  "${GIT_AGENT_NAME:-agentenv (Claude)}"
as_agent git config --global user.email "${GIT_AGENT_EMAIL:-agentenv@homelab.local}"
as_agent git config --global init.defaultBranch main
as_agent git config --global pull.rebase true

# ---------------------------------------------------------------------------
# 6. Configuração do Claude Code (gerenciada por este repo)
# ---------------------------------------------------------------------------
SEED=/opt/agentenv/claude
SETTINGS="$CLAUDE_CONFIG_DIR/settings.json"
[ -s "$SETTINGS" ] || echo '{}' >"$SETTINGS"
# chaves do repo vencem as existentes; o resto que você mudar fica
jq -s '.[0] * .[1]' "$SETTINGS" "$SEED/settings.json" >"$SETTINGS.tmp" && mv "$SETTINGS.tmp" "$SETTINGS"
cp "$SEED/CLAUDE.md" "$CLAUDE_CONFIG_DIR/CLAUDE.md"
mkdir -p "$CLAUDE_CONFIG_DIR/skills"
cp -r "$SEED/skills/." "$CLAUDE_CONFIG_DIR/skills/" 2>/dev/null || true
chown -R "$AGENT:$AGENT" "$CLAUDE_CONFIG_DIR"

as_agent /usr/local/bin/agentenv-mcp-sync || log "aviso: falha ao sincronizar MCPs"

# ---------------------------------------------------------------------------
# 7. adb: conecta no emulador quando ele estiver de pé (não bloqueia)
# ---------------------------------------------------------------------------
if [ -n "${ANDROID_IP:-}" ]; then
  ( for _ in $(seq 1 60); do
      as_agent adb connect "${ANDROID_IP}:5555" 2>/dev/null | grep -q connected && break
      sleep 10
    done ) >/dev/null 2>&1 &
fi

# ---------------------------------------------------------------------------
# 8. Claude Code no tmux + supervisão
# ---------------------------------------------------------------------------
ensure_tmux() {
  if ! as_agent tmux has-session -t claude 2>/dev/null; then
    log "abrindo sessão tmux 'claude'"
    as_agent tmux new-session -d -s claude -c /workspace /usr/local/bin/claude-loop
  fi
}
ensure_tmux

log "pronto. Para ver/interagir: docker exec -it -u agent agentenv-devbox tmux attach -t claude"

trap 'log "parando"; as_agent tmux kill-server 2>/dev/null; pkill dockerd; exit 0' TERM INT
while true; do
  sleep 30 & wait $!
  docker info >/dev/null 2>&1 || start_dockerd
  ensure_tmux
done
