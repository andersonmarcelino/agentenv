#!/usr/bin/env bash
# devbox entrypoint (runs as root inside the Sysbox container).
# Starts: inner dockerd, tailscale (optional), VNC port forwards,
# configures the agent and keeps Claude Code (Remote Control) running in tmux.
set -uo pipefail

log() { echo "[agentenv $(date +%H:%M:%S)] $*"; }

AGENT=agent
AGENT_HOME=/home/agent
export CLAUDE_CONFIG_DIR="${CLAUDE_CONFIG_DIR:-$AGENT_HOME/.claude}"

as_agent() { runuser -u "$AGENT" -- env HOME="$AGENT_HOME" CLAUDE_CONFIG_DIR="$CLAUDE_CONFIG_DIR" PATH="$AGENT_HOME/.local/bin:$PATH" "$@"; }

# ---------------------------------------------------------------------------
# 1. Persistent folders
# ---------------------------------------------------------------------------
mkdir -p "$CLAUDE_CONFIG_DIR" "$AGENT_HOME/.ssh" "$AGENT_HOME/.aws" "$AGENT_HOME/.grok" /workspace /var/lib/tailscale /run/tailscale
chown "$AGENT:$AGENT" /workspace
chown -R "$AGENT:$AGENT" "$CLAUDE_CONFIG_DIR" "$AGENT_HOME/.ssh" "$AGENT_HOME/.aws" "$AGENT_HOME/.grok"
chmod 700 "$AGENT_HOME/.grok"
chmod 700 "$AGENT_HOME/.ssh" "$AGENT_HOME/.aws"

# ---------------------------------------------------------------------------
# 2. Inner Docker
# ---------------------------------------------------------------------------
start_dockerd() {
  log "starting inner dockerd"
  rm -f /var/run/docker.pid
  dockerd >/var/log/dockerd.log 2>&1 &
  for _ in $(seq 1 60); do
    docker info >/dev/null 2>&1 && { log "dockerd ready"; return 0; }
    sleep 1
  done
  log "ERROR: dockerd did not respond within 60s (see /var/log/dockerd.log)"
  return 1
}
start_dockerd

# ---------------------------------------------------------------------------
# 3. Tailscale (userspace mode). Connections from the tailnet land on this
#    container's localhost, so any port published by the inner docker is
#    reachable at <TS_HOSTNAME>:<port>.
# ---------------------------------------------------------------------------
start_tailscale() {
  if [ -z "${TS_AUTHKEY:-}" ] && [ ! -s /var/lib/tailscale/tailscaled.state ]; then
    log "tailscale: TS_AUTHKEY empty and no saved state, skipping"
    return 0
  fi
  log "starting tailscaled (userspace)"
  tailscaled --tun=userspace-networking \
    --statedir=/var/lib/tailscale \
    --socket=/run/tailscale/tailscaled.sock >/var/log/tailscaled.log 2>&1 &
  sleep 3
  if ! tailscale status >/dev/null 2>&1; then
    timeout 60 tailscale up --authkey="${TS_AUTHKEY}" --hostname="${TS_HOSTNAME:-agentenv}" \
      || log "tailscale up failed (see /var/log/tailscaled.log)"
  fi
  log "tailscale: $(tailscale ip -4 2>/dev/null | head -1)"
}
start_tailscale

# ---------------------------------------------------------------------------
# 4. VNC forwards: open agentenv:13001 (browser) and agentenv:16080
#    (android) from the tailnet.
# ---------------------------------------------------------------------------
forward() { # local_port target:port
  socat "TCP-LISTEN:$1,fork,reuseaddr" "TCP:$2" >/dev/null 2>&1 &
}
[ -n "${BROWSER_IP:-}" ] && forward "${BROWSER_VNC_LOCAL_PORT:-13001}" "${BROWSER_IP}:3001"
[ -n "${ANDROID_IP:-}" ] && forward "${ANDROID_VNC_LOCAL_PORT:-16080}" "${ANDROID_IP}:6080"

# ---------------------------------------------------------------------------
# 5. Agent git + SSH (own key, restricted on the server by agent-gate)
# ---------------------------------------------------------------------------
if [ ! -f "$AGENT_HOME/.ssh/id_ed25519" ]; then
  log "generating the agent SSH key"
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
# 6. Claude Code configuration (managed by this repo)
# ---------------------------------------------------------------------------
SEED=/opt/agentenv/claude
SETTINGS="$CLAUDE_CONFIG_DIR/settings.json"
[ -s "$SETTINGS" ] || echo '{}' >"$SETTINGS"
# repo keys win over existing ones; anything else you change is kept
jq -s '.[0] * .[1]' "$SETTINGS" "$SEED/settings.json" >"$SETTINGS.tmp" && mv "$SETTINGS.tmp" "$SETTINGS"
cp "$SEED/CLAUDE.md" "$CLAUDE_CONFIG_DIR/CLAUDE.md"
mkdir -p "$CLAUDE_CONFIG_DIR/skills"
# skills managed by this repo: remove the ones that were dropped or renamed,
# then copy the current set (skills you add by hand are left alone)
MANAGED="$CLAUDE_CONFIG_DIR/skills/.agentenv-managed"
if [ -f "$MANAGED" ]; then
  while read -r s; do
    [ -n "$s" ] && [ ! -d "$SEED/skills/$s" ] && rm -rf "${CLAUDE_CONFIG_DIR:?}/skills/$s"
  done <"$MANAGED"
fi
cp -r "$SEED/skills/." "$CLAUDE_CONFIG_DIR/skills/" 2>/dev/null || true
ls -1 "$SEED/skills" >"$MANAGED"
chown -R "$AGENT:$AGENT" "$CLAUDE_CONFIG_DIR"

as_agent /usr/local/bin/agentenv-mcp-sync || log "warning: failed to sync MCP servers"

# ---------------------------------------------------------------------------
# 7. adb: (re)connect to the emulator whenever it is up; called by the
#    supervision loop, so the order in which containers start doesn't matter
# ---------------------------------------------------------------------------
ensure_adb() {
  [ -n "${ANDROID_IP:-}" ] || return 0
  as_agent adb devices 2>/dev/null | grep -q "^${ANDROID_IP}:5555[[:space:]]*device" && return 0
  as_agent timeout 15 adb connect "${ANDROID_IP}:5555" >/dev/null 2>&1 || true
}

# ---------------------------------------------------------------------------
# 8. Claude Code in tmux + supervision
# ---------------------------------------------------------------------------
ensure_tmux() {
  if ! as_agent tmux has-session -t claude 2>/dev/null; then
    log "opening tmux session 'claude'"
    as_agent tmux new-session -d -s claude -c /workspace /usr/local/bin/claude-loop
  fi
}
ensure_tmux

# a task interrupted by the daily restart comes back in its own window
if [ -f /workspace/.agent/TASK_OPEN ] && [ -f /workspace/.agent/RESUME ]; then
  log "resuming the interrupted task"
  as_agent tmux new-window -d -t claude -n resume -c /workspace /usr/local/bin/claude-resume-task
fi

log "ready. To watch/interact: docker exec -it -u agent agentenv-devbox tmux attach -t claude"

trap 'log "stopping"; as_agent tmux kill-server 2>/dev/null; pkill dockerd; exit 0' TERM INT
while true; do
  sleep 30 & wait $!
  docker info >/dev/null 2>&1 || start_dockerd
  ensure_tmux
  ensure_adb
done
