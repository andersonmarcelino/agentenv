# Joplin MCP in agentenv

The agent uses the same `joplin-mcp` that already runs in the main compose. They are
connected through a dedicated Docker network, `agentenv-joplin`, that holds only the
devbox and `joplin-mcp`. The devbox does **not** join the homelab's `default`
network, so it cannot see postgres, nextcloud, etc.

## 1. Connect joplin-mcp to the network

`host/setup.sh` already creates the network. In `/serve/docker-compose.yml`, add the
network to the `joplin-mcp` service (keeping `default`) and declare it as external:

```yaml
services:
  joplin-mcp:
    # ... what is already there ...
    networks:
      - default
      - agentenv-joplin

networks:
  agentenv-joplin:
    external: true
```

`mcp-proxy` (Caddy) and `mcp-tailscale` use `network_mode: service:joplin-mcp`, so
they also become reachable by the name `joplin-mcp` on that network.

```bash
cd /serve && docker compose up -d joplin-mcp mcp-proxy mcp-tailscale
```

## 2. Fill in agentenv's .env

Check the `mcp-proxy` `Caddyfile` for the port it listens on and whether it requires
a token:

```
JOPLIN_MCP_URL=http://joplin-mcp:<port>/mcp
JOPLIN_MCP_AUTH="Bearer <token>"     # if Caddy requires it
```

```bash
docker compose up -d devbox      # registers the "joplin" MCP in Claude Code
docker exec -u agent agentenv-devbox claude mcp list
```
